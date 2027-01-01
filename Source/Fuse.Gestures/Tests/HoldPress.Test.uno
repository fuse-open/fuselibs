using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Gestures.Test
{
	public class HoldPressTest : TestBase
	{
		static void Run(TestRootPanel root, int frames)
		{
			for (int i = 0; i < frames; ++i)
				root.StepFrame(1/60f);
		}

		[Test]
		public void QuickTapAlwaysTriggers()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(50));
				root.PointerRelease(float2(50));
				Run(root, 60);
				Assert.AreEqual(1, p.hold.PerformedCount);

				root.PointerPress(float2(50));
				Run(root, 5);
				root.PointerRelease(float2(50));
				Run(root, 60);
				Assert.AreEqual(2, p.hold.PerformedCount);

				root.PointerPress(float2(450,50));
				root.PointerRelease(float2(450,50));
				Run(root, 60);
				Assert.AreEqual(0, p.faster.PerformedCount);
			}
		}

		[Test]
		public void KeepsRate()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(50));
				Run(root, 24);
				Assert.AreEqual(1, p.hold.PerformedCount);
				for (int i = 0; i < 100; ++i)
					root.StepFrame(0.022f);
				Assert.IsTrue(Math.Abs(p.hold.PerformedCount - 44) <= 1);

				var count = p.hold.PerformedCount;
				root.IncrementFrame(2);
				Run(root, 6);
				Assert.IsTrue(p.hold.PerformedCount - count <= 4);

				root.PointerRelease(float2(50));
				count = p.hold.PerformedCount;
				Run(root, 60);
				Assert.AreEqual(count, p.hold.PerformedCount);
			}
		}

		[Test]
		public void SpeedsUp()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(450,50));
				Run(root, 27);
				Assert.AreEqual(0, p.faster.PerformedCount);
				Run(root, 60);
				var early = p.faster.PerformedCount;
				Assert.IsTrue(early >= 2 && early <= 4);
				Run(root, 180);
				var before = p.faster.PerformedCount;
				Run(root, 60);
				Assert.IsTrue(Math.Abs(p.faster.PerformedCount - before - 10) <= 1);
				root.PointerRelease(float2(450,50));

				before = p.faster.PerformedCount;
				root.PointerPress(float2(450,50));
				Run(root, 27 + 60);
				Assert.AreEqual(early, p.faster.PerformedCount - before);
				root.PointerRelease(float2(450,50));
			}
		}

		[Test]
		public void StopsWhenDisabled()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(50));
				Run(root, 60);
				var count = p.hold.PerformedCount;
				Assert.IsTrue(count > 5);
				p.button.IsEnabled = false;
				Run(root, 60);
				Assert.AreEqual(count, p.hold.PerformedCount);
				p.button.IsEnabled = true;
				Run(root, 60);
				root.PointerRelease(float2(50));
				Run(root, 5);
				Assert.AreEqual(count, p.hold.PerformedCount);

				root.PointerPress(float2(50));
				Run(root, 2);
				root.PointerRelease(float2(50));
				Assert.AreEqual(count + 1, p.hold.PerformedCount);
			}
		}

		[Test]
		public void SlidingOffPauses()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(90,50));
				Run(root, 3);
				for (int i = 0; i < 5; ++i)
				{
					root.PointerMove(float2(110,50));
					Run(root, 1);
					root.PointerMove(float2(90,50));
					Run(root, 1);
				}
				Assert.AreEqual(1, p.hold.PerformedCount);

				root.PointerMove(float2(110,50));
				Run(root, 60);
				Assert.AreEqual(1, p.hold.PerformedCount);

				root.PointerMove(float2(90,50));
				Run(root, 60);
				Assert.IsTrue(p.hold.PerformedCount > 5);
				root.PointerRelease(float2(90,50));
			}
		}

		[Test]
		public void ScrollingDoesNotTrigger()
		{
			var p = new UX.HoldPress.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerPress(float2(50,450));
				for (int i = 1; i <= 5; ++i)
				{
					root.PointerMove(float2(50,450 - i*10));
					Run(root, 1);
				}
				Run(root, 60);
				root.PointerRelease(float2(50,400));
				Run(root, 60);
				Assert.AreEqual(0, p.inList.PerformedCount);
				Assert.IsTrue(p.scroll.ScrollPosition.Y > 20);

				p.scroll.ScrollPosition = float2(0);
				Run(root, 60);
				root.PointerPress(float2(50,450));
				Run(root, 2);
				Assert.AreEqual(0, p.inList.PerformedCount);
				root.PointerRelease(float2(50,450));
				Assert.AreEqual(1, p.inList.PerformedCount);

				Run(root, 60);
				root.PointerPress(float2(50,450));
				Run(root, 60);
				Assert.IsTrue(p.inList.PerformedCount > 5);
				root.PointerRelease(float2(50,450));
			}
		}
	}
}
