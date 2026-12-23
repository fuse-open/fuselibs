using Uno;
using Uno.Testing;
using Uno.Collections;

using Fuse.Elements;

using FuseTest;

namespace Fuse.Elements.Test
{
	class MockElement : Element
	{
		public double DrawCost;

		VisualBounds _renderBounds;
		public VisualBounds RenderBounds
		{
			get
			{
				return _renderBounds;
			}

			set
			{
				_renderBounds = value;
				InvalidateRenderBounds();
			}
		}

		public static int DrawCount;
		public override void Draw(DrawContext dc)
		{
			DrawCount++;
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			AddDrawCost(DrawCost);
		}

		protected override void OnUnrooted()
		{
			RemoveDrawCost(DrawCost);
			base.OnUnrooted();
		}

		protected override VisualBounds CalcRenderBounds()
		{
			return RenderBounds;
		}
	}

	public class ElementBatcherTest : TestBase
	{
		[Test]
		public void Basic()
		{
			using (var rootPanel = new TestRootPanel())
			{
				Assert.AreNotEqual(0, ElementAtlasFramebuffer.Size.X);
				Assert.AreNotEqual(0, ElementAtlasFramebuffer.Size.Y);

				var batcher = new ElementBatcher();
				var elements = new List<MockElement>();
				for (int i = 0; i < 20; ++i)
				{
					var elm = new MockElement() {
						DrawCost = 2,
						RenderBounds = VisualBounds.Rect(float2(0, 0), float2(10, 10))
					};

					elements.Add(elm);
					batcher.AddElement(elm);
					rootPanel.Children.Add(elm);
				}

				var dc = new DrawContext(rootPanel.RootViewport);

				foreach (var elm in elements)
				{
					Assert.IsTrue(ElementBatcher.ShouldBatchElement(elm));
				}

				MockElement.DrawCount = 0;
				batcher.Draw(dc);
				Assert.AreEqual(MockElement.DrawCount, 0);

				foreach (var elm in elements)
					Assert.AreNotEqual(elm.ElementBatchEntry, null);
			}
		}

		[Test]
		public void DisposeUnregisters()
		{
			var before = Fuse.Resources.DisposalManager.TestSoftDisposableCount;
			var beforeSize = ElementAtlasFramebufferPool.TestAtlasSizeChangedCount;
			var batcher = new ElementBatcher();
			Assert.AreEqual(before + 1, Fuse.Resources.DisposalManager.TestSoftDisposableCount);
			Assert.AreEqual(beforeSize + 1, ElementAtlasFramebufferPool.TestAtlasSizeChangedCount);
			batcher.Dispose();
			Assert.AreEqual(before, Fuse.Resources.DisposalManager.TestSoftDisposableCount);
			Assert.AreEqual(beforeSize, ElementAtlasFramebufferPool.TestAtlasSizeChangedCount);
		}

		[Test]
		public void FramebuffersOnDemand()
		{
			using (var rootPanel = new TestRootPanel())
			{
				rootPanel.CleanLowMemory();
				Assert.AreEqual(0, ElementAtlasFramebufferPool.TestFramebufferCount);

				var first = UseFramebuffer();
				var second = UseFramebuffer();
				Assert.AreEqual(2, ElementAtlasFramebufferPool.TestFramebufferCount);

				//a second use takes the same one
				first.Pin();
				first.Unpin();
				Assert.AreEqual(2, ElementAtlasFramebufferPool.TestFramebufferCount);

				//one that is no longer needed is taken again
				first.Dispose();
				first = UseFramebuffer();
				Assert.AreEqual(2, ElementAtlasFramebufferPool.TestFramebufferCount);

				first.Dispose();
				second.Dispose();
			}
		}

		[Test]
		public void FramebufferLimit()
		{
			using (var rootPanel = new TestRootPanel())
			{
				rootPanel.CleanLowMemory();

				var used = new List<ElementAtlasFramebuffer>();
				for (int i = 0; i < 20; ++i)
					used.Add(UseFramebuffer());

				_collected = 0;
				foreach (var one in used)
					one.FramebufferCollected += OnCollected;

				//the least recently used is taken, which is not in use now
				used[0].Pin();
				used[2].Pin();
				used.Add(UseFramebuffer());
				Assert.AreEqual(20, ElementAtlasFramebufferPool.TestFramebufferCount);
				Assert.AreEqual(1, _collected);
				Assert.AreEqual(used[1], _lastCollected);

				used[0].Unpin();
				used[2].Unpin();
				foreach (var one in used)
				{
					one.FramebufferCollected -= OnCollected;
					one.Dispose();
				}
			}
		}

