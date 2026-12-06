using Uno;
using Uno.Testing;

using Fuse;
using Fuse.Controls;
using Fuse.Triggers;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class BusyPanel : Panel
	{
		BusyTask _task;
		protected override void OnRooted()
		{
			base.OnRooted();
			BusyTask.SetBusy(this, ref _task, BusyTaskActivity.Loading);
		}
	}

	public class BusyTest : TestBase
	{
		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void StillBusy() { LeakCheck.AssertFreed(NewStillBusy); }
		static Node NewStillBusy() { return new UX.Leaks.StillBusy(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void FailedImage() { LeakCheck.AssertFreed(NewFailedImage, 1, true); }
		static Node NewFailedImage() { return new UX.Leaks.FailedImage(); }

		[Test]
		public void BusyAgainWhenRooted()
		{
			var parent = new Panel();
			var busy = new BusyPanel();
			parent.Children.Add(busy);
			using (var root = TestRootPanel.CreateWithChild(parent))
			{
				Assert.IsTrue(BusyTask.IsBusy(parent));
				parent.Children.Remove(busy);
				root.IncrementFrame();
				Assert.IsFalse(BusyTask.IsBusy(parent));
				parent.Children.Add(busy);
				root.IncrementFrame();
				Assert.IsTrue(BusyTask.IsBusy(parent));
			}
		}

		[Test]
		public void FailedEachRemoved()
		{
			var e = new UX.Leaks.FailedEach();
			using (var root = TestRootPanel.CreateWithChild(e))
			{
				root.StepFrameJS();
				Assert.AreEqual(BusyTaskActivity.None, BusyTask.GetBusyActivity(e.C));

				e.CallFail.Perform();
				root.StepFrameJS();
				Assert.AreEqual(BusyTaskActivity.Failed, BusyTask.GetBusyActivity(e.C));

				e.C.Children.Remove(e.E);
				root.IncrementFrame();
				Assert.AreEqual(BusyTaskActivity.None, BusyTask.GetBusyActivity(e.C));
			}
		}

		[Test]
		public void IsBusyMatch()
		{
			var parent = new Panel();
			var busy = new BusyPanel();
			parent.Children.Add(busy);
			using (var root = TestRootPanel.CreateWithChild(parent))
			{
				Assert.IsTrue(BusyTask.IsBusy(parent));
				Assert.IsTrue(BusyTask.IsBusy(parent, BusyTaskMatch.OnlyDescendents));
				Assert.IsFalse(BusyTask.IsBusy(parent, BusyTaskMatch.Parent));
				Assert.IsTrue(BusyTask.IsBusy(busy, BusyTaskMatch.Parent));
				Assert.IsFalse(BusyTask.IsBusy(busy, BusyTaskMatch.OnlyDescendents));
			}
		}
	}
}
