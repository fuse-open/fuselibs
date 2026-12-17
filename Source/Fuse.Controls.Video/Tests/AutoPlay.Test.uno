using Uno;
using Uno.Graphics;
using Uno.Testing;
using Fuse.Controls.VideoImpl;
using Fuse.Triggers;
using FuseTest;

namespace Fuse.Controls.Test
{
	// The graphics backend can be exercised without a decoder, clock or media file.
	public extern(DOTNET) class VideoAutoPlayTest : TestBase
	{
		class Player : IVideoPlayer
		{
			public int Plays, Pauses;
			public double Position { get; set; }
			public float Volume { get; set; }
			public double Duration { get; set; }
			public Player() { Duration = 10; }
			public int2 Size { get { return int2(64); } }
			public int RotationDegrees { get { return 0; } }
			public VideoTexture VideoTexture { get { return null; } }
			public event EventHandler FrameAvailable { add { } remove { } }
			public event EventHandler<Exception> ErrorOccurred { add { } remove { } }
			public void Play() { Plays++; }
			public void Pause() { Pauses++; }
			public void Update() { }
			public void Dispose() { }
		}

		GraphicsVideoService Service(Video video)
		{
			return (GraphicsVideoService)video.FirstChild<VideoVisual>()._videoService;
		}

		[Test]
		public void AutoPlayUpdatesTriggersAndPlaysOnce()
		{
			var video = new Video { AutoPlay = true };
			var playing = new WhilePlaying();
			var paused = new WhilePaused();
			video.Children.Add(playing);
			video.Children.Add(paused);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var player = new Player();
				Service(video).OnLoaded(player);
				root.PumpDeferred();
				Assert.AreEqual(1, player.Plays);
				Assert.AreEqual(1, TriggerProgress(playing));
				Assert.AreEqual(0, TriggerProgress(paused));

				video.Pause();
				root.PumpDeferred();
				Assert.AreEqual(0, TriggerProgress(playing));
				Assert.AreEqual(1, TriggerProgress(paused));

				video.Resume();
				root.PumpDeferred();
				Assert.AreEqual(2, player.Plays);
				Assert.AreEqual(1, TriggerProgress(playing));
				Assert.AreEqual(0, TriggerProgress(paused));
			}
		}

		int _progressChanged;
		void OnProgressChanged(object s, Uno.UX.ValueChangedArgs<double> args)
		{
			_progressChanged++;
		}

		[Test]
		public void ProgressChangedOnlyWhenItMoves()
		{
			//the duration of a live stream is not known
			CheckProgressChanged(10);
			CheckProgressChanged(0);
		}

		void CheckProgressChanged(double duration)
		{
			var video = new Video();
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var player = new Player { Duration = duration, Position = 1 };
				Service(video).OnLoaded(player);
				root.StepFrame();

				video.ProgressChanged += OnProgressChanged;
				_progressChanged = 0;
				root.StepFrame();
				root.StepFrame();
				Assert.AreEqual(0, _progressChanged);

				player.Position = 2;
				root.StepFrame();
				root.StepFrame();
				Assert.AreEqual(1, _progressChanged);
				video.ProgressChanged -= OnProgressChanged;
			}
		}

		[Test]
		public void AutoPlayOffStaysIdle()
		{
			var video = new Video();
			var playing = new WhilePlaying();
			video.Children.Add(playing);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var player = new Player();
				Service(video).OnLoaded(player);
				root.PumpDeferred();
				Assert.AreEqual(0, player.Plays);
				Assert.AreEqual(0, TriggerProgress(playing));
			}
		}

		[Test]
		public void PauseWhileLoadingOverridesAutoPlay()
		{
			var video = new Video { AutoPlay = true };
			var paused = new WhilePaused();
			video.Children.Add(paused);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				video.Pause();
				var player = new Player();
				Service(video).OnLoaded(player);
				root.PumpDeferred();
				Assert.AreEqual(1, player.Pauses);
				Assert.AreEqual(0, player.Plays);
				Assert.AreEqual(1, TriggerProgress(paused));
			}
		}

		[Test]
		public void ExplicitPlayWhileLoadingDoesNotDoubleStart()
		{
			var video = new Video { AutoPlay = true };
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				video.Resume();
				var player = new Player();
				Service(video).OnLoaded(player);
				Assert.AreEqual(1, player.Plays);
			}
		}

		class PauseOnDuration : Uno.UX.IPropertyListener
		{
			void Uno.UX.IPropertyListener.OnPropertyChanged(Uno.UX.PropertyObject obj, Uno.UX.Selector property)
			{
				if (property == (Uno.UX.Selector)"Duration")
					((Video)obj).Pause();
			}
		}

		[Test]
		public void PauseFromReadyNotificationOverridesAutoPlay()
		{
			var video = new Video { AutoPlay = true };
			var paused = new WhilePaused();
			video.Children.Add(paused);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var listener = new PauseOnDuration();
				video.AddPropertyListener(listener);
				var player = new Player();
				Service(video).OnLoaded(player);
				video.RemovePropertyListener(listener);
				root.PumpDeferred();
				Assert.AreEqual(1, player.Pauses);
				Assert.AreEqual(0, player.Plays);
				Assert.AreEqual(1, TriggerProgress(paused));
			}
		}

		[Test]
		public void LastCommandWinsAndStopRewinds()
		{
			var video = new Video { AutoPlay = true };
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				video.Resume();
				video.Stop();
				var player = new Player { Position = 4 };
				Service(video).OnLoaded(player);
				Assert.AreEqual(0, player.Plays);
				Assert.AreEqual(1, player.Pauses);
				Assert.AreEqual(0, player.Position);
			}
		}

		[Test]
		public void ExplicitPauseDoesNotSuppressAutoPlayOnNextSource()
		{
			var video = new Video { AutoPlay = true };
			var playing = new WhilePlaying();
			video.Children.Add(playing);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var service = Service(video);
				service.OnLoaded(new Player());
				video.Pause();
				((IVideoService)service).Unload();
				var replacement = new Player();
				service.OnLoaded(replacement);
				root.PumpDeferred();
				Assert.AreEqual(1, replacement.Plays);
				Assert.AreEqual(1, TriggerProgress(playing));
			}
		}

		[Test]
		public void LoopKeepsPlayingUntilCompletion()
		{
			var video = new Video { AutoPlay = true, IsLooping = true };
			var playing = new WhilePlaying();
			var completed = new WhileCompleted();
			video.Children.Add(playing);
			video.Children.Add(completed);
			using (var root = TestRootPanel.CreateWithChild(video))
			{
				var service = Service(video);
				var player = new Player();
				service.OnLoaded(player);
				player.Position = player.Duration;
				((IVideoService)service).Update();
				root.PumpDeferred();
				Assert.AreEqual(0, player.Position);
				Assert.AreEqual(2, player.Plays);
				Assert.AreEqual(1, TriggerProgress(playing));
				Assert.AreEqual(0, TriggerProgress(completed));

				video.IsLooping = false;
				player.Position = player.Duration;
				((IVideoService)service).Update();
				root.PumpDeferred();
				Assert.AreEqual(0, TriggerProgress(playing));
				Assert.AreEqual(1, TriggerProgress(completed));
			}
		}
	}
}
