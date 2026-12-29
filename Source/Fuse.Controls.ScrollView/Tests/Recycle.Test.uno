using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.ScrollViewTest
{
	public class RecycleTest : TestBase
	{
		float TopSpacer(UX.EachRecycle p)
		{
			return ((Fuse.Elements.Element)p.list.Children[1]).ActualSize.Y;
		}

		void Settle(TestRootPanel root)
		{
			for (int i = 0; i < 6; ++i)
				root.StepFrame();
		}

		[Test]
		public void KeepsOnlyNearbyRows()
		{
			var p = new UX.EachRecycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				var initial = p.list.Children.Count;
				Assert.IsTrue(initial < 20);

				p.ScrollPosition = float2(0, 10000);
				Settle(root);
				Assert.IsTrue(p.list.Children.Count <= initial + 2);
				Assert.IsTrue(TopSpacer(p) > 5000);

				p.ScrollPosition = float2(0, 0);
				Settle(root);
				Assert.AreEqual(0f, TopSpacer(p));
				Assert.IsTrue(p.list.Children.Count <= initial + 2);
			}
		}
	
		void VerifyRows(UX.EachRecycleData p, int total)
		{
			var view = Math.Max(0, Math.Min(p.ScrollPosition.Y, total * 50 - 200));
			var covered = 0;
			var first = int.MaxValue;
			var last = -1;
			for (int i = 0; i < p.list.Children.Count; ++i)
			{
				var t = p.list.Children[i] as Fuse.Controls.Text;
				if (t == null)
					continue;
				var index = (int)Math.Round(t.ActualPosition.Y / 50);
				Assert.AreEqual("" + index, t.Value);
				first = Math.Min(first, index);
				last = Math.Max(last, index);
				++covered;
			}
			Assert.IsTrue(covered <= 20);
			var wantFirst = (int)Math.Floor(view / 50);
			var wantLast = Math.Min(total - 1, (int)Math.Floor((view + 199) / 50));
			Assert.IsTrue(first <= wantFirst);
			Assert.IsTrue(last >= wantLast);
		}

		[Test]
		public void FlingJumpsKeepVisibleRowsCorrect()
		{
			var p = new UX.EachRecycleData();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				VerifyRows(p, 300);

				var jumps = new float[] { 9000, 1200, 14000, 0, 14800, 7525 };
				for (int i = 0; i < jumps.Length; ++i)
				{
					p.ScrollPosition = float2(0, jumps[i]);
					Settle(root);
					VerifyRows(p, 300);
				}

				p.ScrollPosition = float2(0, 3000);
				p.ScrollPosition = float2(0, 6000);
				p.ScrollPosition = float2(0, 2000);
				p.ScrollPosition = float2(0, 11000);
				Settle(root);
				VerifyRows(p, 300);
			}
		}

		[Test]
		public void ClearingAllItems()
		{
			var p = new UX.EachRecycleData();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				VerifyRows(p, 300);
				p.CallClear.Perform();
				root.StepFrameJS();
				Settle(root);
				var rows = 0;
				for (int i = 0; i < p.list.Children.Count; ++i)
				{
					if (p.list.Children[i] is Fuse.Controls.Text)
						++rows;
				}
				Assert.AreEqual(0, rows);
			}
		}

		[Test]
		public void DataChangesWhileRecycling()
		{
			var p = new UX.EachRecycleData();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);

				p.ScrollPosition = float2(0, 6000);
				Settle(root);
				VerifyRows(p, 300);

				p.CallGrow.Perform();
				root.StepFrameJS();
				Settle(root);
				VerifyRows(p, 400);

				p.ScrollPosition = float2(0, 19000);
				Settle(root);
				VerifyRows(p, 400);

				p.CallShrink.Perform();
				root.StepFrameJS();
				Settle(root);
				VerifyRows(p, 250);

				p.CallReset.Perform();
				root.StepFrameJS();
				Settle(root);
				VerifyRows(p, 40);

				p.ScrollPosition = float2(0, 0);
				Settle(root);
				VerifyRows(p, 40);
			}
		}

		[Test]
		public void HorizontalList()
		{
			var p = new UX.EachRecycleHorizontal();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200,100)))
			{
				Settle(root);
				var initial = p.list.Children.Count;
				Assert.IsTrue(initial < 20);

				p.ScrollPosition = float2(10000, 0);
				Settle(root);
				Assert.IsTrue(p.list.Children.Count <= initial + 2);
				Assert.IsTrue(((Fuse.Elements.Element)p.list.Children[1]).ActualSize.X > 5000);
			}
		}
	
		[Test]
		public void MixedHeights()
		{
			var p = new UX.EachRecycleMixed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				var jumps = new float[] { 3000, 9000, 20000, 500 };
				for (int i = 0; i < jumps.Length; ++i)
				{
					p.ScrollPosition = float2(0, jumps[i]);
					Settle(root);
					var view = p.ScrollPosition.Y;
					var covered = 0f;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var t = p.list.Children[j] as Fuse.Controls.Text;
						if (t == null)
							continue;
						var top = t.ActualPosition.Y;
						var bottom = top + t.ActualSize.Y;
						covered += Math.Max(0, Math.Min(bottom, view + 200) - Math.Max(top, view));
					}
					Assert.AreEqual(200f, covered);
				}
			}
		}
	
		[Test]
		public void MatchKeyTemplates()
		{
			var p = new UX.EachRecycleMatch();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				var jumps = new float[] { 0, 4000, 9000, 1500, 12000, 6100 };
				for (int i = 0; i < jumps.Length; ++i)
				{
					p.ScrollPosition = float2(0, jumps[i]);
					Settle(root);
					var view = p.ScrollPosition.Y;
					var covered = 0f;
					var previous = -1;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var t = p.list.Children[j] as Fuse.Controls.Text;
						if (t == null)
							continue;
						var index = int.Parse(t.Value);
						Assert.IsTrue(index > previous);
						previous = index;
						Assert.AreEqual(index % 3 == 0 ? 100f : 50f, t.ActualSize.Y);
						var top = t.ActualPosition.Y;
						var bottom = top + t.ActualSize.Y;
						covered += Math.Max(0, Math.Min(bottom, view + 200) - Math.Max(top, view));
					}
					Assert.AreEqual(200f, covered);
				}
			}
		}
	
		[Test]
		public void ListBelowHeader()
		{
			var p = new UX.EachRecycleHeader();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				var jumps = new float[] { 0, 2000, 9000, 14500, 400, 7000 };
				for (int i = 0; i < jumps.Length; ++i)
				{
					p.ScrollPosition = float2(0, jumps[i]);
					Settle(root);
					var view = p.ScrollPosition.Y;
					var covered = 0f;
					var rows = 0;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var e = p.list.Children[j] as Fuse.Elements.Element;
						if (e == null || e.ActualSize.Y != 50)
							continue;
						++rows;
						var top = e.ActualPosition.Y;
						covered += Math.Max(0, Math.Min(top + 50, view + 200) - Math.Max(top, view));
					}
					Assert.IsTrue(rows <= 20);
					Assert.AreEqual(Math.Max(0f, Math.Min(200f, view + 200f - 333f)), covered);
				}
			}
		}

		[Test]
		public void NestedHorizontalLists()
		{
			var p = new UX.EachRecycleNested();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200,300)))
			{
				Settle(root);
				var jumps = new float[] { 0, 5000, 12000, 800, 19000 };
				for (int i = 0; i < jumps.Length; ++i)
				{
					p.ScrollPosition = float2(0, jumps[i]);
					Settle(root);
					var carousels = 0;
					var panels = 0;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var c = p.list.Children[j] as ScrollView;
						if (c == null)
							continue;
						++carousels;
						var inner = ((Fuse.Elements.Element)c.Children[0]);
						Assert.IsTrue(inner.Children.Count <= 12);
						panels += inner.Children.Count;
					}
					Assert.IsTrue(carousels >= 3 && carousels <= 14);
					Assert.IsTrue(panels > 0);
				}
			}
		}

		[Test]
		public void MixedHeightScrollStability()
		{
			var p = new UX.EachRecycleDrift();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);

				var worst = 0f;
				var position = 0f;
				string anchor = null;
				float anchorY = 0;
				for (int step = 0; step < 300; ++step)
				{
					position += 40;
					p.ScrollPosition = float2(0, position);
					Settle(root);

					Fuse.Controls.Text found = null;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var t = p.list.Children[j] as Fuse.Controls.Text;
						if (t != null && t.Value == anchor)
							found = t;
					}

					if (found != null)
					{
						var y = found.ActualPosition.Y - p.ScrollPosition.Y;
						worst = Math.Max(worst, Math.Abs(y - (anchorY - 40)));
					}

					anchor = null;
					for (int j = 0; j < p.list.Children.Count; ++j)
					{
						var t = p.list.Children[j] as Fuse.Controls.Text;
						if (t != null && t.ActualPosition.Y >= p.ScrollPosition.Y + 20)
						{
							anchor = t.Value;
							anchorY = t.ActualPosition.Y - p.ScrollPosition.Y;
							break;
						}
					}
				}
				Assert.IsTrue(worst < 1.0f);
			}
		}

		[Test]
		public void OffsetAndLimitAreIgnoredAndReported()
		{
			var p = new UX.EachRecycleWindow();
			using (var dg = new RecordDiagnosticGuard())
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				var all = dg.DequeueAll();
				Assert.AreEqual(1, all.Count);
				Assert.IsTrue(all[0].Message.Contains("Offset and Limit are set by Recycle"));
				Assert.AreEqual(0f, ((Fuse.Elements.Element)p.list.Children[1]).ActualSize.Y);
				Assert.IsTrue(p.list.Children.Count > 5);
			}
		}

		int CountElements(UX.EachRecycleRemove p)
		{
			var n = 0;
			for (int i = 0; i < p.list.Children.Count; ++i)
				if (p.list.Children[i] is Fuse.Elements.Element)
					n++;
			return n;
		}

		[Test]
		public void RemovingTheEachRemovesItsRowsAndSpacers()
		{
			var p = new UX.EachRecycleRemove();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				p.ScrollPosition = float2(0, 3000);
				Settle(root);
				Assert.IsTrue(CountElements(p) > 2);

				p.list.Children.Remove(p.each);
				Settle(root);
				Assert.AreEqual(0, CountElements(p));
			}
		}

		[Test]
		public void KeepsScrollPositionWhenAddedAgain()
		{
			var p = new UX.EachRecycleReroot();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				p.scroll.ScrollPosition = float2(0, 3000);
				Settle(root);
				Assert.AreEqual(4800f, p.scroll.MaxScroll.Y);

				p.Children.Remove(p.holder);
				root.StepFrame();
				p.Children.Add(p.holder);
				for (int i = 0; i < 6; ++i)
				{
					root.StepFrame();
					Assert.AreEqual(4800f, p.scroll.MaxScroll.Y);
					Assert.AreEqual(3000f, p.scroll.ScrollPosition.Y);
				}
			}
		}

		[Test]
		public void FewerItemsWhileRemoved()
		{
			var p = new UX.EachRecycleReroot();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				Settle(root);
				p.scroll.ScrollPosition = float2(0, 3000);
				Settle(root);

				p.Children.Remove(p.holder);
				root.StepFrame();
				p.each.Count = 10;
				p.Children.Add(p.holder);
				Settle(root);

				Assert.AreEqual(300f, p.scroll.MaxScroll.Y);
			}
		}
	}
}
