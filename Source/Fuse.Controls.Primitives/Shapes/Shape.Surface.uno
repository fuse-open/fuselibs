using Uno;
using Uno.Collections;

using Fuse.Drawing;
using Fuse.Controls.Native;

namespace Fuse.Controls
{
	public abstract partial class Shape : INativeEffectShape
	{
		internal virtual IList<LineSegment> GetOutlineSegments() { return null; }
		internal override bool NativeOutlineDependsOnSize { get { return true; } }
		internal virtual float4 NativeCornerRadiusValue { get { return float4(0); } }

		bool INativeEffectShape.NativeOutlineFromText { get { return false; } }

		float4 INativeEffectShape.NativeCornerRadius { get { return NativeCornerRadiusValue; } }

		float[] INativeEffectShape.NativeOutline
		{
			get
			{
				var segments = GetOutlineSegments();
				return segments == null ? null : EncodeOutline(segments);
			}
		}

		static float[] EncodeOutline(IList<LineSegment> segments)
		{
			var curves = new List<LineSegment>();
			var current = float2(0);
			var start = float2(0);
			for (int i = 0; i < segments.Count; i++)
			{
				var segment = segments[i];
				switch (segment.Type)
				{
					case LineSegmentType.Move:
						current = start = segment.To;
						curves.Add(segment);
						break;
					case LineSegmentType.EllipticArc:
						SurfaceUtil.EllipticArcToBezierCurve(current, segment, curves);
						current = segment.To;
						break;
					case LineSegmentType.Close:
						current = start;
						curves.Add(segment);
						break;
					default:
						current = segment.To;
						curves.Add(segment);
						break;
				}
			}

			var result = new float[curves.Count * 7];
			for (int i = 0; i < curves.Count; i++)
			{
				var segment = curves[i];
				var o = i * 7;
				result[o] = segment.Type == LineSegmentType.Move ? 0 : segment.Type == LineSegmentType.Straight ? 1 : segment.Type == LineSegmentType.BezierCurve ? 2 : 3;
				if (segment.Type != LineSegmentType.Close)
				{
					result[o + 1] = segment.To.X;
					result[o + 2] = segment.To.Y;
				}
				if (segment.Type == LineSegmentType.BezierCurve)
				{
					result[o + 3] = segment.A.X;
					result[o + 4] = segment.A.Y;
					result[o + 5] = segment.B.X;
					result[o + 6] = segment.B.Y;
				}
			}
			return result;
		}

		virtual protected bool NeedSurface { get { return true; } }

		bool _surfacePathDirty;
		SurfacePath _surfacePath;

		protected virtual void OnSurfaceRooted()
		{
			_watcher = new DrawObjectWatcher();
			_watcher.OnRooted(this);
		}

		protected virtual void OnSurfaceUnrooted()
		{
			if (_surfacePath != null)
			{
				Surface.DisposePath(_surfacePath);
				_surfacePath = null;
			}

			_watcher.OnUnrooted();
			//no need to clear _watcher, we'll likely need it again next time rooted
			SurfaceManager.Release(this, _surface);
			_surface = null;
		}

		/**
			Indicates the rendering shape needs to change as one or more properties has changed.

			This should be used even in non-surface mode. It will invalidate the visual.
		*/
		protected virtual void InvalidateSurfacePath()
		{
			_surfacePathDirty = true;
			InvalidateVisual();
			NativeOutlineChanged();
		}

		void IDrawObjectWatcherFeedback.Changed(object obj)
		{
			if (obj is Stroke)
				InvalidateLayout(); //TODO: optimize, since only `Path` needs a Layout invalidation, and only sometimes
			InvalidateVisual();
		}

		void IDrawObjectWatcherFeedback.Prepare(object obj)
		{
			if (_surface == null)
			{
				Fuse.Diagnostics.InternalError( "Prepare without surface", this );
				return;
			}

			var b = obj as Brush;
			if (b != null)
				_surface.Prepare(b);
		}

		void IDrawObjectWatcherFeedback.Unprepare(object obj)
		{
			if (_surface == null)
			{
				Fuse.Diagnostics.InternalError( "Prepare without surface", this );
				return;
			}

			var b = obj as Brush;
			if (b != null)
				_surface.Unprepare(b);
		}

		void ISurfaceDrawable.Draw(Surface surface)
		{
			Watcher.Reset();
			//TODO: convert to indexed loop, also other places in Shape
			if (HasFills)
			{
				foreach (var fill in Fills)
					Watcher.Add(fill);
			}
			if (HasStrokes)
			{
				foreach (var stroke in Strokes)
					Watcher.Add(stroke);
			}
			Watcher.Sync();

			var path = GetSurfacePath(surface);
			if (HasFills)
			{
				foreach (var fill in Fills)
					surface.FillPath(path, fill);
			}

			if (HasStrokes)
			{
				foreach (var stroke in Strokes)
					surface.StrokePath(path,stroke);
			}
		}

		bool ISurfaceDrawable.IsPrimary { get { return NeedSurface; } }
		float2 ISurfaceDrawable.ElementSize { get { return ActualSize; } }

		protected SurfacePath GetSurfacePath(Surface surface)
		{
			if (!_surfacePathDirty && _surfacePath != null)
				return _surfacePath;

			if (_surfacePath != null)
				surface.DisposePath(_surfacePath);

			_surfacePath = CreateSurfacePath(surface);
			_surfacePathDirty = false;
			return _surfacePath;
		}

		/** Creates the path used to draw this shape in a  Surface.*/
		protected abstract SurfacePath CreateSurfacePath(Surface surface);
	}
}