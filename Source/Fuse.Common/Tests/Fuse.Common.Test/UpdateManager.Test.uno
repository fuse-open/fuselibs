using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Test
{
	public class UpdateManagerTest : TestBase
	{
		void Nothing() { }

		[Test]
		public void HadWorkListener()
		{
			using (var root = new TestRootPanel())
			{
				root.StepFrame(0.1f);
				Assert.IsFalse(UpdateManager.HadWork);

				UpdateManager.AddAction(Nothing);
				root.IncrementFrame();
				Assert.IsTrue(UpdateManager.HadWork);
				root.IncrementFrame();
				Assert.IsTrue(UpdateManager.HadWork);

				UpdateManager.RemoveAction(Nothing);
				root.IncrementFrame();
				Assert.IsFalse(UpdateManager.HadWork);
			}
		}

		int _ran;
		void Run() { _ran++; }

		[Test]
		public void HadWorkBackground()
		{
			using (var root = new TestRootPanel())
			{
				root.StepFrame(0.1f);

				UpdateManager.AddBackgroundAction(Run);
				root.IncrementFrame();
				Assert.AreEqual(1, _ran);
				Assert.IsFalse(UpdateManager.HadWork);

				UpdateManager.RemoveAction(Run);
				root.IncrementFrame();
				Assert.AreEqual(1, _ran);
			}
		}

		[Test]
		public void HadWorkHousekeeping()
		{
			using (var root = new TestRootPanel())
			{
				var frame = FramebufferPool.Frame;
				Timer.Wait(1, Run);
				root.StepFrame(0.1f);
				Assert.IsTrue(FramebufferPool.Frame > frame);
				Assert.IsFalse(UpdateManager.HadWork);
			}
		}

		[Test]
		public void HadWorkOnce()
		{
			using (var root = new TestRootPanel())
			{
				root.StepFrame(0.1f);

				UpdateManager.AddOnceAction(Nothing);
				root.IncrementFrame();
				Assert.IsTrue(UpdateManager.HadWork);
				root.IncrementFrame();
				Assert.IsFalse(UpdateManager.HadWork);

				UpdateManager.AddDeferredAction(Nothing, UpdateStage.Layout);
				root.IncrementFrame();
				Assert.IsTrue(UpdateManager.HadWork);
				root.IncrementFrame();
				Assert.IsFalse(UpdateManager.HadWork);
			}
		}
	}
}
