using Uno;
using Uno.Collections;
using Uno;
using Uno.Threading;
using Uno.IO;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;
using Uno.Collections;
using Fuse.Resources;
using Fuse.Elements;

namespace Fuse.Controls.Native
{

	extern(Android || iOS) internal class ImageHandle : IDisposable
	{
		public object Handle
		{
			get
			{
				if (_isDisposed)
					throw new Exception("ImageHandle is disposed");
				return _handle;
			}
		}

		public string Name
		{
			get { return _name; }
		}

		object _handle;
		string _name;
		int _pinCount = 0;

		public ImageHandle(string name, object handle)
		{
			_handle = handle;
			_name = name;
			Pin();
		}

		public void Pin()
		{
			_pinCount++;
		}

		bool _isDisposed = false;
		public void Dispose()
		{
			if (!_isDisposed)
			{
				_pinCount--;
				if (_pinCount == 0)
				{
					ImageLoader.ReleaseHandle(this);
					_isDisposed = true;
				}
			}
		}
	}

	extern(Android || iOS) internal static class ImageLoader
	{

		static Dictionary<string, ImageHandle> _imageHandleCache =
			new Dictionary<string, ImageHandle>();

		public static ImageHandle Load(FileSource fileSource)
		{
			ImageHandle handle = null;
			if (fileSource is BundleFileSource)
			{
				handle = Load(((BundleFileSource)fileSource).BundleFile);
			}
			else if (_imageHandleCache.TryGetValue(fileSource.Name, out handle))
			{
				handle.Pin();
			}
			else
			{
				var data = fileSource.ReadAllBytes();
				var path = Uno.IO.Directory.GetUserDirectory(Uno.IO.UserDirectory.Data) + "/tempImage";
				Uno.IO.File.WriteAllBytes(path, data);

				if defined(Android)
					handle = new ImageHandle(fileSource.Name, LoadFile(path));
				else if defined(iOS)
					handle = new ImageHandle(fileSource.Name, LoadUri("file://" + path));

				Uno.IO.File.Delete(path);
				_imageHandleCache.Add(fileSource.Name, handle);
			}
			return handle;
		}

		public static ImageHandle Load(BundleFile bundleFile)
		{
			if defined(Android)
			{
				return Load(bundleFile.BundlePath);
			}
			else if defined(iOS)
			{
				return Load(GetBundleAbsolutePath("data/" + bundleFile.BundlePath));
			}
		}

		public static ImageHandle Load(string uri)
		{
			ImageHandle handle = null;
			if (_imageHandleCache.TryGetValue(uri, out handle))
			{
				handle.Pin();
			}
			else
			{
				handle = new ImageHandle(uri, LoadUri(uri));
				_imageHandleCache.Add(uri, handle);
			}
			return handle;
		}

		public static ImageHandle Load(string key, byte[] bytes)
		{
			ImageHandle handle = null;
			if (_imageHandleCache.TryGetValue(key, out handle))
			{
				handle.Pin();
				return handle;
			}

			object image = null;
			if defined(Android)
				image = Decode(bytes);
			else if defined(iOS)
				image = Decode(extern<IntPtr>(bytes) "$0");
			if (image == null)
				return null;

			handle = new ImageHandle(key, image);
			_imageHandleCache.Add(key, handle);
			return handle;
		}

		[Foreign(Language.Java)]
		extern(Android) static Java.Object Decode(byte[] data)
		@{
			byte[] bytes = ((com.uno.ByteArray)data).copyArray();
			return android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.length);
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) static ObjC.Object Decode(IntPtr data)
		@{
			auto bytes = (\@{byte[]})data;
			NSData* copy = [NSData dataWithBytes:bytes->Ptr() length:(NSUInteger)bytes->Length()];
			return [UIImage imageWithData:copy];
		@}

		public static void ReleaseHandle(ImageHandle handle)
		{
			if (_imageHandleCache.ContainsKey(handle.Name))
			{
				_imageHandleCache.Remove(handle.Name);
				if defined(Android)
					Release((Java.Object)handle.Handle);
			}
		}

		[Foreign(Language.Java)]
		extern(Android) static void Release(Java.Object bitmap)
		@{
			((android.graphics.Bitmap)bitmap).recycle();
		@}

		[Foreign(Language.Java)]
		extern(Android) static Java.Object LoadUri(string uri)
		@{
			android.graphics.Bitmap bitmap = null;
			try
			{
				java.io.InputStream stream = com.fuse.Activity.getRootActivity()
					.getAssets()
					.open(uri);
				bitmap = android.graphics.BitmapFactory.decodeStream(stream);
				stream.close();
				return bitmap;
			}
			catch (Exception e)
			{
				android.util.Log.e("Fuse.Controls.Native.Android.ImageView", e.getMessage());
			}
			return null;
		@}

		[Foreign(Language.Java)]
		extern(Android) static Java.Object LoadFile(string filePath)
		@{
			android.graphics.Bitmap bitmap = null;
			try
			{
				bitmap = android.graphics.BitmapFactory.decodeFile(filePath);
				return bitmap;
			}
			catch (Exception e)
			{
				android.util.Log.e("Fuse.Controls.Native.Android.ImageView", e.getMessage());
			}
			return null;
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) static ObjC.Object LoadUri(string uri)
		@{
			NSData* data = [NSData dataWithContentsOfURL: [NSURL URLWithString: uri]];
			return [UIImage imageWithData:data];
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) static string GetBundleAbsolutePath(string bundlePath)
		@{
			return [[[NSBundle bundleForClass:[StrongUnoObject class]] URLForResource:bundlePath withExtension:@""] absoluteString];
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) static ObjC.Object LoadUrl(string url)
		@{
			return [UIImage imageWithCIImage:[CIImage imageWithContentsOfURL:[NSURL URLWithString: url]]];
		@}

	}

}
