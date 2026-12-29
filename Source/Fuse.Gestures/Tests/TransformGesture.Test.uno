using Uno;
using Uno.Testing;

using Fuse.Elements;

using FuseTest;

namespace Fuse.Gestures.Test
{
	public class TransformGestureTest : TestBase
	{
		static void MoveBoth(TestRootPanel root, float2 a0, float2 b0, float2 a1, float2 b1, int steps = 20)
		{
			for (int i=1; i <= steps; ++i)
			{
				var f = i / (float)steps;
				root.PointerMove(Math.Lerp(a0, a1, f), 0);
				root.PointerMove(Math.Lerp(b0, b1, f), 1);
			}
		}

		static void Pinch(TestRootPanel root, float2 a0, float2 b0, float2 a1, float2 b1)
		{
			root.PointerPress(a0, 0);
			root.PointerPress(b0, 1);
			MoveBoth(root, a0, b0, a1, b1);
		}

		static void Begin(TestRootPanel root, float2 a, float2 b)
		{
			root.PointerPress(a, 0);
			root.PointerPress(b, 1);
			root.PointerMove(a + float2(-6,0), 0);
			root.PointerMove(b + float2(6,0), 1);
		}

		[Test]
		public void PinchKeepsFocus()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				var a = float2(250,290);
				var b = float2(330,310);
				Begin(root, a, b);
				a += float2(-6,0);
				b += float2(6,0);
				var la = p.content.WindowToLocal(a);
				var lb = p.content.WindowToLocal(b);
				var a1 = float2(180,270);
				var b1 = float2(385,330);
				MoveBoth(root, a, b, a1, b1);
				Assert.IsTrue(p.trans.ZoomFactor > 2);
				Assert.AreEqual((la+lb)/2, p.content.WindowToLocal((a1+b1)/2), 0.5f);
			}
		}

		[Test]
		public void RotateAndZoomKeepsFingers()
		{
			var p = new UX.TransformGesture.Rotate();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				var a = float2(100,120);
				var b = float2(180,140);
				Begin(root, a, b);
				a += float2(-6,0);
				b += float2(6,0);
				var la = p.content.WindowToLocal(a);
				var lb = p.content.WindowToLocal(b);
				var a1 = float2(150,60);
				var b1 = float2(260,200);
				MoveBoth(root, a, b, a1, b1);
				Assert.IsTrue(Math.Abs(p.trans.Rotation) > 0.4f);
				Assert.AreEqual(la, p.content.WindowToLocal(a1), 0.5f);
				Assert.AreEqual(lb, p.content.WindowToLocal(b1), 0.5f);
			}
		}

		[Test]
		public void LiftOneFingerKeepsPanning()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				for (int lift=0; lift < 2; ++lift)
				{
					p.trans.ZoomFactor = 1;
					p.trans.Translation = float2(0);
					var a = float2(120,200);
					var b = float2(280,200);
					Pinch(root, float2(180,200), float2(220,200), a, b);
					var zoom = p.trans.ZoomFactor;
					Assert.IsTrue(zoom > 2);

					var stay = lift == 0 ? b : a;
					var other = 1 - lift;
					root.PointerRelease(lift == 0 ? a : b, lift);
					var local = p.content.WindowToLocal(stay);
					Assert.AreEqual(zoom, p.trans.ZoomFactor, 0.001f);

					for (int i=1; i <= 10; ++i)
						root.PointerMove(stay + float2(3,4)*i, other);
					stay += float2(30,40);
					Assert.AreEqual(zoom, p.trans.ZoomFactor, 0.001f);
					Assert.AreEqual(local, p.content.WindowToLocal(stay), 0.5f);

					var back = lift == 0 ? float2(100,150) : float2(300,250);
					root.PointerPress(back, lift);
					root.PointerMove(stay, other);
					Assert.AreEqual(local, p.content.WindowToLocal(stay), 0.5f);
					root.PointerMove(back + (back - stay) * 0.2f, lift);
					Assert.IsTrue(p.trans.ZoomFactor > zoom * 1.1f);

					root.PointerRelease(back, lift);
					root.PointerRelease(stay, other);
					root.StepFrame(3);
					Assert.IsFalse(Fuse.Input.Pointer.IsPressed());
				}
			}
		}

		[Test]
		public void ReleasedFingerIsFree()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				Pinch(root, float2(180,200), float2(220,200), float2(150,200), float2(250,200));
				root.PointerRelease(float2(150,200), 0);

				var zoom = p.trans.ZoomFactor;
				root.PointerPress(float2(800,800), 0);
				root.PointerMove(float2(900,900), 0);
				Assert.AreEqual(zoom, p.trans.ZoomFactor);
				root.PointerRelease(float2(900,900), 0);
				root.PointerRelease(float2(250,200), 1);
			}
		}

		[Test]
		public void PanGlidesInsideConstraint()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				p.trans.ZoomFactor = 3;
				root.PointerSwipe(float2(100,200), float2(180,200), 600);
				var start = p.trans.Translation.X;
				root.StepFrame(3);
				Assert.IsTrue(p.trans.Translation.X > start + 10);
				Assert.IsTrue(p.trans.Translation.X * 3 <= 401);

				root.PointerSwipe(float2(100,200), float2(300,200), 900);
				root.StepFrame(4);
				Assert.AreEqual(400, p.trans.Translation.X * 3, 1);
			}
		}

		[Test]
		public void PanDoesNotGlideAfterRest()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				p.trans.ZoomFactor = 3;
				root.PointerPress(float2(100,200));
				root.PointerSlide(float2(100,200), float2(180,200), 600);
				root.StepFrame(0.3f);
				var start = p.trans.Translation.X;
				root.PointerRelease(float2(180,200));
				root.StepFrame(1);
				Assert.AreEqual(start, p.trans.Translation.X, 0.01f);
			}
		}

		[Test]
		public void PanWithoutConstraintStops()
		{
			var p = new UX.TransformGesture.Rotate();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				root.PointerSwipe(float2(100,100), float2(180,100), 600);
				var start = p.trans.Translation.X;
				root.StepFrame(1);
				Assert.AreEqual(start, p.trans.Translation.X, 0.01f);
			}
		}

		[Test]
		public void ZoomSettlesInsideLimits()
		{
			var p = new UX.TransformGesture.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				p.trans.ZoomFactor = 3.5f;
				Pinch(root, float2(20,20), float2(60,60), float2(5,5), float2(110,110));
				Assert.IsTrue(p.trans.ZoomFactor > 4);
				root.PointerRelease(float2(5,5), 0);
				root.PointerRelease(float2(110,110), 1);
				root.StepFrame(5);
				Assert.AreEqual(4, p.trans.ZoomFactor, 0.02f);
				var c = p.pan.TranslationConstraint;
				Assert.IsTrue(Math.Abs(p.trans.Translation.X * p.trans.ZoomFactor) <= c.Z + 1);
				Assert.IsTrue(Math.Abs(p.trans.Translation.Y * p.trans.ZoomFactor) <= c.W + 1);

				Pinch(root, float2(100,200), float2(300,200), float2(180,200), float2(220,200));
				root.PointerRelease(float2(180,200), 0);
				root.PointerRelease(float2(220,200), 1);
				root.StepFrame(5);
				Assert.AreEqual(1, p.trans.ZoomFactor, 0.02f);
				Assert.AreEqual(float2(0), p.trans.Translation, 1);
			}
		}

		[Test]
		public void OneFingerScrollsUntilZoomed()
		{
			var p = new UX.TransformGesture.Scroll();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				root.PointerSwipe(float2(250,300), float2(250,200), 200);
				root.StepFrame(5);
				var y = p.ScrollPosition.Y;
				Assert.IsTrue(y > 50);
				Assert.AreEqual(float2(0), p.trans.Translation);

				p.ScrollPosition = float2(0);
				root.StepFrame(2);
				p.trans.ZoomFactor = 2;
				root.PointerSwipe(float2(250,300), float2(250,200), 200);
				Assert.AreEqual(0, p.ScrollPosition.Y);
				Assert.IsTrue(p.trans.Translation.Y < -30);
				root.StepFrame(3);

				p.ScrollPosition = float2(0,400);
				root.StepFrame(2);
				root.PointerSwipe(float2(250,300), float2(250,200), 200);
				root.StepFrame(5);
				Assert.IsTrue(p.ScrollPosition.Y > 450);
			}
		}

		[Test]
		public void PanAfterPinch()
		{
			var p = new UX.TransformGesture.Scroll();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Pinch(root, float2(240,180), float2(260,220), float2(200,120), float2(300,280));
				root.PointerRelease(float2(200,120), 0);
				root.PointerRelease(float2(300,280), 1);
				root.StepFrame(2);
				var y = p.trans.Translation.Y;
				root.PointerSwipe(float2(250,300), float2(250,240), 150);
				Assert.AreEqual(0, p.ScrollPosition.Y);
				Assert.IsTrue(p.trans.Translation.Y < y - 10);
			}
		}

		[Test]
		public void PinchBeatsScroll()
		{
			var p = new UX.TransformGesture.Scroll();
			using (var root = TestRootPanel.CreateWithChild(p, int2(500)))
			{
				Pinch(root, float2(250,180), float2(250,220), float2(250,100), float2(250,300));
				Assert.IsTrue(p.trans.ZoomFactor > 1.5f);
				Assert.AreEqual(0, p.ScrollPosition.Y);
			}
		}
	}
}