		static ElementAtlasFramebuffer UseFramebuffer()
		{
			var one = new ElementAtlasFramebuffer();
			one.Pin();
			one.Unpin();
			return one;
		}

		int _collected;
		object _lastCollected;
		void OnCollected(object sender, EventArgs args)
		{
			_collected++;
			_lastCollected = sender;
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void MoveAfterFirstDraw()
		{
			const float tolerance = 2.0f / 255;

			var p = new UX.ElementBatcher.MoveAfterFirstDraw();
			using (var root = TestRootPanel.CreateWithChild(p, int2(40, 110)))
			{
				var edgeMargin = 1;

				using (var fb = root.CaptureDraw())
				{
					fb.AssertSolidRectangle(float4(1, 0, 0, 1), new Recti(int2(0 + edgeMargin, 100 + edgeMargin), int2(20 - 2 * edgeMargin, 10 - 2 * edgeMargin)), tolerance);
				}

				p._translation.X = 15;
				root.StepFrame();

				using (var fb = root.CaptureDraw())
				{
					fb.AssertSolidRectangle(float4(1, 0, 0, 1), new Recti(int2(15 + edgeMargin, 100 + edgeMargin), int2(20 - 2 * edgeMargin, 10 - 2 * edgeMargin)), tolerance);
					fb.AssertPixel(float4(0, 0, 0, 0), int2(15 - edgeMargin, 105));
				}

			}
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void ScaledFromZero()
		{
			ScaledFrom(0, 0);
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void ScaledFromAlmostZero()
		{
			ScaledFrom(1e-6f, 45);
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void RotatedAndScaledFromZero()
		{
			ScaledFrom(0, 45);
		}

		//an element that is first drawn at almost no size must be captured again when it has grown
		void ScaledFrom(float scale, float degrees)
		{
			const float tolerance = 2.0f / 255;

			var p = new UX.ElementBatcher.ScaledFromZero();
			p._rotation.Degrees = degrees;
			p._scaling.X = scale;
			using (var root = TestRootPanel.CreateWithChild(p, int2(40, 120)))
			{
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(float4(0, 0, 0, 0), int2(25, 110), tolerance);

				p._scaling.X = 1;
				root.StepFrame();

				using (var fb = root.CaptureDraw())
					fb.AssertSolidRectangle(float4(1, 0, 0, 1), new Recti(int2(26, 106), int2(8, 8)), tolerance);
			}
		}

		[Test]
		[Ignore("Fails on macOS (InvalidFramebufferOperation)", "HOST_MAC && !MOBILE")]
		public void ZeroSizeAfterFirstDraw()
		{
			var p = new UX.ElementBatcher.ZeroSizeAfterFirstDraw();
			using (var root = TestRootPanel.CreateWithChild(p, int2(10, 13)))
			{
				// Due to precision issues while blitting on AMD hardware, we sadly need a surprisingly
				// large tolerance here. The test still tests what it tries too, though.
				var tolerance = 3.0f / 255;

				using (var fb = root.CaptureDraw())
				{
					fb.AssertSolidRectangle(float4(0, 0, 1, 1), new Recti(int2(0,  0), int2(10,  1)), tolerance); // Guard
					fb.AssertSolidRectangle(float4(0, 1, 0, 1), new Recti(int2(0,  1), int2(10, 10)), tolerance);
					fb.AssertSolidRectangle(float4(1, 0, 0, 1), new Recti(int2(0, 11), int2(10,  1)), tolerance); // Poison
					fb.AssertSolidRectangle(float4(0, 0, 1, 1), new Recti(int2(0, 12), int2(10,  1)), tolerance); // Guard
				}

				p.Poison.Height = 0;
				p.Poison.Background = null;
				root.StepFrame();

				using (var fb = root.CaptureDraw())
				{
					fb.AssertSolidRectangle(float4(0, 0, 1, 1), new Recti(int2(0,  0), int2(10,  1)), tolerance); // Guard
					fb.AssertSolidRectangle(float4(0, 1, 0, 1), new Recti(int2(0,  1), int2(10, 10)), tolerance);
					fb.AssertSolidRectangle(float4(0, 0, 1, 1), new Recti(int2(0, 11), int2(10,  1)), tolerance); // Guard
				}
			}
		}
	}
}
