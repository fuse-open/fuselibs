using Uno;
using Uno.Testing;
using Fuse;
using Fuse.Input;
using FuseTest;

namespace Fuse.Test
{
	public class PointerLoseSoftInsideTest : TestBase
	{
		static void Hold(TestRootPanel root)
		{
			for (int i = 0; i < 10; i++)
				root.StepFrame(0.1f);
		}

		[Test]
		public void LongPressWithoutLoss()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(100, 100));
				Hold(root);
				Assert.AreEqual("long", p.Result.Value);
				root.PointerRelease(float2(100, 100));
			}
		}

		[Test]
		public void CancelsLongPressAndClick()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(100, 100));
				root.StepFrame(0.1f);
				Pointer.LoseSoftCapturesInside(p.Scroll);
				Hold(root);
				root.PointerRelease(float2(100, 100));
				root.StepFrame();
				Assert.AreEqual("none", p.Result.Value);
			}
		}

		[Test]
		public void KeepsCapturesOutside()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(100, 900));
				root.StepFrame(0.1f);
				Pointer.LoseSoftCapturesInside(p.Scroll);
				Hold(root);
				Assert.AreEqual("outside", p.Result.Value);
				root.PointerRelease(float2(100, 900));
			}
		}

		int _lost;
		void OnLost() { _lost++; }

		[Test]
		public void KeepsHardCaptureInside()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				_lost = 0;
				root.PointerPress(float2(100, 100));
				Assert.IsTrue(Pointer.ModifyCapture(this, p.Row, OnLost, CaptureType.Hard, 0));
				Pointer.LoseSoftCapturesInside(p.Scroll);
				Assert.AreEqual(0, _lost);
				Assert.IsTrue(Pointer.IsCaptured(CaptureType.Hard, 0, this));
				Pointer.ReleaseCapture(this);
				root.PointerRelease(float2(100, 100));
			}
		}

		[Test]
		public void KeepsGestureMovingWithTheFinger()
		{
			var p = new UX.Pointer.LoseSoftSwipe();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(200, 100));
				root.PointerSlide(float2(200, 100), float2(200, 106), 100);
				Pointer.LoseSoftCapturesInside(p.Scroll);
				root.PointerSlide(float2(200, 106), float2(200, 300), 400);
				root.PointerRelease(float2(200, 300));
				root.StepFrame(1);
				Assert.AreEqual("down", p.Result.Value);
			}
		}

		[Test]
		public void DropsGestureAcrossTheFinger()
		{
			var p = new UX.Pointer.LoseSoftSwipe();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(200, 400));
				root.PointerSlide(float2(200, 400), float2(200, 406), 100);
				Pointer.LoseSoftCapturesInside(p.Scroll);
				root.PointerSlide(float2(200, 406), float2(20, 406), 400);
				root.PointerRelease(float2(20, 406));
				root.StepFrame(1);
				Assert.AreEqual("none", p.Result.Value);
			}
		}

		[Test]
		public void ClickerDoesNotClaimScroll()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(100, 100));
				root.StepFrame(0.1f);
				Assert.IsFalse(Pointer.IsClaimedInside(p.Scroll, 10));
				root.PointerRelease(float2(100, 100));
			}
		}

		[Test]
		public void GestureAcrossTheScrollClaimsIt()
		{
			var p = new UX.Pointer.LoseSoftSwipe();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(200, 400));
				root.PointerSlide(float2(200, 400), float2(190, 402), 100);
				Assert.IsTrue(Pointer.IsClaimedInside(p.Scroll, 2));
				root.PointerRelease(float2(190, 402));
			}
		}

		[Test]
		public void GestureAlongTheScrollDoesNotClaimIt()
		{
			var p = new UX.Pointer.LoseSoftSwipe();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(200, 400));
				root.PointerSlide(float2(200, 400), float2(199, 410), 100);
				Assert.IsFalse(Pointer.IsClaimedInside(p.Scroll, 10));
				root.PointerRelease(float2(199, 410));
			}
		}

		[Test]
		public void HardCaptureClaimsScroll()
		{
			var p = new UX.Pointer.LoseSoftInside();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400, 1000)))
			{
				root.PointerPress(float2(100, 100));
				Assert.IsTrue(Pointer.ModifyCapture(this, p.Row, OnLost, CaptureType.Hard, 0));
				Assert.IsTrue(Pointer.IsClaimedInside(p.Scroll, 100));
				Pointer.ReleaseCapture(this);
				root.PointerRelease(float2(100, 100));
			}
		}
	}
}
