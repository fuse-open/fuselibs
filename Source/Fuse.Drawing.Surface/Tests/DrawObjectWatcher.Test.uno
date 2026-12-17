using Uno;
using Uno.Testing;

using Fuse.Drawing;

using FuseTest;

namespace Fuse.Test
{
	public class DrawObjectWatcherTest : TestBase
	{
		class Feedback : IDrawObjectWatcherFeedback
		{
			public int Changes;
			public int Prepares;
			public int Unprepares;

			void IDrawObjectWatcherFeedback.Changed(object obj) { Changes++; }
			void IDrawObjectWatcherFeedback.Prepare(object obj) { Prepares++; }
			void IDrawObjectWatcherFeedback.Unprepare(object obj) { Unprepares++; }
		}

		[Test]
		public void StopsListeningWhenUnrooted()
		{
			var brush = new SolidColor();
			var first = new Feedback();
			var watcher = new DrawObjectWatcher();
			watcher.OnRooted(first);
			watcher.Add(brush);
			watcher.Sync();
			Assert.AreEqual(1, first.Prepares);

			watcher.OnUnrooted();
			Assert.AreEqual(1, first.Unprepares);

			var second = new Feedback();
			watcher.OnRooted(second);
			brush.Color = float4(1, 0, 0, 1);
			Assert.AreEqual(0, second.Changes);
		}

		[Test]
		public void StopsListeningToDroppedObjects()
		{
			var kept = new SolidColor();
			var dropped = new SolidColor();
			var feedback = new Feedback();
			var watcher = new DrawObjectWatcher();
			watcher.OnRooted(feedback);
			watcher.Add(kept);
			watcher.Add(dropped);
			watcher.Sync();

			watcher.Reset();
			watcher.Add(kept);
			watcher.Sync();
			Assert.AreEqual(1, feedback.Unprepares);

			dropped.Color = float4(0, 1, 0, 1);
			Assert.AreEqual(0, feedback.Changes);
			kept.Color = float4(0, 0, 1, 1);
			Assert.AreEqual(1, feedback.Changes);
		}
	}
}
