using Uno;
using Uno.Testing;

using Fuse;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class GestureUseTest : TestBase
	{
		static Node NewUsedZoom() { return new UX.Leaks.UsedZoom(); }
		static Node NewUsedTaps() { return new UX.Leaks.UsedTaps(); }
		static Node NewUsedHold() { return new UX.Leaks.UsedHold(); }

		static void Pinch(TestRootPanel root, float amount)
		{
			root.PointerPress(float2(80,100), 0);
			root.PointerPress(float2(120,100), 1);
			for (int i=1; i <= 8; ++i)
			{
				var d = 20 + 80 * amount * i / 8;
				root.PointerMove(float2(100 - d,100 - i), 0);
				root.PointerMove(float2(100 + d,100 + i), 1);
			}
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhilePinching() { LeakCheck.AssertFreedAfterUse(NewUsedZoom, UseRemovedWhilePinching); }
		static void UseRemovedWhilePinching(TestRootPanel root)
		{
			Pinch(root, 0.6f);
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhileGliding() { LeakCheck.AssertFreedAfterUse(NewUsedZoom, UseRemovedWhileGliding); }
		static void UseRemovedWhileGliding(TestRootPanel root)
		{
			Pinch(root, 0.6f);
			root.PointerRelease(float2(40,100), 0);
			for (int i=1; i <= 5; ++i)
				root.PointerMove(float2(160 - i*12,100), 1);
			root.PointerRelease(float2(100,100), 1);
			root.IncrementFrame();
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhileSettling() { LeakCheck.AssertFreedAfterUse(NewUsedZoom, UseRemovedWhileSettling); }
		static void UseRemovedWhileSettling(TestRootPanel root)
		{
			Pinch(root, 1);
			root.PointerCancel(float2(0,100), 0);
			root.PointerCancel(float2(200,100), 1);
			root.IncrementFrame();
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWithWaitingTap() { LeakCheck.AssertFreedAfterUse(NewUsedTaps, UseRemovedWithWaitingTap); }
		static void UseRemovedWithWaitingTap(TestRootPanel root)
		{
			root.PointerPress(float2(100));
			root.PointerRelease(float2(100));
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhilePressed() { LeakCheck.AssertFreedAfterUse(NewUsedTaps, UseRemovedWhilePressed); }
		static void UseRemovedWhilePressed(TestRootPanel root)
		{
			root.PointerPress(float2(100));
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedAfterLongPress() { LeakCheck.AssertFreedAfterUse(NewUsedTaps, UseRemovedAfterLongPress); }
		static void UseRemovedAfterLongPress(TestRootPanel root)
		{
			root.PointerPress(float2(100));
			root.StepFrame(0.6f);
			root.PointerRelease(float2(100));
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhileRepeating() { LeakCheck.AssertFreedAfterUse(NewUsedHold, UseRemovedWhileRepeating); }
		static void UseRemovedWhileRepeating(TestRootPanel root)
		{
			root.PointerPress(float2(100));
			root.StepFrame(0.6f);
		}
	}
}
