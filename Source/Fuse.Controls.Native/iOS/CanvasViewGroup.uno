using Uno;
using Uno.Compiler.ExportTargetInterop;

using Fuse.Drawing;

namespace Fuse.Controls.Native.iOS
{
	[Require("source.include", "iOS/CanvasViewGroup.h")]
	extern(iOS) internal class CanvasViewGroup : ViewHandle, INativeSurfaceOwner
	{
		ISurfaceDrawable _surfaceDrawable;
		float _pixelsPerPoint;

		public CanvasViewGroup(ISurfaceDrawable surfaceDrawable, float pixelsPerPoint)
			: base(Create(pixelsPerPoint), false, ViewHandle.InputMode.Automatic, ViewHandle.Invalidation.OnInvalidateVisual)
		{
			NeedsRenderBounds = true;
			_surfaceDrawable = surfaceDrawable;
			_pixelsPerPoint = pixelsPerPoint;
		}

		public override void Dispose()
		{
			_disposed = true;
			SetDrawCallback(NativeHandle, null);
			base.Dispose();
			_nativeSurface = null;
		}

		bool _simpleFillPending;
		bool _disposed;

		public override void Invalidate()
		{
			if (!_simpleFillPending && !_disposed)
			{
				_simpleFillPending = true;
				UpdateManager.AddDeferredAction(ApplySimpleFill, UpdateStage.Draw);
			}
			base.Invalidate();
		}

		void ApplySimpleFill()
		{
			_simpleFillPending = false;
			if (_disposed)
				return;
			var simple = _surfaceDrawable as ISimpleFillDrawable;
			float4 color = float4(0);
			float radius = 0;
			if (simple != null && simple.TryGetSimpleFill(out color, out radius))
				SetSimpleFill(NativeHandle, true, color.X, color.Y, color.Z, color.W, radius);
			else
				SetSimpleFill(NativeHandle, false, 0, 0, 0, 0, 0);
		}

		[Foreign(Language.ObjC)]
		static void SetSimpleFill(ObjC.Object handle, bool on, float r, float g, float b, float a, float radius)
		@{
			::CanvasViewGroup* cvg = (::CanvasViewGroup*)handle;
			[cvg setSimpleFill:on r:r g:g b:b a:a radius:radius];
		@}

		void OnDraw(IntPtr cgContextRef)
		{
			if (_nativeSurface == null)
			{
				Fuse.Diagnostics.InternalError( "Attempt to draw native canvas without surface", this );
				return;
			}

			_nativeSurface.Begin(cgContextRef, _pixelsPerPoint);
			_nativeSurface.DrawLocal(_surfaceDrawable);
			_nativeSurface.End();
		}

		NativeSurface _nativeSurface;

		internal Surface INativeSurfaceOwner.GetSurface()
		{
			if (_nativeSurface == null)
			{
				SetDrawCallback(NativeHandle, OnDraw);
				_nativeSurface = new NativeSurface();
			}
			return _nativeSurface;
		}

		[Foreign(Language.ObjC)]
		static void SetDrawCallback(ObjC.Object handle, Action<IntPtr> onDrawCallback)
		@{
			::CanvasViewGroup* cvg = (::CanvasViewGroup*)handle;
			[cvg setOnDrawCallback:onDrawCallback];
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object Create(float density)
		@{
			::CanvasViewGroup* cvg = [[::CanvasViewGroup alloc] initWithDensity:density];
			[cvg setOpaque:false];
			[cvg setMultipleTouchEnabled:true];
			return cvg;
		@}
	}
}
