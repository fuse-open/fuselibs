using Uno;
using Uno.Testing;

using Fuse.Triggers;

using FuseTest;

namespace Fuse.Gestures.Test
{
	public class TapsTest : TestBase
	{
		static void Tap(TestRootPanel root)
		{
			root.PointerPress(float2(100));
			root.PointerRelease(float2(100));
		}

		static void Hold(TestRootPanel root)
		{
			root.PointerPress(float2(100));
			root.StepFrame(0.6f);
			root.PointerRelease(float2(100));
		}

		[Test]
		public void DefaultsTriggerTogether()
		{
			var p = new UX.Taps.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Tap(root);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				Tap(root);
				Assert.AreEqual(2, p.tapped.PerformedCount);
				Assert.AreEqual(1, p.doubleTapped.PerformedCount);
				Assert.AreEqual(2, p.clicked.PerformedCount);

				root.StepFrame(1);
				Hold(root);
				Assert.AreEqual(1, p.longPressed.PerformedCount);
				Assert.AreEqual(3, p.clicked.PerformedCount);
				Assert.AreEqual(2, p.tapped.PerformedCount);
			}
		}

		[Test]
		public void ExclusiveTapWaits()
		{
			var p = new UX.Taps.Exclusive();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Tap(root);
				Assert.AreEqual(0, p.tapped.PerformedCount);
				root.StepFrame(0.5f);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				root.StepFrame(1);
				Assert.AreEqual(1, p.tapped.PerformedCount);

				Tap(root);
				Tap(root);
				root.StepFrame(1);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				Assert.AreEqual(1, p.doubleTapped.PerformedCount);

				Tap(root);
				Hold(root);
				root.StepFrame(1);
				Assert.AreEqual(2, p.tapped.PerformedCount);
				Assert.AreEqual(1, p.doubleTapped.PerformedCount);
				Assert.AreEqual(1, p.longPressed.PerformedCount);
			}
		}

		[Test]
		public void ExclusiveTapAlone()
		{
			var p = new UX.Taps.OnlyTap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Tap(root);
				root.StepFrame(0.5f);
				Assert.AreEqual(1, p.tapped.PerformedCount);

				Tap(root);
				p.Children.Remove(p.target);
				root.StepFrame(1);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				p.Children.Add(p.target);
				root.StepFrame(1);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				Tap(root);
				root.StepFrame(0.5f);
				Assert.AreEqual(2, p.tapped.PerformedCount);
			}
		}

		[Test]
		public void ExclusiveLongPressIgnoresClick()
		{
			var p = new UX.Taps.Exclusive();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Hold(root);
				Assert.AreEqual(1, p.longPressed.PerformedCount);
				Assert.AreEqual(0, p.clicked.PerformedCount);

				root.StepFrame(1);
				Tap(root);
				Assert.AreEqual(1, p.clicked.PerformedCount);
			}
		}

		[Test]
		public void ExclusiveClickWaits()
		{
			var p = new UX.Taps.ExclusiveClick();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Tap(root);
				Assert.AreEqual(0, p.clicked.PerformedCount);
				root.StepFrame(0.5f);
				Assert.AreEqual(1, p.clicked.PerformedCount);
				root.StepFrame(1);
				Assert.AreEqual(1, p.clicked.PerformedCount);

				Tap(root);
				Tap(root);
				root.StepFrame(1);
				Assert.AreEqual(1, p.clicked.PerformedCount);
				Assert.AreEqual(1, p.doubleClicked.PerformedCount);

				Hold(root);
				root.StepFrame(1);
				Assert.AreEqual(1, p.clicked.PerformedCount);
				Assert.AreEqual(1, p.longPressed.PerformedCount);

				Tap(root);
				Hold(root);
				root.StepFrame(1);
				Assert.AreEqual(2, p.clicked.PerformedCount);
				Assert.AreEqual(1, p.doubleClicked.PerformedCount);
				Assert.AreEqual(2, p.longPressed.PerformedCount);

				root.PointerPress(float2(100));
				root.StepFrame(0.4f);
				root.PointerRelease(float2(100));
				root.StepFrame(0.5f);
				Assert.AreEqual(3, p.clicked.PerformedCount);
			}
		}

		[Test]
		public void ExclusiveClickRemovedWhileWaiting()
		{
			var p = new UX.Taps.ExclusiveClick();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Tap(root);
				p.Children.Remove(p.target);
				root.StepFrame(1);
				p.Children.Add(p.target);
				root.StepFrame(1);
				Assert.AreEqual(0, p.clicked.PerformedCount);
				Tap(root);
				root.StepFrame(0.5f);
				Assert.AreEqual(1, p.clicked.PerformedCount);
			}
		}

		[Test]
		public void MovingCancelsLongPress()
		{
			var p = new UX.Taps.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(50));
				root.PointerMove(float2(90));
				root.PointerMove(float2(50));
				root.StepFrame(1);
				Assert.AreEqual(0, p.longPressed.PerformedCount);
				root.PointerRelease(float2(50));

				root.StepFrame(1);
				root.PointerPress(float2(50));
				root.PointerMove(float2(58));
				root.StepFrame(1);
				Assert.AreEqual(1, p.longPressed.PerformedCount);
				root.PointerRelease(float2(58));
			}
		}

		[Test]
		public void CancelledTouchIsNotATap()
		{
			var p = new UX.Taps.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(100));
				Assert.AreEqual(1, TriggerProgress(p.pressed));
				Assert.AreEqual(1, TriggerProgress(p.captured));
				root.PointerCancel(float2(100));
				root.StepFrame(1);
				Assert.AreEqual(0, TriggerProgress(p.pressed));
				Assert.AreEqual(0, TriggerProgress(p.captured));
				Assert.IsFalse(Fuse.Input.Pointer.IsPressed());
				Assert.AreEqual(0, p.tapped.PerformedCount);
				Assert.AreEqual(0, p.clicked.PerformedCount);
				Assert.AreEqual(0, p.longPressed.PerformedCount);

				Tap(root);
				Assert.AreEqual(1, p.tapped.PerformedCount);
				Assert.AreEqual(1, p.clicked.PerformedCount);
			}
		}
	}
}
