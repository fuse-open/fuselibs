using Uno;
using Uno.Testing;
using Fuse.Elements;
using Fuse.Controls;
using FuseTest;

namespace Fuse.Gestures.Test
{
	public class ReorderTest : TestBase
	{
		int _from = -1;
		int _to = -1;
		string _value;
		int _count;

		void OnReordered(object s, ReorderedArgs args)
		{
			_from = args.From;
			_to = args.To;
			_value = args.Value;
			_count++;
		}

		void Reset()
		{
			_from = _to = -1;
			_value = null;
			_count = 0;
		}

		static void DragAndHold(TestRootPanel root, float2 from, float2 to)
		{
			root.PointerPress(from);
			root.PointerSlide(from, to, 300);
			for (int i = 0; i < 20; ++i)
				root.PointerMove(to);
		}

		static void Settle(TestRootPanel root, int frames = 60)
		{
			for (int i = 0; i < frames; ++i)
				root.StepFrame();
		}

		static float Y(Element e)
		{
			return e.WorldPosition.Y;
		}

		[Test]
		public void DragDownMakesRoomAndReports()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 155));
				Settle(root, 30);
				Assert.AreEqual(130, Y(p.a), 1);
				Assert.AreEqual(0, Y(p.b), 0.5f);
				Assert.AreEqual(50, Y(p.c), 0.5f);
				Assert.AreEqual(100, Y(p.d), 0.5f);
				Assert.AreEqual(1.0, p.aReordering.Progress);
				Assert.AreEqual(1.0, p.bActive.Progress);
				Assert.AreEqual(1.0, p.listActive.Progress);
				Assert.AreEqual(0, _count);

				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(1, _count);
				Assert.AreEqual(0, _from);
				Assert.AreEqual(3, _to);
				Assert.AreEqual("a", _value);
				Assert.AreEqual(0.0, p.aReordering.Progress);
				Assert.AreEqual(0.0, p.bActive.Progress);

				Settle(root, 120);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				Assert.AreEqual(50, Y(p.b), 0.5f);
				Assert.AreEqual(150, Y(p.d), 0.5f);
				Assert.AreEqual(null, p.a.FirstChild<Translation>());
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
			}
		}

		[Test]
		public void AxisLimitsTheDrag()
		{
			var p = new UX.Reorder.Narrow();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50, 25), float2(200, 155));
				Settle(root, 5);
				Assert.AreEqual(float2(0, 130), p.a.WorldPosition.XY, 1);
				root.PointerRelease();
				Settle(root, 120);
			}

			p = new UX.Reorder.Narrow();
			p.reorder.Axis = ReorderAxis.Both;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50, 25), float2(200, 155));
				Settle(root, 5);
				Assert.AreEqual(float2(150, 130), p.a.WorldPosition.XY, 1);
				root.PointerRelease();
				Settle(root, 120);
			}

			p = new UX.Reorder.Narrow();
			p.reorder.Axis = ReorderAxis.Horizontal;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50, 25), float2(200, 155));
				Settle(root, 5);
				Assert.AreEqual(float2(150, 0), p.a.WorldPosition.XY, 1);
				root.PointerRelease();
				Settle(root, 120);
			}

			var g = new UX.Reorder.Grid();
			using (var root = TestRootPanel.CreateWithChild(g, int2(150, 400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25, 25), float2(75, 75));
				Settle(root, 5);
				Assert.AreEqual(float2(50, 50), g.g0.WorldPosition.XY, 1);
				root.PointerRelease();
				Settle(root, 120);
			}
		}

		[Test]
		public void DraggedItemStaysInsideTheScrollView()
		{
			var p = new UX.Reorder.Clip();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200, 300)))
			{
				Settle(root, 2);
				var third = p.first.NextSibling<Panel>().NextSibling<Panel>();
				DragAndHold(root, float2(100, 225), float2(100, 10));
				Settle(root, 5);
				Assert.AreEqual(100, third.WorldPosition.Y, 1);
				root.PointerMove(float2(100, 299));
				Settle(root, 5);
				Assert.AreEqual(250, third.WorldPosition.Y, 1);
				root.PointerRelease();
				Settle(root, 120);
			}
		}

		static int CountRows(Visual list)
		{
			var n = 0;
			for (var c = list.FirstChild<Visual>(); c != null; c = c.NextSibling<Visual>())
				if (c.FirstChild<Reorderable>() != null)
					n++;
			return n;
		}

		[Test]
		public void RecycledListKeepsTheDraggedRow()
		{
			var p = new UX.Reorder.Recycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				var row = p.list.FirstChild<Panel>();
				while (row != null && row.FirstChild<Reorderable>() == null)
					row = row.NextSibling<Panel>();
				var reorderable = row.FirstChild<Reorderable>();
				Assert.AreEqual("r0", reorderable.Value);
				Assert.IsTrue(CountRows(p.list) < 20);

				DragAndHold(root, float2(100, 25), float2(100, 190));
				for (int i = 0; i < 300; ++i)
					root.StepFrameJS();
				Assert.IsTrue(p.scroll.ScrollPosition.Y > 1500);
				Assert.IsTrue(p.reorder.IsDragging);
				Assert.IsTrue(CountRows(p.list) < 20);
				Assert.AreEqual(row, reorderable.Parent);
				Assert.AreEqual("r0", reorderable.Value);
				Assert.IsTrue(row.WorldPosition.Y > 100 && row.WorldPosition.Y < 200);

				root.PointerRelease();
				for (int i = 0; i < 120; ++i)
					root.StepFrameJS();
				var log = p.log.Value;
				Assert.IsTrue(log.StartsWith("0>"));
				Assert.IsTrue(log.EndsWith(":r0"));
				var to = int.Parse(log.Substring(2, log.IndexOf(":") - 2));
				Assert.IsTrue(to > 30);
				Assert.IsTrue(CountRows(p.list) < 20);
				Assert.IsTrue(row.WorldPosition.Y > 100 && row.WorldPosition.Y < 200);
				AssertRecycledOrder(p.list, to);
			}
		}

		[Test]
		public void RecycledDropAfterLongScrollSlidesIntoPlace()
		{
			var p = new UX.Reorder.Recycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				var row = p.list.FirstChild<Panel>();
				while (row != null && row.FirstChild<Reorderable>() == null)
					row = row.NextSibling<Panel>();
				DragAndHold(root, float2(100, 25), float2(100, 190));
				for (int i = 0; i < 240; ++i)
					root.StepFrameJS();
				root.PointerSlide(float2(100, 190), float2(100, 100), 300);
				for (int i = 0; i < 20; ++i)
					root.PointerMove(float2(100, 100));
				for (int i = 0; i < 30; ++i)
					root.StepFrameJS();
				Assert.AreEqual(75, row.WorldPosition.Y, 0.5f);
				root.PointerRelease();
				var last = 75f;
				for (int i = 0; i < 15; ++i)
				{
					root.StepFrameJS();
					Assert.AreNotEqual(null, row.Parent);
					var y = row.WorldPosition.Y;
					Assert.IsTrue(y >= last - 0.01f && y < 98);
					last = y;
				}
				var log = p.log.Value;
				var to = int.Parse(log.Substring(2, log.IndexOf(":") - 2));
				Assert.AreEqual(97.5f, row.WorldPosition.Y, 0.5f);
				Assert.AreEqual(row.WorldPosition.Y - 50, AnyRowWithValue(p.list, "r" + to).WorldPosition.Y, 0.5f);
				Assert.AreEqual(row.WorldPosition.Y + 50, AnyRowWithValue(p.list, "r" + (to + 1)).WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void RecycledDropAfterLongScrollUpKeepsOtherRowsStill()
		{
			var p = new UX.Reorder.Recycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				p.scroll.ScrollPosition = float2(0, 3000);
				for (int i = 0; i < 10; ++i)
					root.StepFrameJS();
				var row = AnyRowWithValue(p.list, "r62");
				DragAndHold(root, float2(100, row.WorldPosition.Y + 25), float2(100, 10));
				for (int i = 0; i < 90; ++i)
					root.StepFrameJS();
				var scroll = p.scroll.ScrollPosition.Y;
				var still = new Element[3];
				var stillY = new float[3];
				for (int k = 0; k < 3; ++k)
				{
					still[k] = AnyRowWithValue(p.list, "r" + (int)(scroll / 50 + 2 + k));
					stillY[k] = still[k].WorldPosition.Y;
				}
				root.PointerRelease();
				for (int i = 0; i < 20; ++i)
				{
					if (i < 5)
						root.StepFrame();
					else
						root.StepFrameJS();
					Assert.AreNotEqual(null, row.Parent);
					for (int k = 0; k < 3; ++k)
					{
						Assert.AreEqual(stillY[k], still[k].WorldPosition.Y, 3f);
						stillY[k] = still[k].WorldPosition.Y;
					}
				}
				var log = p.log.Value;
				Assert.IsTrue(log.StartsWith("62>"));
				var to = int.Parse(log.Substring(3, log.IndexOf(":") - 3));
				Assert.AreEqual(scroll, p.scroll.ScrollPosition.Y, 0.01f);
				Assert.AreEqual(to * 50 - scroll, row.WorldPosition.Y, 0.5f);
			}
		}

		static Element AnyRowWithValue(Visual list, string value)
		{
			for (var c = list.FirstChild<Element>(); c != null; c = c.NextSibling<Element>())
			{
				var r = c.FirstChild<Reorderable>();
				if (r != null && r.Value == value)
					return c;
			}
			return null;
		}

		static int MovedIndex(string value, int to)
		{
			var i = int.Parse(value.Substring(1));
			if (i == 0)
				return to;
			return i <= to ? i - 1 : i;
		}

		static void AssertRecycledOrder(Visual list, int to)
		{
			var previous = -1;
			var previousY = float.NegativeInfinity;
			for (var c = list.FirstChild<Element>(); c != null; c = c.NextSibling<Element>())
			{
				var r = c.FirstChild<Reorderable>();
				if (r == null)
					continue;
				var index = MovedIndex(r.Value, to);
				if (previous >= 0)
					Assert.AreEqual(previous + 1, index);
				Assert.IsTrue(c.ActualPosition.Y > previousY);
				previous = index;
				previousY = c.ActualPosition.Y;
			}
		}

		void LiveChange(int change, string expected)
		{
			var p = new UX.Reorder.Live();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var c = AnyRow(p.list, 2);
				DragAndHold(root, float2(100, 125), float2(100, 225));
				Settle(root, 10);
				Assert.AreEqual(200, Y(c), 1);
				if (change == 0) p.CallInsertTop.Perform();
				if (change == 1) p.CallRemoveTop.Perform();
				if (change == 2) p.CallInsertEnd.Perform();
				if (change == 3) p.CallRemoveEnd.Perform();
				root.StepFrameJS();
				Settle(root, 10);
				root.PointerMove(float2(100, 225));
				Settle(root, 10);
				Assert.AreEqual(200, Y(c), 1);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual(expected, p.log.Value);
				Assert.AreEqual(200, Y(c), 0.5f);
			}
		}

		[Test]
		public void InsertAboveDuringDrag() { LiveChange(0, "3>4:c"); }

		[Test]
		public void RemoveAboveDuringDrag() { LiveChange(1, "1>4:c"); }

		[Test]
		public void InsertBelowDuringDrag() { LiveChange(2, "2>4:c"); }

		[Test]
		public void RemoveBelowDuringDrag() { LiveChange(3, "2>4:c"); }

		void RecycledLiveChange(bool insert, int from)
		{
			var p = new UX.Reorder.Recycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				var row = AnyRow(p.list, 3);
				var reorderable = row.FirstChild<Reorderable>();
				Assert.AreEqual("r2", reorderable.Value);
				DragAndHold(root, float2(100, 125), float2(100, 190));
				for (int i = 0; i < 300; ++i)
					root.StepFrameJS();
				Assert.IsTrue(p.scroll.ScrollPosition.Y > 1500);
				if (insert)
					p.CallInsertFirst.Perform();
				else
					p.CallRemoveFirst.Perform();
				for (int i = 0; i < 20; ++i)
					root.StepFrameJS();
				Assert.IsTrue(p.reorder.IsDragging);
				Assert.AreEqual("r2", reorderable.Value);
				root.PointerMove(float2(100, 150));
				Settle(root, 5);
				root.PointerRelease();
				for (int i = 0; i < 120; ++i)
					root.StepFrameJS();
				var log = p.log.Value;
				Assert.IsTrue(log.StartsWith(from + ">"));
				Assert.IsTrue(log.EndsWith(":r2"));
				Assert.IsTrue(row.WorldPosition.Y > 50 && row.WorldPosition.Y < 200);
			}
		}

		[Test]
		public void RecycledRemoveDraggedDuringDrag()
		{
			var p = new UX.Reorder.Recycle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				var row = AnyRow(p.list, 3);
				DragAndHold(root, float2(100, 125), float2(100, 190));
				for (int i = 0; i < 300; ++i)
					root.StepFrameJS();
				Assert.IsTrue(p.reorder.IsDragging);
				p.CallRemoveR2.Perform();
				for (int i = 0; i < 20; ++i)
					root.StepFrameJS();
				Assert.IsFalse(p.reorder.IsDragging);
				Assert.AreEqual(null, row.Parent);
				root.PointerRelease();
				for (int i = 0; i < 60; ++i)
					root.StepFrameJS();
				Assert.AreEqual("", p.log.Value);
				Assert.IsTrue(CountRows(p.list) < 20);
			}
		}

		[Test]
		public void RecycledRemoveAboveDuringDrag() { RecycledLiveChange(false, 1); }

		[Test]
		public void RecycledInsertAboveDuringDrag() { RecycledLiveChange(true, 3); }

		[Test]
		public void DragUpReports()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 175), float2(100, 70));
				Settle(root, 30);
				Assert.AreEqual(100, Y(p.b), 0.5f);
				Assert.AreEqual(150, Y(p.c), 0.5f);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(3, _from);
				Assert.AreEqual(1, _to);
				Assert.AreEqual("d", _value);
			}
		}

		[Test]
		public void ReleaseInPlaceReportsNothing()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 75), float2(100, 85));
				Settle(root, 5);
				root.PointerRelease();
				Settle(root, 60);
				Assert.AreEqual(0, _count);
				Assert.AreEqual(50, Y(p.b), 0.5f);
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
			}
		}

		[Test]
		public void EachMovesTheDataItem()
		{
			var p = new UX.Reorder.Each();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var first = p.list.FirstChild<Panel>();
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 20);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("0>2:a", p.log.Value);
				Assert.AreEqual(100, Y(first), 0.5f);
				Assert.AreEqual("b", Text(p.list, 0));
				Assert.AreEqual("c", Text(p.list, 1));
				Assert.AreEqual("a", Text(p.list, 2));
				Assert.AreEqual("d", Text(p.list, 3));
				Assert.AreEqual(null, first.FirstChild<Translation>());
			}
		}

		[Test]
		public void EachRowWithoutReorderableStaysAndMakesRoom()
		{
			var p = new UX.Reorder.Fixed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var a = AnyRow(p.list, 0);
				var f = AnyRow(p.list, 1);
				var b = AnyRow(p.list, 2);
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 30);
				Assert.AreEqual(0, Y(f), 0.5f);
				Assert.AreEqual(50, Y(b), 0.5f);

				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("0>2:a", p.log.Value);
				Assert.AreEqual(0, Y(f), 0.5f);
				Assert.AreEqual(50, Y(b), 0.5f);
				Assert.AreEqual(100, Y(a), 0.5f);

				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 30);
				Assert.AreEqual(0, Y(f), 0.5f);
				root.PointerRelease();
				Settle(root, 10);
				Assert.AreEqual("0>2:a", p.log.Value);
			}
		}

		[Test]
		public void ElementWithoutReorderableSeparatesItems()
		{
			Reset();
			var p = new UX.Reorder.Header();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 125), float2(100, 10));
				Settle(root, 30);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				Assert.AreEqual(50, Y(p.h), 0.5f);
				root.PointerRelease();
				Settle(root, 60);
				Assert.AreEqual(0, _count);
				Assert.AreEqual(100, Y(p.b), 0.5f);
			}
		}

		static Element AnyRow(Visual list, int index)
		{
			var i = 0;
			for (var c = list.FirstChild<Element>(); c != null; c = c.NextSibling<Element>())
				if (i++ == index)
					return c;
			return null;
		}

		[Test]
		public void WindowedEachReportsDataIndexes()
		{
			var p = new UX.Reorder.Window();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				Assert.AreEqual("c", Text(p.list, 0));
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 20);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("2>4:c", p.log.Value);
				Assert.AreEqual("d", Text(p.list, 0));
				Assert.AreEqual("e", Text(p.list, 1));
				Assert.AreEqual("c", Text(p.list, 2));
				Assert.AreEqual("f", Text(p.list, 3));
			}
		}

		[Test]
		public void ItemStaysInItsOwnEach()
		{
			var p = new UX.Reorder.TwoEach();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var b1 = Row(p.list, 3);
				DragAndHold(root, float2(100, 125), float2(100, 275));
				Settle(root, 20);
				Assert.AreEqual(150, Y(b1), 0.5f);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("", p.log.Value);
				Assert.AreEqual("a3", Text(p.list, 2));
				Assert.AreEqual("b1", Text(p.list, 3));

				DragAndHold(root, float2(100, 175), float2(100, 275));
				Settle(root, 20);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("0>2:b1", p.log.Value);
				Assert.AreEqual("b2", Text(p.list, 3));
				Assert.AreEqual("b1", Text(p.list, 5));

				Row(p.list, 2).FirstChild<Reorderable>().MoveBy(2);
				for (int i = 0; i < 40; ++i)
					root.StepFrameJS();
				Assert.AreEqual("0>2:b1", p.log.Value);
				Assert.AreEqual("a3", Text(p.list, 2));
			}
		}

		[Test]
		public void RightToLeftRowMakesRoom()
		{
			Reset();
			var p = new UX.Reorder.Rtl();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				Assert.AreEqual(300, p.r0.WorldPosition.X, 0.5f);
				DragAndHold(root, float2(350, 25), float2(150, 25));
				Settle(root, 30);
				Assert.AreEqual(100, p.r0.WorldPosition.X, 1);
				Assert.AreEqual(300, p.r1.WorldPosition.X, 0.5f);
				Assert.AreEqual(200, p.r2.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, p.r3.WorldPosition.X, 0.5f);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(0, _from);
				Assert.AreEqual(2, _to);
				Settle(root, 120);
			}
		}

		[Test]
		public void RightToLeftRowWithMixedWidths()
		{
			var p = new UX.Reorder.RtlMixed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				Assert.AreEqual(280, p.r0.WorldPosition.X, 0.5f);
				Assert.AreEqual(40, p.r3.WorldPosition.X, 0.5f);
				DragAndHold(root, float2(340, 25), float2(160, 25));
				Settle(root, 30);
				Assert.AreEqual(320, p.r1.WorldPosition.X, 0.5f);
				Assert.AreEqual(240, p.r2.WorldPosition.X, 0.5f);
				Assert.AreEqual(40, p.r3.WorldPosition.X, 0.5f);
				root.PointerRelease();
				Settle(root, 20);
				Assert.AreEqual(120, p.r0.WorldPosition.X, 1);
				Settle(root, 120);
			}
		}

		[Test]
		public void DeferredEach()
		{
			var p = new UX.Reorder.Defer();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 10);
				Assert.AreEqual("d", Text(p.list, 3));
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 20);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("0>2:a", p.log.Value);
				Assert.AreEqual("b", Text(p.list, 0));
				Assert.AreEqual("a", Text(p.list, 2));
			}
		}

		[Test]
		public void LongList()
		{
			var p = new UX.Reorder.Long();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200, 400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				Assert.AreEqual("n499", Text(p.list, 499));
				DragAndHold(root, float2(100, 20), float2(100, 220));
				Settle(root, 20);
				root.PointerRelease();
				root.StepFrameJS();
				Settle(root, 60);
				Assert.AreEqual("0>5:n0", p.log.Value);
				Assert.AreEqual("n1", Text(p.list, 0));
				Assert.AreEqual("n0", Text(p.list, 5));
				Assert.AreEqual(null, Row(p.list, 0).FirstChild<Translation>());
			}
		}

		static Panel Row(Visual list, int index)
		{
			var i = 0;
			for (var c = list.FirstChild<Panel>(); c != null; c = c.NextSibling<Panel>())
			{
				if (c.FirstChild<Reorderable>() == null)
					continue;
				if (i++ == index)
					return c;
			}
			return null;
		}

		static string Text(Visual list, int index)
		{
			var i = 0;
			for (var c = list.FirstChild<Panel>(); c != null; c = c.NextSibling<Panel>())
			{
				if (c.FirstChild<Reorderable>() == null)
					continue;
				if (i++ == index)
					return c.FirstChild<Fuse.Controls.Text>().Value;
			}
			return null;
		}

		[Test]
		public void GridItemsReflow()
		{
			Reset();
			var p = new UX.Reorder.Grid();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(150, 400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25, 25), float2(75, 75));
				Settle(root, 30);
				Assert.AreEqual(float2(0, 0), p.g1.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(50, 0), p.g2.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(100, 0), p.g3.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(0, 50), p.g4.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(100, 50), p.g5.WorldPosition.XY, 0.5f);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(0, _from);
				Assert.AreEqual(4, _to);
			}
		}

		static float X(Element e)
		{
			return e.WorldPosition.X;
		}

		[Test]
		public void GridItemsOfDifferentSizesReflow()
		{
			Reset();
			var p = new UX.Reorder.Mixed();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				Assert.AreEqual(float2(0, 50), float2(X(p.c), Y(p.c)));
				DragAndHold(root, float2(25, 75), float2(10, 10));
				Settle(root, 40);
				Assert.AreEqual(50, X(p.a), 0.5f);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				Assert.AreEqual(0, X(p.b), 0.5f);
				Assert.AreEqual(50, Y(p.b), 0.5f);
				Assert.AreEqual(50, X(p.d), 0.5f);
				Assert.AreEqual(50, Y(p.d), 0.5f);

				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(1, _count);
				Assert.AreEqual(2, _from);
				Assert.AreEqual(0, _to);
				Settle(root, 10);
				Assert.AreEqual(0, X(p.c), 1f);
				Assert.AreEqual(0, Y(p.c), 1f);
			}
		}

		static float2 Center(Element e)
		{
			return e.WorldPosition.XY + e.ActualSize / 2;
		}

		[Test]
		public void TileDraggedOntoNeighbourMakesRoom()
		{
			Reset();
			var p = new UX.Reorder.Tiles();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(402, 900)))
			{
				Settle(root, 2);
				var home8 = p.t8.WorldPosition;
				DragAndHold(root, Center(p.t8), Center(p.t7) + float2(10, -30));
				Settle(root, 40);
				Assert.AreEqual(home8.X, p.t7.WorldPosition.X, 1);
				Assert.AreEqual(home8.Y, p.t7.WorldPosition.Y, 1);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(8, _from);
				Assert.AreEqual(7, _to);
			}
		}

		[Test]
		public void TileDroppedIntoGapAtRowEnd()
		{
			Reset();
			var p = new UX.Reorder.Tiles();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(402, 900)))
			{
				Settle(root, 2);
				var gap = float2(p.t4.WorldPosition.X + 54, p.t3.WorldPosition.Y + 54);
				DragAndHold(root, Center(p.t9), gap);
				Settle(root, 40);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(10, _from);
				Assert.AreEqual(6, _to);
			}
		}

		[Test]
		public void TileDroppedOnTileAfterWideTileTakesItsPlace()
		{
			Reset();
			var p = new UX.Reorder.WideTiles();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(402, 900)))
			{
				Settle(root, 2);
				DragAndHold(root, Center(p.t3), Center(p.t7));
				Settle(root, 40);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(4, _from);
				Assert.AreEqual(5, _to);
			}
		}

		static Element Card(Visual list, string value)
		{
			for (var c = list.FirstChild<Element>(); c != null; c = c.NextSibling<Element>())
			{
				var r = c.FirstChild<Reorderable>();
				if (r != null && r.Value == value)
					return c;
			}
			return null;
		}

		static string Values(Visual list)
		{
			var s = "";
			for (var c = list.FirstChild<Element>(); c != null; c = c.NextSibling<Element>())
			{
				var r = c.FirstChild<Reorderable>();
				if (r != null)
					s += r.Value;
			}
			return s;
		}

		static void SettleJS(TestRootPanel root, int frames)
		{
			for (int i = 0; i < frames; ++i)
				root.StepFrameJS();
		}

		[Test]
		public void CardMovesToAnotherColumn()
		{
			var p = new UX.Reorder.Board();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var x0 = Card(p.doneList, "x").WorldPosition.X;
				DragAndHold(root, float2(66, 25), float2(x0 + 66, 60));
				Settle(root, 40);
				Assert.AreEqual(0, Y(Card(p.todoList, "b")), 0.5f);
				Assert.AreEqual(50, Y(Card(p.todoList, "c")), 0.5f);
				Assert.AreEqual(0, Y(Card(p.doneList, "x")), 0.5f);
				Assert.AreEqual(100, Y(Card(p.doneList, "y")), 0.5f);
				Assert.AreEqual(0.5f, p.doneColumn.Opacity, 0.01f);
				root.PointerRelease();
				root.StepFrameJS();
				Assert.AreEqual("0>1:a:todo>done", p.log.Value);
				var a = Card(p.doneList, "a");
				Assert.AreNotEqual(null, a);
				Assert.IsTrue(Y(a) > 34 && Y(a) < 42);
				Assert.AreEqual(x0, a.WorldPosition.X, 1f);
				SettleJS(root, 60);
				Assert.AreEqual("bc", Values(p.todoList));
				Assert.AreEqual("xay", Values(p.doneList));
				Assert.AreEqual(50, Y(a), 0.5f);
				Assert.AreEqual(100, Y(Card(p.doneList, "y")), 0.5f);
				Assert.AreEqual(0, Y(Card(p.todoList, "b")), 0.5f);
				Assert.AreEqual(1f, p.doneColumn.Opacity, 0.01f);
				Assert.AreEqual(null, a.FirstChild<Translation>());
				Assert.AreEqual(null, Card(p.doneList, "y").FirstChild<Translation>());
				Assert.AreEqual(null, Card(p.todoList, "b").FirstChild<Translation>());
			}
		}

		[Test]
		public void CardDropsIntoEmptyColumn()
		{
			var p = new UX.Reorder.Board();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				DragAndHold(root, float2(66, 75), float2(333, 100));
				Settle(root, 20);
				root.PointerRelease();
				SettleJS(root, 60);
				Assert.AreEqual("1>0:b:todo>empty", p.log.Value);
				Assert.AreEqual("ac", Values(p.todoList));
				Assert.AreEqual("b", Values(p.emptyList));
				Assert.AreEqual(0, Y(Card(p.emptyList, "b")), 0.5f);
				Assert.AreEqual(50, Y(Card(p.todoList, "c")), 0.5f);
			}
		}

		[Test]
		public void RefusedColumnSendsCardHome()
		{
			var p = new UX.Reorder.Board();
			p.doneReorder.Accept = false;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				DragAndHold(root, float2(66, 25), float2(200, 60));
				Settle(root, 40);
				Assert.AreEqual(50, Y(Card(p.doneList, "y")), 0.5f);
				Assert.AreEqual(50, Y(Card(p.todoList, "b")), 0.5f);
				Assert.AreEqual(0.25f, p.doneColumn.Opacity, 0.01f);
				root.PointerRelease();
				SettleJS(root, 60);
				Assert.AreEqual("", p.log.Value);
				Assert.AreEqual("abc", Values(p.todoList));
				Assert.AreEqual(0, Y(Card(p.todoList, "a")), 0.5f);
				Assert.AreEqual(1f, p.doneColumn.Opacity, 0.01f);
				Assert.AreEqual(null, Card(p.todoList, "a").FirstChild<Translation>());
			}
		}

		[Test]
		public void CardDraggedBackHomeReordersInItsColumn()
		{
			var p = new UX.Reorder.Board();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				root.PointerPress(float2(66, 25));
				root.PointerSlide(float2(66, 25), float2(200, 60), 300);
				for (int i = 0; i < 20; ++i)
					root.StepFrame();
				Assert.AreEqual(100, Y(Card(p.doneList, "y")), 0.5f);
				root.PointerSlide(float2(200, 60), float2(66, 110), 300);
				for (int i = 0; i < 40; ++i)
					root.PointerMove(float2(66, 110));
				Settle(root, 40);
				Assert.AreEqual(50, Y(Card(p.doneList, "y")), 0.5f);
				Assert.AreEqual(1f, p.doneColumn.Opacity, 0.01f);
				root.PointerRelease();
				SettleJS(root, 60);
				Assert.AreEqual("0>2:a:todo>todo", p.log.Value);
				Assert.AreEqual("bca", Values(p.todoList));
				Assert.AreEqual("xy", Values(p.doneList));
			}
		}

		[Test]
		public void RecycledRowMovesIntoWrapPanel()
		{
			var p = new UX.Reorder.BoardMixed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 5);
				DragAndHold(root, float2(50, 25), float2(320, 25));
				Settle(root, 40);
				var t0 = Card(p.tileList, "t0");
				var t1 = Card(p.tileList, "t1");
				Assert.AreEqual(float2(200, 0), t0.WorldPosition.XY);
				Assert.AreEqual(200, t1.WorldPosition.X, 0.5f);
				Assert.AreEqual(50, t1.WorldPosition.Y, 0.5f);
				Assert.AreEqual(0, Y(Card(p.rowList, "r1")), 0.5f);
				root.PointerRelease();
				SettleJS(root, 60);
				Assert.AreEqual("0>1:r0:rows>tiles", p.log.Value);
				Assert.AreEqual("t0r0t1t2t3", Values(p.tileList));
				Assert.AreEqual(null, Card(p.rowList, "r0"));
				Assert.AreEqual(0, Y(Card(p.rowList, "r1")), 0.5f);
				var r0 = Card(p.tileList, "r0");
				Assert.AreEqual(300, r0.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, r0.WorldPosition.Y, 0.5f);
				Assert.AreEqual(null, r0.FirstChild<Translation>());
				Assert.AreEqual(null, t1.FirstChild<Translation>());
			}
		}

		[Test]
		public void CardMovesIntoRowWithOneItem()
		{
			var p = new UX.Reorder.BoardRow();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var x = Card(p.rowList, "x");
				Assert.AreEqual(float2(0, 350), x.WorldPosition.XY);
				DragAndHold(root, float2(50, 25), float2(30, 375));
				Settle(root, 40);
				Assert.AreEqual(110, x.WorldPosition.X, 0.5f);
				Assert.AreEqual(350, x.WorldPosition.Y, 0.5f);
				root.PointerRelease();
				SettleJS(root, 60);
				Assert.AreEqual("0>0:a:column>row", p.log.Value);
				Assert.AreEqual("ax", Values(p.rowList));
				Assert.AreEqual(110, x.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, Card(p.rowList, "a").WorldPosition.X, 0.5f);
				Assert.AreEqual(null, x.FirstChild<Translation>());
			}
		}

		[Test]
		public void MoveByRaisesClampedMoves()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.rc.MoveBy(-1);
				Assert.AreEqual(1, _count);
				Assert.AreEqual(2, _from);
				Assert.AreEqual(1, _to);
				p.ra.MoveBy(-1);
				Assert.AreEqual(1, _count);
				p.rd.MoveBy(5);
				Assert.AreEqual(1, _count);
				p.ra.MoveBy(10);
				Assert.AreEqual(2, _count);
				Assert.AreEqual(3, _to);
				Settle(root, 90);
				Assert.AreEqual(null, p.a.FirstChild<Translation>());
			}
		}

		[Test]
		public void HandleAndEnabled()
		{
			Reset();
			var p = new UX.Reorder.Handle();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 10);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				root.PointerRelease();
				Settle(root, 5);

				DragAndHold(root, float2(100, 75), float2(100, 140));
				Settle(root, 10);
				Assert.AreEqual(50, Y(p.b), 0.5f);
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(0, _count);

				DragAndHold(root, float2(375, 25), float2(375, 125));
				Settle(root, 10);
				Assert.AreEqual(100, Y(p.a), 1);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(1, _count);
				Assert.AreEqual(2, _to);

				Settle(root, 90);
				p.reorder.Enabled = false;
				DragAndHold(root, float2(375, 25), float2(375, 125));
				Settle(root, 10);
				Assert.AreEqual(0, Y(p.a), 0.5f);
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(1, _count);
			}
		}

		[Test]
		public void OnlyMovingItemsGetATranslation()
		{
			var p = new UX.Reorder.List();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 75));
				Settle(root, 30);
				Assert.AreNotEqual(null, p.a.FirstChild<Translation>());
				Assert.AreNotEqual(null, p.b.FirstChild<Translation>());
				Assert.AreEqual(null, p.c.FirstChild<Translation>());
				Assert.AreEqual(null, p.d.FirstChild<Translation>());
				root.PointerRelease();
				Settle(root, 120);
				Assert.AreEqual(null, p.a.FirstChild<Translation>());
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
			}
		}

		[Test]
		public void UnrootingDuringDragCleansUp()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 155));
				Settle(root, 20);
				root.Children.Remove(p);
				Settle(root, 5);
				Assert.AreEqual(null, p.a.FirstChild<Translation>());
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
				Assert.AreEqual(0.0, p.aReordering.Progress);
				Assert.IsFalse(p.reorder.IsDragging);
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(0, _count);

				root.Children.Add(p);
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 155));
				Settle(root, 30);
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(1, _count);
				Assert.AreEqual(3, _to);
			}
		}

		[Test]
		public void RemovingTheReorderEndsDrag()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 155));
				Settle(root, 20);
				p.list.Children.Remove(p.reorder);
				Settle(root, 5);
				Assert.AreEqual(null, p.a.FirstChild<Translation>());
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
				Assert.AreEqual(null, p.ra.Reorder);
				root.PointerMove(float2(100, 200));
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(0, _count);
				Assert.AreEqual(0, Y(p.a), 0.5f);
			}
		}

		[Test]
		public void RemovingDraggedItemEndsDrag()
		{
			Reset();
			var p = new UX.Reorder.List();
			p.reorder.Reordered += OnReordered;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 155));
				Settle(root, 20);
				p.list.Children.Remove(p.a);
				Settle(root, 60);
				Assert.AreEqual(0, Y(p.b), 0.5f);
				Assert.AreEqual(100, Y(p.d), 0.5f);
				Assert.AreEqual(null, p.b.FirstChild<Translation>());
				Assert.AreEqual(0.0, p.listActive.Progress);
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(0, _count);
			}
		}

		[Test]
		public void AutoScrollsNearTheEdge()
		{
			var p = new UX.Reorder.Scroll();
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(100, 25), float2(100, 190));
				Settle(root, 20);
				var y = p.scroll.ScrollPosition.Y;
				Assert.IsTrue(y > 50);
				Settle(root, 120);
				Assert.AreEqual(p.scroll.MaxScroll.Y, p.scroll.ScrollPosition.Y, 0.5f);
				root.PointerRelease();
				Settle(root, 5);
			}
		}

		[Test]
		public void ScrollBeforeDragKeepsGrabPoint()
		{
			var p = new UX.Reorder.Scroll();
			p.reorder.AutoScroll = false;
			using (var root = TestRootPanel.CreateWithChild(p, int2(200)))
			{
				Settle(root, 2);
				var item = p.list.FirstChild<Panel>();
				root.PointerPress(float2(100, 75));
				p.scroll.ScrollPosition = float2(0, 30);
				root.StepFrame();
				root.PointerSlide(float2(100, 75), float2(100, 120), 300);
				for (int i = 0; i < 10; ++i)
					root.PointerMove(float2(100, 120));
				Settle(root, 5);
				var second = item.NextSibling<Panel>();
				Assert.AreEqual(120 - 25, second.WorldPosition.Y, 1);
				root.PointerRelease();
				Settle(root, 5);
			}
		}

		Element _jumpA;
		Element _jumpB;
		float _lastA;
		float _lastB;
		float _maxJump;

		void MeasureJump()
		{
			var a = Y(_jumpA);
			var b = Y(_jumpB);
			_maxJump = Math.Max(_maxJump, Math.Max(Math.Abs(a - _lastA), Math.Abs(b - _lastB)));
			_lastA = a;
			_lastB = b;
		}

		[Test]
		public void MoveBySlidesIntoPlace()
		{
			var p = new UX.Reorder.Each();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var a = p.list.FirstChild<Panel>();
				var b = a.NextSibling<Panel>();
				_jumpA = a;
				_jumpB = b;
				_lastA = Y(a);
				_lastB = Y(b);
				_maxJump = 0;
				UpdateManager.AddAction(MeasureJump, UpdateStage.Draw);
				a.FirstChild<Reorderable>().MoveBy(2);
				for (int i = 0; i < 40; ++i)
					root.StepFrameJS();
				UpdateManager.RemoveAction(MeasureJump, UpdateStage.Draw);
				Assert.AreEqual("0>2:a", p.log.Value);
				Assert.IsTrue(_maxJump < 50);
				Assert.AreEqual(100, Y(a), 0.5f);
				Assert.AreEqual(0, Y(b), 0.5f);
				Assert.AreEqual(null, a.FirstChild<Translation>());
			}
		}

		[Test]
		public void NoJumpWhenDataChanges()
		{
			var p = new UX.Reorder.Each();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				var a = p.list.FirstChild<Panel>();
				var b = a.NextSibling<Panel>();
				DragAndHold(root, float2(100, 25), float2(100, 125));
				Settle(root, 30);
				Assert.AreEqual(0, Y(b), 0.5f);
				_jumpA = a;
				_jumpB = b;
				_lastA = Y(a);
				_lastB = Y(b);
				_maxJump = 0;
				UpdateManager.AddAction(MeasureJump, UpdateStage.Draw);
				root.PointerRelease();
				for (int i = 0; i < 40; ++i)
					root.StepFrameJS();
				UpdateManager.RemoveAction(MeasureJump, UpdateStage.Draw);
				Assert.AreEqual("0>2:a", p.log.Value);
				Assert.IsTrue(_maxJump < 5);
				Assert.AreEqual(100, Y(a), 0.5f);
				Assert.AreEqual(0, Y(b), 0.5f);
			}
		}
	}
}
