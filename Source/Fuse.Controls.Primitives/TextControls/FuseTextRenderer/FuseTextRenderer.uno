using Uno;
using Uno.Collections;
using Uno.IO;
using Uno.Threading;
using Uno.UX;

using Fuse.Internal;
using Fuse.Resources;
using Fuse.Text;
using Fuse.Triggers;

namespace Fuse.Controls.FuseTextRenderer
{
	sealed class TextRenderer : ITextRenderer
	{
		// --------------------------------------------------------------------------
		// Font caching
		static Cache<List<FontFaceDescriptor>, Fuse.Text.FontFace> _fallbackFontCache
			= new Cache<List<FontFaceDescriptor>, Fuse.Text.FontFace>(GetFallbackFontFace);
		static Cache<FontFaceDescriptor, Fuse.Text.FontFace> _fontCache
			= new Cache<FontFaceDescriptor, Fuse.Text.FontFace>(GetFontFace);

		static Fuse.Text.FontFace GetFallbackFontFace(List<FontFaceDescriptor> descriptors)
		{
			var len = descriptors.Count;
			var fontFaces = new CacheItem<FontFaceDescriptor, Fuse.Text.FontFace>[len];
			for (int i = 0; i < len; ++i)
			{
				fontFaces[i] = _fontCache.Get(descriptors[i]);
			}
			return new FallingBackFontFace(fontFaces);
		}

		static Fuse.Text.FontFace GetFontFace(FontFaceDescriptor descriptor)
		{
			return new LazyFontFace(descriptor);
		}
		// --------------------------------------------------------------------------

		Fuse.Controls.TextControl _control;

		Fuse.Font _fuseFont;

		CacheItem<List<FontFaceDescriptor>, Fuse.Text.FontFace> _fontFace;
		CacheItem<List<FontFaceDescriptor>, Fuse.Text.FontFace> FontFace
		{
			get { return _fontFace; }
			set
			{
				if (_fontFace != value)
				{
					if (_fontFace != default(CacheItem<List<FontFaceDescriptor>, Fuse.Text.FontFace>))
						_fontFace.Dispose();
					_fontFace = value;
				}
			}
		}
		CacheItem<int, Fuse.Text.Font> _font;
		public CacheItem<int, Fuse.Text.Font> Font
		{
			get { return _font; }
			private set
			{
				if (_font != value)
				{
					if (_font != default(CacheItem<int, Fuse.Text.Font>))
						_font.Dispose();
					_font = value;
				}
			}
		}

		const float MinRenderScale = 1.0f;
		const float MaxRenderScale = 4.0f;
		const float ScaleUpThreshold = 1.05f;
		const float HysteresisLowRatio = 0.72f;
		const float HysteresisHighRatio = 1.12f;
		const float TargetCoverageRatio = 0.92f;
		static readonly float[] _scaleBuckets = new float[] { 1.0f, 1.5f, 2.0f, 2.5f, 3.0f, 4.0f };

		int _fontSize;
		float _ascender;
		float _renderScale = MinRenderScale;
		int _fontRebuildCount;
		string _measuredValue;
		float _measuredPointWidth;
		bool _measuredFitWithoutTruncation;

		internal int FontPixelSize { get { return _fontSize; } }
		internal float RenderScale { get { return _renderScale; } }
		internal int FontRebuildCount { get { return _fontRebuildCount; } }
		internal object CacheStateToken { get { return _cacheState; } }
		internal bool IsTruncated { get { return _cacheState != null && _cacheState.IsTruncated; } }

		internal static float ExtractTransformScale(Visual where)
		{
			if (where == null)
				return MinRenderScale;

			var m = where.WorldTransform;
			var scaleX = Vector.Length(float2(m.M11, m.M12));
			var scaleY = Vector.Length(float2(m.M21, m.M22));
			var rawScale = Math.Max(scaleX, scaleY);
			if (float.IsNaN(rawScale) || float.IsInfinity(rawScale))
				return MinRenderScale;
			return rawScale;
		}

