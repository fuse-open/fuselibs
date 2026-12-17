using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native.Android
{
	extern(!Android) public class TextureView : GraphicsViewBase { }
	extern(Android) public class TextureView : GraphicsViewBase
	{
		Java.Object _ownedSurface;

		public TextureView() : base(Create())
		{
			InstallSurfaceListener(GraphicsViewHandle);
		}

		public override void Dispose()
		{
			DestroySurface();
			ReleaseOwnedSurface();
			RemoveSurfaceListener(GraphicsViewHandle);
			base.Dispose();
		}

		void ReleaseOwnedSurface()
		{
			if (_ownedSurface != null)
			{
				ReleaseSurface(_ownedSurface);
				_ownedSurface = null;
			}
		}

		[Foreign(Language.Java)]
		static void ReleaseSurface(Java.Object surface)
		@{
			((android.view.Surface)surface).release();
		@}

		[Foreign(Language.Java)]
		static void RemoveSurfaceListener(Java.Object handle)
		@{
			((android.view.TextureView)handle).setSurfaceTextureListener(null);
		@}

		void OnSurfaceTextureAvailable(Java.Object surface)
		{
			DestroySurface();
			ReleaseOwnedSurface();
			_ownedSurface = surface;
			SetSurface(surface);
			OnSurfaceChanged();
		}

		void OnSurfaceTextureSizeChanged()
		{
			OnSurfaceChanged();
		}

		void OnSurfaceTextureDestroyed()
		{
			DestroySurface();
			ReleaseOwnedSurface();
		}

		[Foreign(Language.Java)]
		void InstallSurfaceListener(Java.Object handle)
		@{
			((android.view.TextureView)handle).setSurfaceTextureListener(new android.view.TextureView.SurfaceTextureListener() {
				public void onSurfaceTextureAvailable(android.graphics.SurfaceTexture surface, int width, int height) {
					@{global::Fuse.Controls.Native.Android.TextureView:of(_this).OnSurfaceTextureAvailable(Java.Object):call(new android.view.Surface(surface))};
				}
				public boolean onSurfaceTextureDestroyed(android.graphics.SurfaceTexture surface) {
					@{global::Fuse.Controls.Native.Android.TextureView:of(_this).OnSurfaceTextureDestroyed():call()};
					return true;
				}
				public void onSurfaceTextureSizeChanged(android.graphics.SurfaceTexture surface, int width, int height) {
					@{global::Fuse.Controls.Native.Android.TextureView:of(_this).OnSurfaceTextureSizeChanged():call()};
				}
				public void onSurfaceTextureUpdated(android.graphics.SurfaceTexture surface) {

				}
			});
		@}

		[Foreign(Language.Java)]
		static Java.Object Create()
		@{
			android.view.TextureView textureView = new android.view.TextureView(com.fuse.Activity.getRootActivity());
			textureView.setOpaque(false);
			textureView.setLayoutParams(new android.widget.FrameLayout.LayoutParams(android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.MATCH_PARENT));
			return textureView;
		@}
	}
}