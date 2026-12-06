using Uno;
using Uno.Collections;
using Uno.Testing;
using Uno.UX;
using Uno.IO;

using Fuse;
using Fuse.Controls;
using Fuse.Resources;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class ImageSourceTest : TestBase
	{
		static List<WeakReference<ImageSource>> _sources = new List<WeakReference<ImageSource>>();

		static int AliveSources()
		{
			var count = new CountAlive<ImageSource>(_sources);
			LeakCheck.InPool(count.Run);
			return count.Alive;
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void FileImageSourceFreed()
		{
			AssertSourcesFreed(NewFileImage);
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void MultiDensityImageSourceFreed()
		{
			AssertSourcesFreed(NewMultiDensityImage);
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NonBundleFileImageSourceFreed()
		{
			_backends.Clear();
			AssertSourcesFreed(NewNonBundleFileImage);
			var alive = AliveBackends();
			Assert.IsTrue(alive <= 1, "Kept " + alive + " of " + _backends.Count + " file image backends");
			_backends.Clear();
		}

		[Test]
		public void BundlePathConvertsToOneFileSource()
		{
			BundleFile file = null;
			foreach (var f in Uno.IO.Bundle.AllFiles)
				if (f.SourcePath.EndsWith("red_100x100.png"))
					file = f;
			Assert.IsTrue(file != null, "Test asset not in bundle");

			object a, b;
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), file.SourcePath, out a));
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), file.SourcePath, out b));
			Assert.IsTrue(a != null && a == b, "Two conversions of a bundle path gave different sources");
		}

		[Test]
		public void NonBundlePathsAreOneFile()
		{
			object a, b, c;
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), "/no/such/dir/a.png", out a));
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), "/no/such/dir/a.png", out b));
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), "/no/such/dir/b.png", out c));
			Assert.IsTrue(a.Equals(b) && a.GetHashCode() == b.GetHashCode(), "Same path, different files");
			Assert.IsFalse(a.Equals(c), "Different paths, same file");
		}

		static FileSource ConvertPath(string path)
		{
			object o;
			Assert.IsTrue(Marshal.TryConvertTo(typeof(FileSource), path, out o));
			return (FileSource)o;
		}

		static byte[] RedBytes()
		{
			return ((FileSource)import("Assets/red_100x100.png")).ReadAllBytes();
		}

		[Test]
		public void FailedPathImageRetried()
		{
			var path = Directory.GetUserDirectory(UserDirectory.Data) + "/retry_test.png";
			if (File.Exists(path))
				File.Delete(path);

			var a = new FileImageSource { Policy = MemoryPolicy.PreloadRetain, File = ConvertPath(path) };
			using (var dg = new RecordDiagnosticGuard())
			{
				a.Load();
				Assert.AreEqual(ImageSourceState.Failed, a.State);
				Assert.AreEqual(1, dg.DequeueAll().Count);
			}

			File.WriteAllBytes(path, RedBytes());
			var b = new FileImageSource { Policy = MemoryPolicy.PreloadRetain, File = ConvertPath(path) };
			b.Load();
			Assert.AreEqual(ImageSourceState.Ready, b.State);
			Assert.AreEqual(int2(100, 100), b.PixelSize);
			File.Delete(path);
		}

		[Test]
		public void PathImageTargetSizesKept()
		{
			var path = Directory.GetUserDirectory(UserDirectory.Data) + "/target_test.png";
			File.WriteAllBytes(path, RedBytes());

			var small = new FileImageSource { Policy = MemoryPolicy.PreloadRetain, TargetSize = int2(50, 50), File = ConvertPath(path) };
			var full = new FileImageSource { Policy = MemoryPolicy.PreloadRetain, File = ConvertPath(path) };
			small.Load();
			full.Load();
			Assert.AreEqual(int2(100, 100), full.PixelSize);
			if defined(Android || iOS)
				Assert.AreEqual(int2(50, 50), small.PixelSize);
			File.Delete(path);
		}

		static List<WeakReference<FileSource>> _backends = new List<WeakReference<FileSource>>();

		class OtherFileSource : FileSource
		{
			readonly BundleFileSource _bytes;
			public OtherFileSource(BundleFileSource bytes) : base(bytes.Name) { _bytes = bytes; }
			public override Stream OpenRead() { return _bytes.OpenRead(); }
			public override byte[] ReadAllBytes() { return _bytes.ReadAllBytes(); }
		}

		static Node NewNonBundleFileImage()
		{
			var file = new OtherFileSource((BundleFileSource)(FileSource)import("Assets/red_100x100.png"));
			_backends.Add(new WeakReference<FileSource>(file));
			var source = new FileImageSource(file);
			_sources.Add(new WeakReference<ImageSource>(source));
			return new Image { Source = source, Height = 4 };
		}

		static int AliveBackends()
		{
			var count = new CountAlive<FileSource>(_backends);
			LeakCheck.InPool(count.Run);
			return count.Alive;
		}

		static void AssertSourcesFreed(Func<Node> make)
		{
			_sources.Clear();
			LeakCheck.CountKept(make);
			var alive = AliveSources();
			Assert.IsTrue(alive <= 1, "Kept " + alive + " of " + _sources.Count + " image sources");
			_sources.Clear();
		}

		static Node NewFileImage()
		{
			var source = new FileImageSource(import("Assets/red_100x100.png"));
			_sources.Add(new WeakReference<ImageSource>(source));
			return new Image { Source = source, Height = 4 };
		}

		static Node NewMultiDensityImage()
		{
			var image = new UX.Leaks.MultiDensityImg();
			_sources.Add(new WeakReference<ImageSource>(image.Source));
			return image;
		}

		internal class CountAlive<T> where T : class
		{
			readonly List<WeakReference<T>> _refs;
			public int Alive;
			public CountAlive(List<WeakReference<T>> refs) { _refs = refs; }
			public void Run()
			{
				foreach (var r in _refs)
				{
					T s;
					if (r.TryGetTarget(out s))
						Alive++;
				}
			}
		}
	}
}
