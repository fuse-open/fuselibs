using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.ScrollViewTest
{
	public class RecycleEffectsTest : TestBase
	{
		static readonly float[] Positions = new float[] { 0, 9000, 1200, 14000, 0, 7525, 175, 14800, 2400 };

		void Settle(TestRootPanel root)
		{
			for (int i = 0; i < 6; ++i)
				root.StepFrame();
		}

		bool IsFullyVisible(float y)
		{
			return y >= 0 && y + 50 <= 200;
		}

		void VerifyClipHits(UX.EachRecycleClip p)
		{
			var checkedRows = 0;
			for (int i = 0; i < p.list.Children.Count; ++i)
			{
				var row = p.list.Children[i] as Fuse.Controls.Panel;
				if (row == null || row.Color.W == 0)
					continue;
				var y = row.ActualPosition.Y - p.ScrollPosition.Y;
				if (!IsFullyVisible(y))
					continue;
				var index = (int)Math.Floor(row.ActualPosition.Y / 50 + 0.5f);
				var cornerHit = p.GetHitWindowPoint(float2(5, y + 5));
				Assert.AreEqual(index % 2 == 0, cornerHit == row);
				Assert.AreEqual(row, p.GetHitWindowPoint(float2(50, y + 45)));
				++checkedRows;
			}
			Assert.IsTrue(checkedRows >= 3);
		}

		[Test]
		public void ClipPathHitTestFollowsRecycledData()
		{
			var p = new UX.EachRecycleClip();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				VerifyClipHits(p);

				for (int i = 0; i < Positions.Length; ++i)
				{
					p.ScrollPosition = float2(0, Positions[i]);
					Settle(root);
					VerifyClipHits(p);
				}
			}
		}

		[Test]
		public void ClipPathDrawsRecycledRows()
		{
			var p = new UX.EachRecycleClip();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);

				for (int i = 0; i < Positions.Length; ++i)
				{
					p.ScrollPosition = float2(0, Positions[i]);
					Settle(root);

					using (var fb = root.CaptureDraw())
					{
						var checkedRows = 0;
						for (int c = 0; c < p.list.Children.Count; ++c)
						{
							var row = p.list.Children[c] as Fuse.Controls.Panel;
							if (row == null || row.Color.W == 0)
								continue;
							var y = row.ActualPosition.Y - p.ScrollPosition.Y;
							if (!IsFullyVisible(y))
								continue;
							var index = (int)Math.Floor(row.ActualPosition.Y / 50 + 0.5f);
							var top = (int)y;
							fb.AssertPixel(index % 2 == 0 ? float4(1, 0, 0, 1) : float4(0, 0, 0, 0), int2(5, top + 5), 0.02f);
							fb.AssertPixel(float4(1, 0, 0, 1), int2(50, top + 45), 0.02f);
							++checkedRows;
						}
						Assert.IsTrue(checkedRows >= 3);
					}
				}
			}
		}

		[Test]
		public void MaskAppliesToRecycledRows()
		{
			var p = new UX.EachRecycleMask();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);

				for (int i = 0; i < Positions.Length; ++i)
				{
					p.ScrollPosition = float2(0, Positions[i]);
					Settle(root);

					using (var fb = root.CaptureDraw())
					{
						var checkedRows = 0;
						for (int c = 0; c < p.list.Children.Count; ++c)
						{
							var row = p.list.Children[c] as Fuse.Controls.Panel;
							if (row == null || row.Color.W == 0)
								continue;
							var y = row.ActualPosition.Y - p.ScrollPosition.Y;
							if (!IsFullyVisible(y))
								continue;
							var top = (int)y;
							fb.AssertPixel(float4(1, 0, 0, 1), int2(12, top + 12), 0.02f);
							fb.AssertPixel(float4(0, 1, 0, 1), int2(37, top + 12), 0.02f);
							fb.AssertPixel(float4(0, 0, 1, 1), int2(12, top + 37), 0.02f);
							fb.AssertPixel(float4(0, 0, 0, 0), int2(37, top + 37), 0.02f);
							++checkedRows;
						}
						Assert.IsTrue(checkedRows >= 3);
					}
				}
			}
		}

		[Test]
		public void DropShadowFollowsRecycledRows()
		{
			var p = new UX.EachRecycleShadow();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);

				for (int i = 0; i < Positions.Length; ++i)
				{
					p.ScrollPosition = float2(0, Positions[i]);
					Settle(root);

					using (var fb = root.CaptureDraw())
					{
						var checkedRows = 0;
						for (int c = 0; c < p.list.Children.Count; ++c)
						{
							var row = p.list.Children[c] as Fuse.Controls.Panel;
							if (row == null || row.Children.Count == 0)
								continue;
							var y = row.ActualPosition.Y - p.ScrollPosition.Y;
							if (!IsFullyVisible(y))
								continue;
							var index = (int)Math.Floor(row.ActualPosition.Y / 50 + 0.5f);
							var top = (int)y;
							if (index % 3 == 0)
							{
								fb.AssertPixel(float4(0, 0, 0, 0), int2(50, top + 25), 0.02f);
								fb.AssertPixel(float4(0, 0, 0, 0), int2(33, top + 25), 0.02f);
							}
							else
							{
								fb.AssertPixel(float4(1, 0, 0, 1), int2(50, top + 25), 0.02f);
								fb.AssertPixel(float4(0, 0, 0, 0.5f), int2(33, top + 25), 0.45f);
							}
							++checkedRows;
						}
						Assert.IsTrue(checkedRows >= 3);
					}
				}
			}
		}
	}
}
