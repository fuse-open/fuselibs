using Uno;
using Uno.Graphics;
using Uno.UX;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Uno.Graphics.Utils;
using Fuse.Resources.Exif;

namespace Fuse.Resources
{
	static class FileImageSourceCache
	{
		static Dictionary<int,List<WeakReference<FileImageSourceImpl>>> _cache =
			new Dictionary<int,List<WeakReference<FileImageSourceImpl>>>();

		static public FileImageSourceImpl GetFileSource(FileSource file, int2 targetSize)
		{
			var hash = file.GetHashCode();
			List<WeakReference<FileImageSourceImpl>> list;
			if (!_cache.TryGetValue(hash, out list))
			{
				list = new List<WeakReference<FileImageSourceImpl>>();
				_cache.Add(hash, list);
			}

			for (int i = list.Count - 1; i >= 0; i--)
			{
				FileImageSourceImpl his;
				if (!list[i].TryGetTarget(out his))
					list.RemoveAt(i);
				else if (his.File.Equals(file) && his.TargetSize == targetSize)
				{
					his.ReloadIfFileChanged();
					return his;
				}
			}

			if (_cache.Count >= _pruneAt)
			{
				Prune();
				_pruneAt = Math.Max(16, _cache.Count * 2);
				if (!_cache.ContainsKey(hash))
					_cache.Add(hash, list);
			}

			var nv = new FileImageSourceImpl(file, targetSize);
			list.Add(new WeakReference<FileImageSourceImpl>(nv));
			return nv;
		}

		static int _pruneAt = 16;
		static void Prune()
		{
			var dead = new List<int>();
			foreach (var e in _cache)
			{
				var list = e.Value;
				for (int i = list.Count - 1; i >= 0; i--)
				{
					FileImageSourceImpl his;
					if (!list[i].TryGetTarget(out his))
						list.RemoveAt(i);
				}
				if (list.Count == 0)
					dead.Add(e.Key);
			}
			foreach (var k in dead)
				_cache.Remove(k);
		}
	}

	/** Specifies an image file as a data source to be displayed by an @Image element.

		The file pointed to by the `File` property will be added to the app as a bundle file automatically.

		## Example
		This example displays an image from the file `kitten.jpg`:
		```xml
			<Image>
				<FileImageSource File="kitten.jpg" />
			</Image>
		```
		## Referencing from JavaScript

		When building your project, Fuse needs to know which files to bundle with the app.
		Since UX is statically compiled, it will automatically bundle files whose path is hard-coded in one of the UX files in your project.

		However, if the path comes from JavaScript or some other dynamic data source, it cannot automatically be inferred by the compiler.
		Thus, we need to explicitly specify it as a [bundle file](articles:assets/bundle) in our `.unoproj`:
		```json
			"includes": [
				"assets/kitten.jpg:bundle"
			]
		```
		We can now use JavaScript to specify the path to the image:
		```xml
			<JavaScript>
				module.exports = {
					image: "assets/kitten.jpg"
				}
			</JavaScript>

			<Image>
				<FileImageSource File="{image}" />
			</Image>
		```
	*/
	public sealed class FileImageSource : ImageSource
	{
		/** The Target size of the image to resize.
		*/
		public int2 TargetSize { get; set; }

		/** Specifies a path to an image file.

		This file will automatically be added to the app as a bundle file.

		*/
		public FileSource File
		{
			get { return _proxy.Impl == null ? null : (_proxy.Impl as FileImageSourceImpl).File; }
			set
			{
				_proxy.Release();
				if( value == null )
					return;

				var bf = FileImageSourceCache.GetFileSource(value, TargetSize);
				_proxy.Attach(bf);
			}
		}

		internal new bool TestIsClean
		{
			get { return _proxy.Impl == null || (_proxy.Impl as FileImageSourceImpl).TestIsClean; }
		}

		ProxyImageSource _proxy;
		public FileImageSource(FileSource file)
		{
			_proxy = new ProxyImageSource(this);
			File = file;
		}

		public FileImageSource()
		{
			_proxy = new ProxyImageSource(this);
		}

		public MemoryPolicy DefaultPolicy
		{
			set
			{
				_proxy.DefaultSetPolicy(value);
			}
		}