		internal static float QuantizeRenderScale(float currentScale, float rawScale)
		{
			if (float.IsNaN(rawScale) || float.IsInfinity(rawScale) || rawScale <= ScaleUpThreshold)
				return MinRenderScale;

			var clampedRaw = Math.Min(rawScale, MaxRenderScale);

			if (currentScale > MinRenderScale
				&& clampedRaw >= currentScale * HysteresisLowRatio
				&& clampedRaw <= currentScale * HysteresisHighRatio)
			{
				return currentScale;
			}

			var target = clampedRaw * TargetCoverageRatio;
			for (int i = 1; i < _scaleBuckets.Length; ++i)
			{
				if (_scaleBuckets[i] >= target)
					return _scaleBuckets[i];
			}

			return MaxRenderScale;
		}

		float TargetPixelsPerPoint
		{
			get
			{
				var baseDensity = _control.Viewport.PixelsPerPoint;
				if (_renderScale <= MinRenderScale)
					return baseDensity;

				var baseFontPx = _control.FontSizeScaled * baseDensity;
				if (baseFontPx <= 0.0f)
					return baseDensity;

				var maxScale = Math.Max(MinRenderScale, 400.0f / baseFontPx);
				var clampedScale = Math.Min(_renderScale, maxScale);
				return baseDensity * clampedScale;
			}
		}

		internal float EffectivePixelsPerPoint
		{
			get
			{
				var targetDensity = TargetPixelsPerPoint;
				if (_renderScale > MinRenderScale && _fontSize > 0 && _control.FontSizeScaled > 0.0f)
					return (float)_fontSize / _control.FontSizeScaled;
				return targetDensity;
			}
		}

		float2 _arrangePosition;
		float2 _arrangeSize;

		// Null if we're currently loading something asynchronously
		CacheState _cacheState = new NothingCached();

		bool _loadAsync;

		public TextRenderer(TextControl control, bool loadAsync)
		{
			_control = control;
			_loadAsync = loadAsync;
		}

		internal List<List<PositionedRun>> GetPositionedRuns()
		{
			if (_cacheState == null)
				return new List<List<PositionedRun>>();

			UpdateFont();
			List<List<PositionedRun>> result;
			Renderer renderer;
			_cacheState = _cacheState.GetRenderer(CreateTextControlData(), out renderer, out result);
			return result;
		}

		TextControlData CreateTextControlData()
		{
			return CreateTextControlData(_arrangeSize.X);
		}

		TextControlData CreateTextControlData(float pointWidth)
		{
			var density = EffectivePixelsPerPoint;
			var truncation = _control.TextTruncation;
			if (_renderScale > MinRenderScale
				&& truncation != TextTruncation.None
				&& _control.TextWrapping == TextWrapping.NoWrap
				&& _measuredFitWithoutTruncation
				&& _measuredValue == _control.RenderValue
				&& pointWidth >= _measuredPointWidth - 0.5f)
			{
				truncation = TextTruncation.None;
			}
			return new TextControlData(Font.Value, _control, pointWidth * density, density, truncation);
		}

		void RecordMeasuredFit(float2 logicalSize)
		{
			_measuredValue = _control.RenderValue;
			_measuredPointWidth = logicalSize.X;
			_measuredFitWithoutTruncation =
				_control.TextWrapping == TextWrapping.NoWrap
				&& _cacheState != null
				&& !_cacheState.IsTruncated;
		}

