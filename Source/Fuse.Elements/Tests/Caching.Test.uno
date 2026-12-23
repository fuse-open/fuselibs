using Uno;
using Uno.Testing;
using Uno.Compiler;
using Fuse.Elements;
using Fuse;
using FuseTest;
using OpenGL;

namespace Fuse.Test
{

	public class CachingTest : TestBase
	{
		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void SubpixelCaching()
		{
			var p = new UX.SubpixelCaching();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100, 200)))
			using (var fb = root.CaptureDraw())
			{
				float eps = 1.0f / 255;

				// left border
				fb.AssertPixel(float4(0, 0, 0, 0), int2(0, 50), eps);
				fb.AssertPixel(float4(0, 0, 0, 0), int2(0, 150), eps);

				fb.AssertPixel(float4(0.375f, 0, 0, 0.375f), int2(1, 50), eps);
				fb.AssertPixel(float4(0, 0.375f, 0, 0.375f), int2(1, 150), eps);

				// right border
				fb.AssertPixel(float4(0.125f, 0, 0, 0.125f), int2(99, 50), eps);
				fb.AssertPixel(float4(0, 0.125f, 0, 0.125f), int2(99, 150), eps);

				fb.AssertPixel(float4(0.5f, 0, 0, 0.5f), int2(98, 50), eps);
				fb.AssertPixel(float4(0, 0.5f, 0, 0.5f), int2(98, 150), eps);

				// top border
				fb.AssertPixel(float4(0.125f, 0, 0, 0.125f), int2(50,  99), eps);
				fb.AssertPixel(float4(0, 0.125f, 0, 0.125f), int2(50, 199), eps);

				fb.AssertPixel(float4(0.5f, 0, 0, 0.5f), int2(50, 98), eps);
				fb.AssertPixel(float4(0, 0.5f, 0, 0.5f), int2(50, 198), eps);

				// bottom border
				fb.AssertPixel(float4(0, 0, 0, 0), int2(50, 0), eps);
				fb.AssertPixel(float4(0, 0, 0, 0), int2(50, 100), eps);

				fb.AssertPixel(float4(0.375f, 0, 0, 0.375f), int2(50, 1), eps);
				fb.AssertPixel(float4(0, 0.375f, 0, 0.375f), int2(50, 101), eps);
			}
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void ScaledFromZero()
		{
			const float tolerance = 2.0f / 255;

			var p = new UX.Caching.ScaledFromZero();
			using (var root = TestRootPanel.CreateWithChild(p, int2(20, 20)))
			{
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(float4(0, 0, 0, 0), int2(5, 10), tolerance);

				p._scaling.X = 1;
				root.StepFrame();

				using (var fb = root.CaptureDraw())
					fb.AssertSolidRectangle(float4(0.5f, 0, 0, 0.5f), new Recti(int2(6, 6), int2(8, 8)), tolerance);
			}
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void BorderIssue()
		{
			var p = new UX.Caching.BorderIssue();
			using (var root = TestRootPanel.CreateWithChild(p, int2(32, 32)))
			using (var fb = root.CaptureDraw())
			{
				for (int y = -15; y < 16; ++y)
				{
					for (int x = -15; x < 16; ++x)
					{
						int manhattanDistance = Math.Max(Math.Abs(x), Math.Abs(y));

						// check red rectangle
						if (manhattanDistance < 4)
							fb.AssertPixel(float4(1, 0, 0, 1), int2(16 + x, 16 + y));

						// check outside red and green rectangle
						if (manhattanDistance > 6)
							fb.AssertPixel(float4(0, 0, 0, 0), int2(16 + x, 16 + y));
					}
				}
			}
		}

		[Test]
		public void ScaledSubtreeSkipsDrawCacheAndBatching()
		{
			var scaling = new Scaling();
			scaling.Factor = 1.0f;

			var child = new Fuse.Controls.Panel();
			child.Width = 80;
			child.Height = 30;
			child.Color = float4(1, 0, 0, 1);

			var parent = new Fuse.Controls.Panel();
			parent.Children.Add(scaling);
			parent.Children.Add(child);

			using (var root = TestRootPanel.CreateWithChild(parent, int2(300, 200)))
			{
				root.TestDraw();
				Assert.IsFalse(Cache.IsScaledUp(child));
				Assert.IsTrue(ElementBatcher.ShouldBatchElement(child));

				// Zoomed out stays eligible for caching/batching
				scaling.Factor = 0.75f;
				root.TestDraw();
				Assert.IsFalse(Cache.IsScaledUp(child));
				Assert.IsTrue(ElementBatcher.ShouldBatchElement(child));

				// Zoomed in (>1.05x) bypasses 1x bitmap caching & batching unless CachingMode.Always
				scaling.Factor = 2.5f;
				root.TestDraw();
				Assert.IsTrue(Cache.IsScaledUp(child));
				Assert.IsFalse(ElementBatcher.ShouldBatchElement(child));

				child.CachingMode = CachingMode.Always;
				Assert.IsTrue(ElementBatcher.ShouldBatchElement(child));

				// Returning to 1.0x restores default caching/batching eligibility
				child.CachingMode = CachingMode.Optimized;
				scaling.Factor = 1.0f;
				root.TestDraw();
				Assert.IsFalse(Cache.IsScaledUp(child));
				Assert.IsTrue(ElementBatcher.ShouldBatchElement(child));
			}
		}
	}
}
