using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native.Android
{
	extern(Android) internal static class ViewCapture
	{
		public static void SavePng(ViewHandle view, float2 origin, int2 pixelSize, string path)
		{
			var error = SavePng(view.NativeHandle, origin.X, origin.Y, pixelSize.X, pixelSize.Y, path);
			if (error != null)
				throw new Exception("Failed to capture view: " + error);
		}

		[Foreign(Language.Java)]
		static string SavePng(Java.Object handle, float x, float y, int width, int height, string path)
		@{
			return com.fuse.android.views.ViewCapture.savePng((android.view.View)handle, x, y, width, height, path);
		@}
	}
}