		BusyTask _busyTask;
		public float2 GetContentSize(LayoutParams lp)
		{
			if (_cacheState == null)
				return float2(0);

			UpdateFont();

			var density = EffectivePixelsPerPoint;
			var pointWidth = Math.Min(
				lp.HasX ? lp.X : float.PositiveInfinity,
				lp.HasMaxX ? lp.MaxX : float.PositiveInfinity);

			var data = CreateTextControlData(pointWidth);

			if (_loadAsync)
			{
				float2 measurements;
				if (_cacheState.TryGetMeasurements(data, out measurements))
				{
					var logicalSize = measurements / density;
					RecordMeasuredFit(logicalSize);
					return logicalSize;
				}
				else
				{
					GraphicsWorker.Dispatch(new AsyncMeasurer(_cacheState, data, AsyncMeasurementsDone).Run);
					_cacheState = null;
					BusyTask.SetBusy(_control, ref _busyTask, BusyTaskActivity.Loading);
					return float2(0);
				}
			}
			else
			{
				float2 measurements;
				_cacheState = _cacheState.GetMeasurements(data, out measurements);
				var logicalSize = measurements / density;
				RecordMeasuredFit(logicalSize);
				return logicalSize;
			}
		}

		void AsyncMeasurementsDone(CacheState state)
		{
			BusyTask.SetBusy(_control, ref _busyTask, BusyTaskActivity.None);

			if (_cacheState != null)
				throw new InvalidOperationException("TextRenderer: _cacheState != null");

			_cacheState = state;
			_control.InvalidateLayout();
			_control.InvalidateVisual();
		}

		public void Draw(DrawContext dc, Fuse.Visual where)
		{
			if (_cacheState == null)
				return;

			// FuseTextEdit maps caret/selection metrics using Viewport.PixelsPerPoint directly.
			if (!(_control is TextEdit))
				_renderScale = QuantizeRenderScale(_renderScale, ExtractTransformScale(where));

			UpdateFont();

			var density = EffectivePixelsPerPoint;
			Renderer renderer;
			_cacheState = _cacheState.GetRenderer(CreateTextControlData(), out renderer);

			var ascender = _ascender / density;

			var pixelToClipSpaceMatrix = Matrix.Mul(
				Matrix.Scaling(1 / density),
				Matrix.Translation(float3(_arrangePosition + float2(0, ascender), 0)),
				dc.GetLocalToClipTransform(where));

			renderer.Draw(
				_control.RenderColor,
				pixelToClipSpaceMatrix);
		}

		public void Arrange(float2 position, float2 size)
		{
			_arrangePosition = position;
			_arrangeSize = size;
		}

		public void Invalidate()
		{
			if (_cacheState != null)
				UpdateFont();
		}

		void UpdateFont()
		{
			int newFontSize = Math.Clamp(
				(int)Math.Floor(_control.FontSizeScaled * TargetPixelsPerPoint + 0.5f),
				4,
				400);
			if (_control.Font != _fuseFont || newFontSize != _fontSize)
			{
				_fuseFont = _control.Font;
				_fontSize = newFontSize;
				_fontRebuildCount++;
				FontFace = _fallbackFontCache.Get(_fuseFont.Descriptors);
				Font = FontFace.Value.GetOfPixelSize(newFontSize);
				_ascender = Font.Value.Ascender;
				_cacheState.Dispose();
				_cacheState = new NothingCached();
			}
		}

		public Rect GetRenderBounds()
		{
			if (_cacheState == null)
				return new Rect();

			UpdateFont();
			var density = EffectivePixelsPerPoint;
			Rect bounds;
			_cacheState = _cacheState.GetBounds(CreateTextControlData(), out bounds);

			return Rect.Scale(
				Rect.Inflate(bounds, 2 * Font.Value.LineHeight),
				1 / density);
		}

		public void SoftDispose()
		{
			_fuseFont = null;
			_fontSize = 0;
			_renderScale = MinRenderScale;
			_measuredValue = null;
			_measuredPointWidth = 0;
			_measuredFitWithoutTruncation = false;
			Font = default(CacheItem<int, Fuse.Text.Font>);
			FontFace = default(CacheItem<List<FontFaceDescriptor>, Fuse.Text.FontFace>);
			if (_cacheState != null)
			{
				_cacheState.Dispose();
				_cacheState = new NothingCached();
			}
		}
	}
}
