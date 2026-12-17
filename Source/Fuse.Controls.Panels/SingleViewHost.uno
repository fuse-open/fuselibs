using Uno;
using Uno.Collections;
using Uno.UX;
using Fuse.Elements;
using Fuse.Drawing;

namespace Fuse.Controls
{
	using Fuse.Controls.Native;
	extern(Android || iOS) public class SingleViewHost : Control, ITreeRenderer, IDisposable
	{
		public enum RenderState
		{
			Enabled,
			Disabled,
		}

		class Enable : IDisposable
		{
			SingleViewHost _host;
			public Enable(SingleViewHost host)
			{
				_host = host;
				_host._draw = true;
				_host.InvalidateVisual();
				_host.InvalidateRenderBounds();
				UpdateManager.PerformNextFrame(NextFrame);
			}

			void NextFrame()
			{
				if (_canceled)
					return;
				_host.SetOffscreen();
				_host._changingState = null;
				_host = null;
			}

			bool _canceled;
			void IDisposable.Dispose() { _canceled = true; }
		}

		class Disable : IDisposable
		{
			SingleViewHost _host;
			public Disable(SingleViewHost host)
			{
				_host = host;
				_host.SetOnscreen();

				var delay = defined(ANDROID) ? 2 : 1;
				// Delay disabling of draw for 2 frames on android. In testing I observed that
				// there often were a 2 frame delay for the native view to show up on screen.
				UpdateManager.PerformNextFrame(NextFrame, UpdateStage.Primary, delay);
			}

			void NextFrame()
			{
				if (_canceled)
					return;
				_host._draw = false;
				_host.InvalidateVisual();
				_host._changingState = null;
				_host = null;
			}

			bool _canceled;
			void IDisposable.Dispose() { _canceled = true; }
		}

		RenderState _renderState;
		public RenderState RenderToTexture
		{
			get { return _renderState; }
			set
			{
				if (_renderState == value)
					return;

				_renderState = value;

				if (_changingState != null)
					_changingState.Dispose();

				if (_renderState == RenderState.Enabled)
					_changingState = new Enable(this);
				else
					_changingState = new Disable(this);
			}
		}

		IDisposable _changingState;

		ViewHandle _viewHandle;
		IViewHandleRenderer _renderer;

		public SingleViewHost(RenderState initialState, ViewHandle viewHandle, IViewHandleRenderer renderer)
		{
			_renderState = initialState;
			_viewHandle = viewHandle;
			_renderer = renderer;
			_draw = initialState == RenderState.Enabled;
		}

		IProxyHost _proxyHost;

		protected override void OnRooted()
		{
			base.OnRooted();
			_proxyHost = this.FindProxyHost();
			if (RenderToTexture == RenderState.Disabled)
				SetOnscreen();

			WorldTransformInvalidated += OnInvalidateWorldTransform;
			if defined(Android)
				Fuse.Platform.SystemUI.FrameChanged += OnSystemFrameChanged;
		}

		protected override void OnUnrooted()
		{
			if defined(Android)
				Fuse.Platform.SystemUI.FrameChanged -= OnSystemFrameChanged;
			WorldTransformInvalidated -= OnInvalidateWorldTransform;

			base.OnUnrooted();
			SetOffscreen();
			_proxyHost = null;
		}

		void OnSystemFrameChanged(object sender, EventArgs args)
		{
			if (!_offscreen)
				OnInvalidateWorldTransform(sender, args);
		}

		bool _offscreen = true;
		void SetOnscreen()
		{
			if (_offscreen && _proxyHost != null)
			{
				_proxyHost.Insert(_viewHandle);
				_offscreen = false;
				UpdateHostViewTransform();
			}
		}

		void SetOffscreen()
		{
			if (!_offscreen && _proxyHost != null)
			{
				if defined(Android)
					_viewHandle.ClearClipBounds();
				_proxyHost.Remove(_viewHandle);
				_offscreen = true;
			}
		}

		bool _updateTransform = false;
		void OnInvalidateWorldTransform(object sender, EventArgs args)
		{
			if (!_updateTransform)
			{
				UpdateManager.AddDeferredAction(UpdateHostViewTransform, UpdateStage.Layout, LayoutPriority.Post);
				_updateTransform = true;
			}
		}

		protected override void OnInvalidateVisual()
		{
			base.OnInvalidateVisual();
			if (_renderer != null)
				_renderer.Invalidate();
		}

		bool _draw;
		protected override void DrawWithChildren(DrawContext dc)
		{
			if (_draw)
				_renderer.Draw(
					_viewHandle,
					dc.GetLocalToClipTransform(this),
					float2(0.0f),
					ActualSize,
					Viewport.PixelsPerPoint);
		}

		protected override VisualBounds CalcRenderBounds()
		{
			return (_draw)
				? base.CalcRenderBounds().AddRect(float2(0.0f),ActualSize)
				: base.CalcRenderBounds();
		}

		void UpdateHostViewTransform()
		{
			if (!IsRootingCompleted)
				return;
			_updateTransform = false;
			if (_proxyHost == null)
				return;
			var transform = CalcTransform();
			var size = ActualSize;
			var density = Viewport.PixelsPerPoint;

			var p = Parent;
			if (p is Control)
				((Control)p).CompensateForScrollView(ref transform);

			_viewHandle.UpdateViewRect(transform, size, density);

			if defined(Android)
			{
				if (!_offscreen)
					UpdateAndroidClipBounds(size, density);
				else
					_viewHandle.ClearClipBounds();
			}
		}

		extern(Android) void UpdateAndroidClipBounds(float2 size, float density)
		{
			if (_proxyHost == null || size.X <= 0.0f || size.Y <= 0.0f)
			{
				_viewHandle.ClearClipBounds();
				return;
			}

			float left = 0.0f;
			float top = 0.0f;
			float right = size.X;
			float bottom = size.Y;
			bool clipped = false;
			var hostInv = WorldTransformInverse;

			for (var v = Parent; v != null; v = v.Parent)
			{
				var elm = v as Element;
				if (elm != null && (elm.ClipToBounds || v == _proxyHost))
				{
					var es = elm.ActualSize;
					var toLocal = Uno.Matrix.Mul(elm.WorldTransform, hostInv);
					var c0 = Vector.Transform(float4(0.0f, 0.0f, 0.0f, 1.0f), toLocal).XY;
					var c1 = Vector.Transform(float4(es.X, 0.0f, 0.0f, 1.0f), toLocal).XY;
					var c2 = Vector.Transform(float4(0.0f, es.Y, 0.0f, 1.0f), toLocal).XY;
					var c3 = Vector.Transform(float4(es.X, es.Y, 0.0f, 1.0f), toLocal).XY;
					float aMinX = Math.Min(Math.Min(c0.X, c1.X), Math.Min(c2.X, c3.X));
					float aMinY = Math.Min(Math.Min(c0.Y, c1.Y), Math.Min(c2.Y, c3.Y));
					float aMaxX = Math.Max(Math.Max(c0.X, c1.X), Math.Max(c2.X, c3.X));
					float aMaxY = Math.Max(Math.Max(c0.Y, c1.Y), Math.Max(c2.Y, c3.Y));

					if (aMinX > left) { left = aMinX; clipped = true; }
					if (aMinY > top) { top = aMinY; clipped = true; }
					if (aMaxX < right) { right = aMaxX; clipped = true; }
					if (aMaxY < bottom) { bottom = aMaxY; clipped = true; }
				}

				if (v == _proxyHost)
					break;
			}

			if (clipped)
			{
				int l = (int)Math.Floor(Math.Max(0.0f, left) * density + 0.5f);
				int t = (int)Math.Floor(Math.Max(0.0f, top) * density + 0.5f);
				int r = (int)Math.Floor(Math.Min(size.X, Math.Max(left, right)) * density + 0.5f);
				int b = (int)Math.Floor(Math.Min(size.Y, Math.Max(top, bottom)) * density + 0.5f);
				_viewHandle.SetClipBounds(l, t, r, b);
			}
			else
			{
				_viewHandle.ClearClipBounds();
			}
		}

		float4x4 CalcTransform()
		{
			return Uno.Matrix.Mul(_proxyHost.WorldTransformInverse, WorldTransform);
		}

		protected override float2 GetContentSize(LayoutParams lp)
		{
			if (_viewHandle.IsLeafView)
				return _viewHandle.Measure(lp, Viewport.PixelsPerPoint);
			else
				return base.GetContentSize(lp);
		}

		public override ITreeRenderer TreeRenderer
		{
			get { return this; }
		}

		void ITreeRenderer.RootingStarted(Element e) {}
		void ITreeRenderer.Rooted(Element e) {}
		void ITreeRenderer.Unrooted(Element e) {}
		void ITreeRenderer.BackgroundChanged(Element e, Brush background) {}
		void ITreeRenderer.ClipToBoundsChanged(Element e, bool clipToBounds) {}
		void ITreeRenderer.ZOrderChanged(Element e, Visual[] zorder) {}
		void ITreeRenderer.RenderBoundsChanged(Element e) { }

		bool _isVisible = true;
		void ITreeRenderer.IsVisibleChanged(Element e, bool isVisible)
		{
			_isVisible = isVisible;
			_viewHandle.SetOpacity(isVisible ? e.Opacity : 0.0f);
		}
		void ITreeRenderer.OpacityChanged(Element e, float opacity)
		{
			if (_isVisible)
				_viewHandle.SetOpacity(opacity);
		}
		void ITreeRenderer.HitTestModeChanged(Element e, bool enabled)
		{
			_viewHandle.SetHitTestEnabled(enabled);
		}
		void ITreeRenderer.IsEnabledChanged(Element e, bool isEnabled)
		{
			_viewHandle.SetEnabled(isEnabled);
		}
		bool ITreeRenderer.Measure(Element e, LayoutParams lp, out float2 size) { size = float2(0.0f); return false; }

		void ITreeRenderer.TransformChanged(Element e)
		{
			if (e == this)
				UpdateHostViewTransform();
		}

		void ITreeRenderer.Placed(Element e)
		{
			if (e == this)
				UpdateHostViewTransform();
		}

		public void Dispose()
		{
			_renderer.Dispose();
			_renderer = null;
			_viewHandle = null;
		}
	}
}