using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Animations.Test
{
	public class PlayerTest : TestBase
	{
		[Test]
		public void StableClosed()
		{
			var p = new UX.PlayerClosed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,1000)))
			{
				var player = p.A1.CreatePlayer(p);
				try
				{

					Assert.AreEqual(0, player.Progress);
					Assert.AreEqual(1, player.RemainTime);

					Assert.IsFalse(player.TestIsStarted);

					player.PlayToEnd();
					Assert.IsTrue(player.TestIsStarted);

					root.StepFrame(0.2f);
					Assert.AreEqual(0.2f, player.Progress);

					root.StepFrame(0.9f);
					Assert.AreEqual(1f, player.Progress);
					Assert.IsFalse(player.TestIsStarted);
				}
				finally
				{
					player.Disable();
				}
			}
		}
		
		[Test]
		public void StableOpen()
		{
			var p = new UX.PlayerOpen();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,1000)))
			{
				var player = p.A1.CreatePlayer(p);
				Assert.IsFalse(player.TestIsStarted);

				player.PlayToEnd();
				Assert.IsTrue(player.TestIsStarted);

				root.StepFrame(1);
				Assert.AreEqual(0.2f,player.Progress);
				root.StepFrame(5);
				Assert.AreEqual(1f,player.Progress);

				//no new progress but still animating the open Spin
				root.StepFrame(0.5f);
				Assert.AreEqual(1f,player.Progress);
				Assert.IsTrue(player.TestIsStarted);

				//start backwards, progress updates immmediately, even if spin not done.
				player.PlayToProgress(0.8f);
				root.StepFrame(0.5f);
				Assert.AreEqual(0.9f,player.Progress);

				//long enough for spin to finish
				root.StepFrame(1);
				Assert.AreEqual(0.8f,player.Progress);
				Assert.IsFalse(player.TestIsStarted);
			}
		}

		[Test]
		public void RetimeForward()
		{
			var p = new UX.PlayerRetime();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				root.StepFrame(0.2f);
				Assert.AreEqual(20, p.T.X, 1e-3);

				p.W.TimeMultiplier = 2;
				root.StepFrame(0.2f);
				Assert.AreEqual(60, p.T.X, 1e-3);
				root.StepFrame(0.2f);
				Assert.AreEqual(100, p.T.X, 1e-3);
			}
		}

		[Test]
		public void RetimeBackward()
		{
			var p = new UX.PlayerRetime();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				root.StepFrame(1f);
				root.StepFrame(0.1f);
				p.W.Value = false;
				root.StepFrame(0.2f);
				Assert.AreEqual(80, p.T.X, 1e-3);

				p.W.TimeMultiplier = 0.5;
				root.StepFrame(0.4f);
				Assert.AreEqual(60, p.T.X, 1e-3);
				root.StepFrame(1.2f);
				root.StepFrame(0.1f);
				Assert.AreEqual(0, p.T.X, 1e-3);
			}
		}

		[Test]
		public void RetimeWrap()
		{
			var p = new UX.PlayerRetime();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.StepFrame(0.2f);
				var start = p.Loop.Progress;
				p.Loop.TimeMultiplier = 2;
				root.StepFrame(0.1f);
				Assert.AreEqual(start + 0.2, p.Loop.Progress, 1e-3);
				root.StepFrame(0.5f);
				Assert.AreEqual(start + 0.2, p.Loop.Progress, 1e-3);
			}
		}

		[Test]
		public void RetimeEveryFrame()
		{
			var p = new UX.PlayerRetime();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				_retime = p.W;
				UpdateManager.AddAction(Retime);
				try
				{
					for (int i = 0; i < 10; ++i)
						root.StepFrame(0.1f);
				}
				finally
				{
					UpdateManager.RemoveAction(Retime);
					_retime = null;
				}
				Assert.IsTrue(p.T.X > 80);
			}
		}

		Fuse.Triggers.WhileTrue _retime;
		void Retime()
		{
			_retime.TimeMultiplier = _retime.TimeMultiplier + 0.001;
		}
	}
}
