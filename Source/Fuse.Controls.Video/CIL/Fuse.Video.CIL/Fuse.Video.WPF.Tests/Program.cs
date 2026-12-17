using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using Fuse.Video.CILInterface;

namespace Fuse.Video.WPF.Tests
{
	sealed class FakeGL : IGL
	{
		public int BindCount;
		public int TexImageCount;
		public int TexSubImageCount;
		public int LastWidth;
		public int LastHeight;
		public int LastTexture;
		public IntPtr LastDataPtr;

		public void BindTexture(int target, int texture)
		{
			BindCount++;
			LastTexture = texture;
		}

		public void TexImage2D(int target, int level, int internalFormat, int width, int height, int border, int format, int type, IntPtr data)
		{
			TexImageCount++;
			LastWidth = width;
			LastHeight = height;
			LastDataPtr = data;
		}

		public void TexSubImage2D(int target, int level, int xoffset, int yoffset, int width, int height, int format, int type, IntPtr pixels)
		{
			TexSubImageCount++;
			LastWidth = width;
			LastHeight = height;
			LastDataPtr = pixels;
		}
	}

	sealed class FakeMediaPlayerAdapter : IMediaPlayerAdapter
	{
		public event EventHandler MediaOpened;
		public event EventHandler<string> MediaFailed;

		public int OpenCount;
		public int PlayCount;
		public int PauseCount;
		public int StopCount;
		public int CloseCount;
		public int WidthReadCount;
		public int HeightReadCount;
		public int DurationReadCount;
		public int PositionReadCount;
		public int PositionWriteCount;
		public int CopyFrameCount;

		public bool CanPause { get; set; } = true;

		int _width;
		public int RawWidth
		{
			get => _width;
			set => _width = value;
		}

		int _height;
		public int RawHeight
		{
			get => _height;
			set => _height = value;
		}

		public double RawDuration { get; set; } = 120.0;
		public TimeSpan RawPosition { get; set; } = TimeSpan.Zero;
		public double Volume { get; set; } = 1.0;

		public int NaturalVideoWidth
		{
			get
			{
				WidthReadCount++;
				return _width;
			}
		}

		public int NaturalVideoHeight
		{
			get
			{
				HeightReadCount++;
				return _height;
			}
		}

		public double DurationSeconds
		{
			get
			{
				DurationReadCount++;
				return RawDuration;
			}
		}

		public TimeSpan Position
		{
			get
			{
				PositionReadCount++;
				return RawPosition;
			}
			set
			{
				PositionWriteCount++;
				RawPosition = value;
			}
		}

		public void Open(Uri source) => OpenCount++;
		public void Play() => PlayCount++;
		public void Pause() => PauseCount++;
		public void Stop() => StopCount++;
		public void Close() => CloseCount++;

		public bool CopyFramePixels(int width, int height, IntPtr pixelBuffer, int bufferSize, int stride)
		{
			CopyFrameCount++;
			if (bufferSize > 0 && pixelBuffer != IntPtr.Zero)
				Marshal.WriteByte(pixelBuffer, 0, (byte)(CopyFrameCount & 0xFF));
			return true;
		}

		public void RaiseMediaOpened() => MediaOpened?.Invoke(this, EventArgs.Empty);
		public void RaiseMediaFailed(string message) => MediaFailed?.Invoke(this, message);

		public void ResetReadCounters()
		{
			WidthReadCount = 0;
			HeightReadCount = 0;
			DurationReadCount = 0;
			PositionReadCount = 0;
			PositionWriteCount = 0;
		}
	}

	static class Program
	{
		static void Assert(bool condition, string message)
		{
			if (!condition)
				throw new Exception("Assertion failed: " + message);
		}

		static void AssertEqual<T>(T expected, T actual, string label)
		{
			if (!EqualityComparer<T>.Default.Equals(expected, actual))
				throw new Exception($"Assertion failed ({label}): expected {expected}, got {actual}");
		}

