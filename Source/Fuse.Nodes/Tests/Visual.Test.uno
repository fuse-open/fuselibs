using Uno;
using Uno.Collections;
using Uno.Compiler;
using Uno.Testing;
using Uno.UX;

using Fuse;

using FuseTest;

namespace Fuse.Test
{
	public class ZOrderTestPanel: Fuse.Controls.Panel
	{
		internal int InvalidatedCount;
		protected override void OnZOrderInvalidated()
		{
			InvalidatedCount++;
		}
	}

	public class ZOrderTestChildPanel: Fuse.Controls.Panel
	{
		protected override void OnZOrderInvalidated()
		{
			throw new Exception("This shouldn't happen");
		}
	}

	public class VisualTest : TestBase
	{

		[Test]
		public void ZOrderChanged()
		{
			var p = new UX.ZOrderChanged();
			using (var r = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(3, p.InvalidatedCount);
				p.toggle.Value = true;
				r.StepFrame();
				Assert.AreEqual(4, p.InvalidatedCount);

				p.BringToFront(p.p3);
				Assert.AreEqual(5, p.InvalidatedCount);
				p.BringToFront(p.p3); // shouldn't fire the event, it's already in front
				Assert.AreEqual(5, p.InvalidatedCount);

				p.p1.ZOffset = 3;
				Assert.AreEqual(6, p.InvalidatedCount);
				p.p1.ZOffset = 3; // shouldn't fire the event, the same z-order
				Assert.AreEqual(6, p.InvalidatedCount);

				p.p2.Layer = Layer.Background;
				Assert.AreEqual(7, p.InvalidatedCount);
				p.p2.Layer = Layer.Background;
				Assert.AreEqual(7, p.InvalidatedCount);
			}
		}

		[Test]
		public void IsFlat()
		{
			var p = new UX.VisualIsFlat();
			using (var r = TestRootPanel.CreateWithChild(p))
			{
				Assert.IsTrue(p.A.IsFlat);

				Assert.IsFalse(p.B.IsFlat);
				Assert.IsFalse(p.B.IsLocalFlat);
				Assert.IsTrue(p.B.AreChildrenFlat);

				Assert.IsFalse(p.C.IsFlat);
				Assert.IsTrue(p.C.IsLocalFlat);
				Assert.IsFalse(p.C.AreChildrenFlat);

				Assert.IsFalse(p.D.IsFlat);
				Assert.IsFalse(p.E.IsLocalFlat);
				p.R1.DegreesX = 0;
				Assert.IsTrue(p.D.IsFlat);
				Assert.IsTrue(p.E.IsLocalFlat);

				Assert.IsTrue(p.F.IsFlat);
			}
		}

		[Test]
		/*
			Tests an invalidation issue https://github.com/fusetools/fuselibs-private/issues/2318
		*/
		public void HitTestBounds2318()
		{
			var p = new UX.VisualHitTestBounds();
			using (var r = TestRootPanel.CreateWithChild(p,int2(1000,800)))
			{
				Assert.IsTrue(p.B.HitTestBounds.IsEmpty);
				p.Enabler.Value = true;
				r.IncrementFrame(); //for layout
				Assert.AreEqual(float3(400,300,0), p.B.HitTestBounds.AxisMin);
				Assert.AreEqual(float3(600,500,0), p.B.HitTestBounds.AxisMax);
				p.Enabler.Value = false;
				r.IncrementFrame(); //for layout
				Assert.IsTrue(p.B.HitTestBounds.IsEmpty);
			}
		}

		[Test]
		public void ChildrenClear()
		{
			var p = new UX.Visual.ChildrenClear();
			using (var r = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(2, p.ParentA.Children.Count);
				p.ParentA.Children.Clear();
				Assert.AreEqual(0, p.ParentA.Children.Count);

				p.ParentB.Children.Add(p.ChildA);
				p.ParentB.Children.Add(p.ChildB);
				Assert.AreEqual(2, p.ParentB.Children.Count);
			}
		}

		[Test]
		public void OnParameterChanged()
		{
			var p = new UX.Visual.OnParameterChanged();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(null, p.CurrentParameter.StringValue);
				p.Parameter = "{ \"foo\" : \"bar\" }";
				root.StepFrameJS();
				Assert.AreEqual("{\"foo\":\"bar\"}", p.CurrentParameter.StringValue);
			}
		}

		[Test]
		public void LayoutRoleChange()
		{
			var p = new UX.Visual.LayoutRoleChange();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(InvalidateLayoutReason.NothingChanged,p.a.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.NothingChanged,p.b.LayoutDirty);

				p.b.LayoutRole = LayoutRole.Inert;
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged,p.a.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged,p.b.LayoutDirty);
				root.StepFrame();

				p.b.LayoutRole = LayoutRole.Inert;
				Assert.AreEqual(InvalidateLayoutReason.NothingChanged,p.a.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.NothingChanged,p.b.LayoutDirty);
			}
		}

		class Interaction
		{
			public int Cancelled;

			public Interaction(Visual visual)
			{
				visual.BeginInteraction(this, OnCancelled);
			}

			void OnCancelled()
			{
				//The interaction isn't ended, so when CancelInteractions goes round in circles it comes
				//here again, and the test fails instead of hanging
				if (++Cancelled > 1)
					throw new Exception("The interaction was cancelled again");
			}
		}

		class LinkedInteractions
		{
			readonly Visual _visual;
			public int Cancelled;

			public LinkedInteractions(Visual visual)
			{
				_visual = visual;
				visual.BeginInteraction("a", End);
				visual.BeginInteraction("b", End);
			}

			void End()
			{
				Cancelled++;
				_visual.EndInteraction("a");
				_visual.EndInteraction("b");
			}
		}

		[Test]
		public void CancelInteractionsEndingTogether()
		{
			var panel = new Fuse.Controls.Panel();
			var linked = new LinkedInteractions(panel);
			panel.CancelInteractions();
			Assert.AreEqual(1, linked.Cancelled);
			Assert.IsFalse(panel.IsInteracting);
		}

		[Test]
		public void CancelInteractionsChildren()
		{
			var grandchild = new Fuse.Controls.Panel();
			var child1 = new Fuse.Controls.Panel { Children = { grandchild } };
			var child2 = new Fuse.Controls.Panel();
			var parent = new Fuse.Controls.Panel { Children = { child1, child2 } };

			var onParent = new Interaction(parent);
			var onChild1 = new Interaction(child1);
			var onChild2 = new Interaction(child2);
			var onGrandchild = new Interaction(grandchild);

			parent.CancelInteractions(Visual.CancelInteractionsType.Local);
			Assert.AreEqual(1, onParent.Cancelled);
			Assert.AreEqual(0, onChild1.Cancelled);

			parent.EndInteraction(onParent);
			parent.CancelInteractions();
			Assert.AreEqual(1, onParent.Cancelled);
			Assert.AreEqual(1, onChild1.Cancelled);
			Assert.AreEqual(1, onChild2.Cancelled);
			Assert.AreEqual(1, onGrandchild.Cancelled);
		}

		[Test]
		//visuals next to it are left alone
		public void CancelInteractionsSibling()
		{
			var child = new Fuse.Controls.Panel();
			var visual = new Fuse.Controls.Panel { Children = { child } };
			var sibling = new Fuse.Controls.Panel();
			var parent = new Fuse.Controls.Panel { Children = { visual, sibling } };

			var onChild = new Interaction(child);
			var onSibling = new Interaction(sibling);

			visual.CancelInteractions();
			Assert.AreEqual(1, onChild.Cancelled);
			Assert.AreEqual(0, onSibling.Cancelled);
		}
	}
}
