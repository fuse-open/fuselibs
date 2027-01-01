using Uno;
using Uno.Testing;
using FuseTest;

namespace Fuse.Gestures.Test
{
	public class ElasticOverflowTest : TestBase
	{
		[Test]
		public void PanFollowsBackFromOverflow()
		{
			var p = new UX.ElasticOverflow.Pan();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrame();
				root.PointerPress(float2(200,200));
				for (int x = 210; x <= 600; x += 10)
				{
					root.PointerMove(float2(x,200));
					root.StepFrame();
				}
				var pushed = p.trans.Translation.X;
				Assert.IsTrue(pushed > 100);

				for (int x = 590; x >= 400; x -= 10)
				{
					root.PointerMove(float2(x,200));
					root.StepFrame();
				}
				Assert.AreEqual(pushed - 100, p.trans.Translation.X, 0.5f);
				root.PointerRelease(float2(400,200));
			}
		}

		[Test]
		public void ZoomFollowsBackFromOverflow()
		{
			var p = new UX.ElasticOverflow.Zoom();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrame();
				root.PointerPress(float2(150,200), 0);
				root.PointerPress(float2(250,200), 1);
				root.StepFrame();
				for (int d = 5; d <= 200; d += 5)
				{
					root.PointerMove(float2(150-d,200), 0);
					root.PointerMove(float2(250+d,200), 1);
					root.StepFrame();
				}
				var pushed = p.trans.ZoomFactor;
				Assert.IsTrue(pushed > 2);

				for (int d = 195; d >= 100; d -= 5)
				{
					root.PointerMove(float2(150-d,200), 0);
					root.PointerMove(float2(250+d,200), 1);
					root.StepFrame();
				}
				Assert.AreEqual(pushed * 300f / 500f, p.trans.ZoomFactor, 0.01f);
				root.PointerRelease(float2(50,200), 0);
				root.PointerRelease(float2(350,200), 1);
			}
		}
	}
}