		static void TestPausedZeroPollingAndSizeCaching()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 256, RawHeight = 256, RawDuration = 251.5 };
			using var video = new Video(gl, adapter);

			bool loadedCalled = false;
			video.LoadFile("C:\\temp\\test.mp4", () => loadedCalled = true, err => throw new Exception(err));
			adapter.RaiseMediaOpened();
			Assert(loadedCalled, "MediaOpened should invoke loaded callback");

			// First frame after open must be marked dirty so initial frame renders immediately.
			Assert(video.IsFrameAvaiable, "First frame after MediaOpened must be available");
			AssertEqual(256, video.Width, "Width after open");
			AssertEqual(256, video.Height, "Height after open");
			AssertEqual(251.5, video.Duration, "Duration after open");

			// Reset counters and simulate 1,000 idle 240Hz ticks while paused.
			adapter.ResetReadCounters();
			for (int i = 0; i < 1000; i++)
			{
				AssertEqual(256, video.Width, "Cached width");
				AssertEqual(256, video.Height, "Cached height");
				AssertEqual(251.5, video.Duration, "Cached duration");
				Assert(!video.IsFrameAvaiable, "Paused idle tick must not report available frame");
				AssertEqual(0.0, video.Position, "Cached paused position");
			}

			AssertEqual(0, adapter.WidthReadCount, "Zero NaturalVideoWidth COM calls when cached");
			AssertEqual(0, adapter.HeightReadCount, "Zero NaturalVideoHeight COM calls when cached");
			AssertEqual(0, adapter.DurationReadCount, "Zero Duration COM calls when cached");
			AssertEqual(0, adapter.PositionReadCount, "Zero Position COM calls while paused");
		}

		static void TestDelayedNaturalSizeFallback()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 0, RawHeight = 0 };
			using var video = new Video(gl, adapter);

			video.LoadUrl("https://example.com/v.mp4", () => { }, _ => { });
			adapter.RaiseMediaOpened();

			// Dimensions not yet reported on open -> falls back to live query until > 0.
			AssertEqual(0, video.Width, "Width while unknown");
			AssertEqual(0, video.Height, "Height while unknown");
			Assert(adapter.WidthReadCount >= 2, "Should fall back to NaturalVideoWidth when <= 0");

			adapter.RawWidth = 640;
			adapter.RawHeight = 360;
			AssertEqual(640, video.Width, "Width once available");
			AssertEqual(360, video.Height, "Height once available");

			adapter.ResetReadCounters();
			for (int i = 0; i < 100; i++)
			{
				AssertEqual(640, video.Width, "Width cached once positive");
				AssertEqual(360, video.Height, "Height cached once positive");
			}
			AssertEqual(0, adapter.WidthReadCount, "No further Width COM calls after positive cache");
			AssertEqual(0, adapter.HeightReadCount, "No further Height COM calls after positive cache");
		}

		static void TestSeekWhilePausedMarksFrameDirty()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 256, RawHeight = 256 };
			using var video = new Video(gl, adapter);

			video.LoadFile("C:\\temp\\test.mp4", () => { }, _ => { });
			adapter.RaiseMediaOpened();
			Assert(video.IsFrameAvaiable, "Initial frame");
			Assert(!video.IsFrameAvaiable, "Idle paused");

			// Seek while paused -> Position reflects seek immediately and next tick renders frame.
			video.Position = 84.5;
			AssertEqual(84.5, video.Position, "Paused seek position");
			Assert(video.IsFrameAvaiable, "Seek while paused must mark frame dirty");

			// Subsequent paused ticks return false with zero COM polling.
			adapter.ResetReadCounters();
			for (int i = 0; i < 50; i++)
			{
				Assert(!video.IsFrameAvaiable, "Post-seek paused idle tick");
				AssertEqual(84.5, video.Position, "Cached post-seek position");
			}
			AssertEqual(0, adapter.PositionReadCount, "Zero Position COM calls after seek frame consumed");
		}

		static void TestPlaybackCadenceGating240HzAnd60FpsAndBackwardLoop()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 256, RawHeight = 256 };
			using var video = new Video(gl, adapter);

			video.LoadFile("C:\\temp\\test.mp4", () => { }, _ => { });
			adapter.RaiseMediaOpened();
			Assert(video.IsFrameAvaiable, "Initial open frame");

			// Play at 240Hz display tick cadence (4.1667ms/tick) for 1 second -> <= 60 uploads (4x fewer).
			video.Play();
			int uploads240 = 0;
			for (int tick = 1; tick <= 240; tick++)
			{
				adapter.RawPosition = TimeSpan.FromMilliseconds(tick * (1000.0 / 240.0));
				if (video.IsFrameAvaiable)
					uploads240++;
			}
			Assert(uploads240 >= 58 && uploads240 <= 62,
				$"Expected ~60 uploads over 240 ticks at 240Hz, got {uploads240}");

			// 60fps video (16.667ms/tick): every single frame passes >= 16.0ms gate.
			int uploads60 = 0;
			var startMs = adapter.RawPosition.TotalMilliseconds;
			for (int frame = 1; frame <= 60; frame++)
			{
				adapter.RawPosition = TimeSpan.FromMilliseconds(startMs + frame * (1000.0 / 60.0));
				if (video.IsFrameAvaiable)
					uploads60++;
			}
			AssertEqual(60, uploads60, "60fps video must not drop frames under 16ms gate");

			// Backward loop jump (e.g., 2.0s -> 0.0s) triggers immediately via Math.Abs delta.
			adapter.RawPosition = TimeSpan.Zero;
			Assert(video.IsFrameAvaiable, "Backward loop jump must report frame available immediately");

			// Pause snapshots current position, shows the picture it stopped at and stops polling.
			adapter.RawPosition = TimeSpan.FromSeconds(12.25);
			video.Pause();
			Assert(video.IsFrameAvaiable, "The picture it was paused at");
			adapter.ResetReadCounters();
			AssertEqual(12.25, video.Position, "Paused position snapshot");
			Assert(!video.IsFrameAvaiable, "No frame polling after Pause()");
			AssertEqual(0, adapter.PositionReadCount, "Zero Position COM calls after Pause()");

			// A video that is over is paused again on every update.
			var pauses = adapter.PauseCount;
			for (int i = 0; i < 10; i++)
			{
				video.Pause();
				Assert(!video.IsFrameAvaiable, "No frame when paused again");
			}
			AssertEqual(pauses, adapter.PauseCount, "Zero Pause COM calls while paused");
			AssertEqual(0, adapter.PositionReadCount, "Zero Position COM calls while paused again");

			// Stop resets position to 0 and marks frame dirty.
			video.Stop();
			AssertEqual(0.0, video.Position, "Position reset on Stop()");
			Assert(video.IsFrameAvaiable, "Frame dirty after Stop()");
		}

		static void TestPlaybackCadenceOnOtherDisplays()
		{
			foreach (var hz in new[] { 60, 75, 90, 120, 144, 165, 240 })
			{
				var adapter = new FakeMediaPlayerAdapter { RawWidth = 256, RawHeight = 256 };
				using var video = new Video(new FakeGL(), adapter);
				video.LoadFile("C:\\temp\\test.mp4", () => { }, _ => { });
				adapter.RaiseMediaOpened();
				video.Play();
				_ = video.IsFrameAvaiable;

				int uploads = 0;
				for (int tick = 1; tick <= hz * 10; tick++)
				{
					adapter.RawPosition = TimeSpan.FromSeconds(tick / (double)hz);
					if (video.IsFrameAvaiable)
						uploads++;
				}
				Assert(uploads >= 595 && uploads <= 630, $"Expected about 60 uploads per second at {hz} Hz, got {uploads / 10.0}");
			}
		}

		static void TestPinnedPixelBufferReuseResizeAndDispose()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 64, RawHeight = 32 };
			var video = new Video(gl, adapter);

			video.LoadFile("C:\\temp\\test.mp4", () => { }, _ => { });
			adapter.RaiseMediaOpened();

			Assert(!video.IsPixelBufferPinned, "No pinned buffer before first UpdateTexture");

			// Frame 1: allocates & pins buffer, uploads via TexImage2D.
			video.UpdateTexture(7);
			Assert(video.IsPixelBufferPinned, "Buffer must stay pinned after UpdateTexture");
			var ptr1 = gl.LastDataPtr;
			Assert(ptr1 != IntPtr.Zero, "Pinned buffer pointer must be non-zero");
			AssertEqual(1, gl.TexImageCount, "First upload uses TexImage2D");
			AssertEqual(0, gl.TexSubImageCount, "First upload does not use TexSubImage2D");

			// Frames 2..21: same size & handle -> exact same pinned pointer & TexSubImage2D.
			for (int i = 0; i < 20; i++)
			{
				video.UpdateTexture(7);
				AssertEqual(ptr1, gl.LastDataPtr, "Pinned buffer pointer must remain identical across frames");
			}
			AssertEqual(1, gl.TexImageCount, "TexImage2D count unchanged for steady frames");
			AssertEqual(20, gl.TexSubImageCount, "Steady frames use TexSubImage2D");

			// New GL texture handle at same size -> TexImage2D, still reusing same pinned buffer.
			video.UpdateTexture(9);
			AssertEqual(2, gl.TexImageCount, "Texture handle change uses TexImage2D");
			AssertEqual(ptr1, gl.LastDataPtr, "Same-size handle change reuses pinned buffer");

			// Dispose frees pin and resets size caches; second Dispose & post-Dispose calls are safe no-ops.
			video.Dispose();
			Assert(!video.IsPixelBufferPinned, "Dispose must release pinned GCHandle");
			AssertEqual(1, adapter.CloseCount, "Dispose closes media player");
			Assert(!video.IsFrameAvaiable, "Disposed video reports no available frames");
			video.UpdateTexture(9);
			AssertEqual(2, gl.TexImageCount, "UpdateTexture after Dispose is a no-op");
			video.Dispose();
			Assert(!video.IsPixelBufferPinned, "Double Dispose stays safe");

			// Resize path test: simulate resolution change via second instance before caching locks in.
			var gl2 = new FakeGL();
			var adapter2 = new FakeMediaPlayerAdapter { RawWidth = 32, RawHeight = 32 };
			using (var video2 = new Video(gl2, adapter2))
			{
				video2.UpdateTexture(11);
				Assert(video2.IsPixelBufferPinned, "Pinned at 32x32");
				AssertEqual(1, gl2.TexImageCount, "Initial TexImage2D at 32x32");
				// Simulate stream resize when dimensions update cleanly.
				video2.ResetSizeCacheForTest();
				adapter2.RawWidth = 128;
				adapter2.RawHeight = 64;
				video2.UpdateTexture(11);
				Assert(video2.IsPixelBufferPinned, "Re-pinned cleanly at 128x64");
				AssertEqual(2, gl2.TexImageCount, "Resize uses TexImage2D");
				AssertEqual(128, gl2.LastWidth, "Uploaded resized width");
				AssertEqual(64, gl2.LastHeight, "Uploaded resized height");
			}
		}

		static void TestSeekWhilePlayingAndErrorCallbacks()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 128, RawHeight = 128 };
			var video = new Video(gl, adapter);

			string lastError = null;
			video.LoadUrl("https://example.com/v.mp4", () => { }, err => lastError = err);
			adapter.RaiseMediaOpened();
			Assert(video.IsFrameAvaiable, "Initial open frame");

			video.Play();
			adapter.RawPosition = TimeSpan.FromSeconds(5.0);
			Assert(video.IsFrameAvaiable, "Advance to 5.0s");

			// Tiny 3ms seek while playing (< 16ms gate) still triggers immediate upload via _frameDirty.
			video.Position = 5.003;
			Assert(video.IsFrameAvaiable, "Seek while playing must bypass 16ms gate immediately");

			// MediaFailed forwards error while alive, suppressed after Dispose.
			adapter.RaiseMediaFailed("decode failed");
			AssertEqual("decode failed", lastError, "MediaFailed callback");

			lastError = null;
			video.Dispose();
			adapter.RaiseMediaFailed("late failure");
			AssertEqual<string>(null, lastError, "No callback after Dispose");
		}

		static void TestZeroPerFrameAllocationIdleAndSteadyUpdate()
		{
			var gl = new FakeGL();
			var adapter = new FakeMediaPlayerAdapter { RawWidth = 64, RawHeight = 64, RawDuration = 60.0 };
			using var video = new Video(gl, adapter);

			video.LoadFile("C:\\temp\\test.mp4", () => { }, _ => { });
			adapter.RaiseMediaOpened();
			Assert(video.IsFrameAvaiable, "Consume open frame");
			video.UpdateTexture(5); // Warm up buffer allocation + JIT

			long idleBefore = GC.GetAllocatedBytesForCurrentThread();
			for (int i = 0; i < 1000; i++)
			{
				_ = video.Width;
				_ = video.Height;
				_ = video.Duration;
				_ = video.Position;
				_ = video.IsFrameAvaiable;
			}
			long idleAlloc = GC.GetAllocatedBytesForCurrentThread() - idleBefore;
			AssertEqual(0L, idleAlloc, "Zero heap allocations across 1,000 idle ticks");

			long uploadBefore = GC.GetAllocatedBytesForCurrentThread();
			for (int i = 0; i < 50; i++)
				video.UpdateTexture(5);
			long uploadAlloc = GC.GetAllocatedBytesForCurrentThread() - uploadBefore;
			AssertEqual(0L, uploadAlloc, "Zero heap allocations across 50 steady UpdateTexture calls");
		}

		static void TestRealWpfAdapterSmoke()
		{
			var gl = new FakeGL();
			using var video = new Video(gl);
			AssertEqual(0, video.Width, "Unopened WPF video width");
			AssertEqual(0, video.Height, "Unopened WPF video height");
			Assert(!video.IsFrameAvaiable, "Unopened WPF video has no frame");
			Assert(!video.IsPixelBufferPinned, "Unopened WPF video has no pinned buffer");
		}

		[STAThread]
		static int Main()
		{
			var tests = new (string Name, Action Run)[]
			{
				(nameof(TestPausedZeroPollingAndSizeCaching), TestPausedZeroPollingAndSizeCaching),
				(nameof(TestDelayedNaturalSizeFallback), TestDelayedNaturalSizeFallback),
				(nameof(TestSeekWhilePausedMarksFrameDirty), TestSeekWhilePausedMarksFrameDirty),
				(nameof(TestPlaybackCadenceGating240HzAnd60FpsAndBackwardLoop), TestPlaybackCadenceGating240HzAnd60FpsAndBackwardLoop),
				(nameof(TestPlaybackCadenceOnOtherDisplays), TestPlaybackCadenceOnOtherDisplays),
				(nameof(TestPinnedPixelBufferReuseResizeAndDispose), TestPinnedPixelBufferReuseResizeAndDispose),
				(nameof(TestSeekWhilePlayingAndErrorCallbacks), TestSeekWhilePlayingAndErrorCallbacks),
				(nameof(TestZeroPerFrameAllocationIdleAndSteadyUpdate), TestZeroPerFrameAllocationIdleAndSteadyUpdate),
				(nameof(TestRealWpfAdapterSmoke), TestRealWpfAdapterSmoke),
			};

			foreach (var (name, run) in tests)
			{
				run();
				Console.WriteLine("OK: " + name);
			}

			Console.WriteLine($"Fuse.Video.WPF.Tests passed ({tests.Length}/{tests.Length}).");
			return 0;
		}
	}
}