		/** Specifies a hint for how the file resource should be kept in memory and when it can be unloaded.

		See @MemoryPolicy for more info.

		*/
		public MemoryPolicy Policy
		{
			get { return _proxy.Policy; }
			set
			{
				_proxy.Policy = value;
			}
		}
		protected override void OnPinChanged() {  _proxy.OnPinChanged(); }
		internal override void OnNativeUseChanged() { _proxy.OnNativeUseChanged(); }
		internal override void OnListenersChanged() { _proxy.OnListenersChanged(); }
		public override ImageOrientation Orientation { get { return _proxy.Orientation; } }
		public override float2 Size { get { return _proxy.Size; } }
		public override int2 PixelSize { get { return _proxy.PixelSize; } }
		public override ImageSourceState State { get { return _proxy.State; } }
		public override texture2D GetTexture() { return _proxy.GetTexture(); }
		public override byte[] GetBytes() { return _proxy.GetBytes(); }
		public override void Reload() { _proxy.Reload(); }
		public override void Load() { _proxy.Load(); }
		public override float SizeDensity { get { return Density; } }

		//shared public interface
		/** Specifies the source's pixel density.
		*/
		public float Density { get { return _proxy.Density; } set { _proxy.Density = value; } }
	}

	class FileImageSourceImpl : LoadingImageSource
	{
		FileSource _file;
		int2 _targetSize;

		[UXContent]
		public FileSource File
		{
			get { return _file; }
		}

		public FileImageSourceImpl(FileSource file, int2 targetSize)
		{
			if (file == null)
				throw new ArgumentNullException(nameof(file));

			_file = file;
			_targetSize = targetSize;
			_fileListener = new FileListener(this);
			_file.DataChanged += _fileListener.OnDataChanged;
		}

		~FileImageSourceImpl()
		{
			_file.DataChanged -= _fileListener.OnDataChanged;
		}

		FileListener _fileListener;
		class FileListener
		{
			[WeakReference]
			FileImageSourceImpl _impl;
			public FileListener(FileImageSourceImpl impl) { _impl = impl; }
			public void OnDataChanged(object s, object a)
			{
				var impl = _impl;
				if (impl != null)
					impl.Reload();
			}
		}

		string _loadedStamp;

		string FileStamp()
		{
			if (_file is BundleFileSource)
				return null;
			try
			{
				var info = new Uno.IO.FileInfo(_file.Name);
				if (!info.Exists)
					return null;
				return info.LastWriteTimeUtc.ToString() + "/" + info.Length;
			}
			catch (Exception)
			{
				return null;
			}
		}

		internal int2 TargetSize { get { return _targetSize; } }

		internal void ReloadIfFileChanged()
		{
			if (State == ImageSourceState.Failed)
			{
				Reload();
				return;
			}
			if (_loadedStamp == null || !IsLoaded)
				return;
			var stamp = FileStamp();
			if (stamp != null && stamp != _loadedStamp)
				Reload();
		}

		public void SyncLoad()
		{
			if (IsLoaded)
			{
				MarkUsed();
				return;
			}

			_loadedStamp = FileStamp();
			try
			{
				var data = _file.ReadAllBytes();
				data = ImageBackgroundLoad.ResizeImage(data, _targetSize);
				_orientation = ExifData.FromByteArray(data).Orientation;
				if (NeedsTexture)
				{
					MakeContextCurrent();
					SetImage(_file.Name, data, TextureLoader.Load2D(_file.Name, data), int2(0));
				}
				else
					SetImage(_file.Name, data, null, ImageBackgroundLoad.PixelSizeOf(data));
			}
			catch (Exception e)
			{
				Cleanup(CleanupReason.Failed);
				OnError("Loading image from file failed. " + e.Message, e);
			}
		}

		ImageOrientation _orientation = ImageOrientation.Identity;
		public override ImageOrientation Orientation
		{
			get { return _orientation; }
		}

		protected override void AttemptLoad()
		{
			if (Policy.BundlePreload)
			{
				SyncLoad();
				return;
			}

			_loading = true;
			_loadedStamp = FileStamp();
			var imageBackgroundLoad = new ImageBackgroundLoad(_file, _targetSize, SuccessCallback, FailureCallback);
			imageBackgroundLoad.MakeTexture = NeedsTexture;
			imageBackgroundLoad.Dispatch();
			OnChanged();
		}

		void SuccessCallback(texture2D texture, byte[] bytes, int2 pixelSize, ImageOrientation orientation)
		{
			_loading = false;
			_orientation = orientation;
			SetImage(_file.Name, bytes, texture, pixelSize);
		}

		void FailureCallback(Exception e)
		{
			_loading = false;
			Cleanup(CleanupReason.Failed);
			OnError("Loading image from file failed. " + e.Message, e);
		}
	}
}
