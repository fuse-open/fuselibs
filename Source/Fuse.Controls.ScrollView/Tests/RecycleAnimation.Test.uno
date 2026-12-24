using Uno;
using Uno.Collections;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.ScrollViewTest
{
	public class RecycleAnimationTest : TestBase
	{
		static string Fading(Fuse.Controls.Panel list, float maxY = 100000)
		{
			var result = "";
			for (int i = 0; i < list.Children.Count; ++i)
			{
				var row = list.Children[i] as Fuse.Controls.Panel;
				if (row != null && row.Color.W > 0 && row.Opacity > 0.01f && row.Opacity < 0.99f && row.ActualPosition.Y < maxY)
					result += (int)Math.Floor(row.ActualPosition.Y + 0.5f) + " ";
			}
			return result;
		}

		void Settle(TestRootPanel root)
		{
			for (int i = 0; i < 20; ++i)
				root.StepFrame(0.1f);
		}

		string Change(TestRootPanel root, Fuse.Controls.Panel list, Invoke call)
		{
			call.Perform();
			root.StepFrameJS();
			root.StepFrame(0.3f);
			return Fading(list);
		}

		void ScrollTo(TestRootPanel root, Fuse.Controls.ScrollView p, float y)
		{
			p.ScrollPosition = float2(0, y);
			Settle(root);
		}

		[Test]
		public void FixedInsertRemove()
		{
			var plain = new UX.EachFixedPlainAnim();
			using (var root = TestRootPanel.CreateWithChild(plain, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				Assert.AreEqual("100 ", Change(root, plain.list, plain.CallAdd));
				Settle(root);
				Assert.AreEqual("100 ", Change(root, plain.list, plain.CallRemove));
			}

			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
				Assert.AreEqual("100 ", Change(root, p.list, p.CallAdd));
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
				Assert.AreEqual("100 ", Change(root, p.list, p.CallRemove));
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
			}
		}

		[Test]
		public void FixedInsertRemoveWhenScrolled()
		{
			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				ScrollTo(root, p, 500);
				Assert.AreEqual("", Fading(p.list));
				Assert.AreEqual("600 ", Change(root, p.list, p.CallAddLate));
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
				Assert.AreEqual("600 ", Change(root, p.list, p.CallRemoveLate));
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
			}
		}

		[Test]
		public void FixedAppendAtEnd()
		{
			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				ScrollTo(root, p, 800);
				Assert.AreEqual("1000 ", Change(root, p.list, p.CallAppend));
				Settle(root);
				ScrollTo(root, p, 850);
				Assert.AreEqual(850.0f, p.ScrollPosition.Y);
			}
		}

		[Test]
		public void ScrollingDoesNotAnimate()
		{
			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				var positions = new float[] { 300, 900, 100, 700, 0, 550 };
				for (int i = 0; i < positions.Length; ++i)
				{
					p.ScrollPosition = float2(0, positions[i]);
					for (int k = 0; k < 4; ++k)
					{
						root.StepFrame(0.05f);
						Assert.AreEqual("", Fading(p.list));
					}
				}
			}
		}

		[Test]
		public void InsertDuringFlingAnimatesOnlyTheNewRow()
		{
			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				ScrollTo(root, p, 400);
				var seen = false;
				for (int k = 0; k < 24; ++k)
				{
					p.ScrollPosition = float2(0, 400 + 15 * k);
					if (k == 6)
					{
						p.CallAddLate.Perform();
						root.StepFrameJS();
					}
					root.StepFrame(0.05f);
					var f = Fading(p.list);
					if (k < 6)
						Assert.AreEqual("", f);
					else if (f != "")
					{
						Assert.AreEqual("600 ", f);
						seen = true;
					}
				}
				Assert.IsTrue(seen);
			}
		}

		[Test]
		public void VariableHeightMatchesPlain()
		{
			var plain = new UX.EachVarPlainAnim();
			string a = "";
			string b = "";
			string c = "";
			using (var root = TestRootPanel.CreateWithChild(plain, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				a = Change(root, plain.list, plain.CallAdd);
				Settle(root);
				b = Change(root, plain.list, plain.CallRemove);
				Settle(root);
				c = Change(root, plain.list, plain.CallAppend);
			}
			Assert.AreNotEqual("", a);
			Assert.AreNotEqual("", b);

			var p = new UX.EachVarRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				Assert.AreEqual(a, Change(root, p.list, p.CallAdd));
				Settle(root);
				Assert.AreEqual(b, Change(root, p.list, p.CallRemove));
				Settle(root);
				Assert.AreEqual("", Fading(p.list));
			}
		}

		[Test]
		public void IdentityReplaceAllMatchesPlain()
		{
			var plain = new UX.EachIdPlainAnim();
			string a = "";
			using (var root = TestRootPanel.CreateWithChild(plain, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				a = Change(root, plain.list, plain.CallReplace);
			}
			Assert.AreNotEqual("", a);

			var p = new UX.EachIdRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				ScrollTo(root, p, 100);
				root.StepFrame(0.1f);
				Assert.AreEqual("", Fading(p.list));
				p.ScrollPosition = float2(0, 0);
				Settle(root);
				Assert.AreEqual(a, Change(root, p.list, p.CallReplace));
			}
		}

		static Fuse.Controls.Panel Row(Fuse.Controls.Panel list, int index)
		{
			for (int i = 0; i < list.Children.Count; ++i)
			{
				var row = list.Children[i] as Fuse.Controls.Panel;
				if (row != null && row.Color.W > 0 && index-- == 0)
					return row;
			}
			return null;
		}

		[Test]
		public void MoveWithIdentityKeyKeepsTheRow()
		{
			var p = new UX.EachIdRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				var moved = Row(p.list, 1);
				var other = Row(p.list, 2);
				Assert.AreEqual("", Change(root, p.list, p.CallMove));
				Assert.AreEqual(moved, Row(p.list, 3));
				Assert.AreEqual(other, Row(p.list, 1));
				Assert.AreEqual(150, moved.ActualPosition.Y, 0.5f);
				Settle(root);
				Assert.AreEqual("100 ", Change(root, p.list, p.CallRemove));
			}
		}

		[Test]
		public void DeferredInsertRemoveMatchesPlain()
		{
			var plain = new UX.EachDeferredPlainAnim();
			string a = "";
			using (var root = TestRootPanel.CreateWithChild(plain, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				call(root, plain.CallAdd);
				a = Fading(plain.list);
			}
			Assert.AreNotEqual("", a);

			var p = new UX.EachDeferredRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				Settle(root);
				call(root, p.CallAdd);
				Assert.AreEqual(a, Fading(p.list));
			}
		}

		void call(TestRootPanel root, Invoke c)
		{
			c.Perform();
			root.StepFrameJS();
			for (int i = 0; i < 3; ++i)
				root.StepFrame(0.1f);
		}

		[Test]
		public void InitialPopulationMatchesPlain()
		{
			var plain = new UX.EachFixedPlainAnim();
			string a = "";
			using (var root = TestRootPanel.CreateWithChild(plain, int2(100,200)))
			{
				root.StepFrameJS();
				root.StepFrame(0.3f);
				a = Fading(plain.list, 200);
			}

			var p = new UX.EachFixedRecycleAnim();
			using (var root = TestRootPanel.CreateWithChild(p, int2(100,200)))
			{
				root.StepFrameJS();
				root.StepFrame(0.3f);
				Assert.AreEqual(a, Fading(p.list, 200));
			}
		}
	}
}
