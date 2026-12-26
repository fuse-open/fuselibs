using Uno;
using Uno.Compiler;
using Uno.Testing;

using FuseTest;

namespace Fuse.Elements.Test
{
	public class LayoutAnimationTest : TestBase
	{
		[Test]
		public void TransitionLayout()
		{
			var p = new global::UX.LayoutAnimation.TransitionLayout();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				Assert.AreEqual(float2(0,0), p.m.LocalToParent(float2(0,0)));
				Assert.AreEqual(float2(100,100), p.m.ActualSize);

				p.s1.Pulse();
				root.StepFrame(); //TODO: in theory PumpDeferred should have been enough here...
				//note these values should be exact. Animation start is intentionally deferred to the next frame
				Assert.AreEqual(float2(800,950), p.m.LocalToParent(float2(0,0)));
				Assert.AreEqual(float2(200,50), p.m.ActualSize);

				root.StepFrame(2);

				p.s2.Pulse();
				root.StepFrame();
				Assert.AreEqual(float2(0,800), p.m.LocalToParent(float2(0,0)));
				Assert.AreEqual(float2(50,200), p.m.ActualSize);
			}
		}

		float PlacedAt(Element e) { return e.LocalToParent(float2(0)).X; }

		[Test]
		//While an element is resized by a LayoutAnimation, the ones in it that have a LayoutAnimation too
		//ignore the temporary sizes. Their own changes must not get lost with them.
		public void NestedAnimated()
		{
			var p = new global::UX.LayoutAnimation.Nested();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				CheckNestedAnimated(root, p.panel, p.animated);
				CheckNestedAnimated(root, p.grid, p.gridAnimated);
			}
		}

		void CheckNestedAnimated(TestRootPanel root, Element outer, Element inner)
		{
			Assert.AreEqual(10, PlacedAt(inner));

			//just moving, the size is the same all the time
			outer.X = 100;
			root.StepFrame();
			root.StepFrame(0.2f);
			inner.X = 30;
			root.StepFrame();
			root.StepFrame(0.2f);
			Assert.IsTrue(PlacedAt(outer) < 100);
			Assert.AreEqual(30, PlacedAt(inner));

			outer.Width = 200;
			root.StepFrame();
			root.StepFrame(0.2f);
			inner.X = 50;
			root.StepFrame();
			root.StepFrame(0.2f);
			Assert.IsTrue(outer.ActualSize.X < 200);
			Assert.AreEqual(50, PlacedAt(inner));

			root.StepFrame(2);
			Assert.AreEqual(200, outer.ActualSize.X);
			Assert.AreEqual(50, PlacedAt(inner));
			inner.X = 70;
			root.StepFrame();
			root.StepFrame(0.2f);
			Assert.AreEqual(70, PlacedAt(inner));
		}

		[Test]
		//The same with an element between them that has no LayoutAnimation
		public void NestedAnimatedBetween()
		{
			var p = new global::UX.LayoutAnimation.Nested();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				p.grid.Width = 200;
				root.StepFrame();
				root.StepFrame(0.2f);
				p.innermost.X = 50;
				root.StepFrame();
				root.StepFrame(0.2f);
				Assert.AreEqual(50, PlacedAt(p.innermost));
				p.innermost.X = 70;
				root.StepFrame();
				root.StepFrame(0.2f);
				Assert.AreEqual(70, PlacedAt(p.innermost));

				//added during the Resize
				var item = new global::UX.LayoutAnimation.NestedItem();
				p.between.Children.Add(item);
				root.StepFrame();
				p.sibling.X = 5;
				root.StepFrame();
				Assert.IsTrue(p.grid.ActualSize.X < 200);
				Assert.AreEqual(10, PlacedAt(item));

				root.StepFrame(2);
				Assert.AreEqual(200, p.grid.ActualSize.X);
				Assert.AreEqual(70, PlacedAt(p.innermost));
				Assert.AreEqual(10, PlacedAt(item));
				Assert.AreEqual(5, PlacedAt(p.sibling));
			}
		}

		[Test]
		//Aligned layouts move their items a second time after the arrange
		public void NestedAnimatedAligned()
		{
			var p = new global::UX.LayoutAnimation.Nested();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				CheckNestedAligned(root, p.stack, p.stackAnimated);
				CheckNestedAligned(root, p.scroll, p.scrollAnimated);
			}
		}

		void CheckNestedAligned(TestRootPanel root, Element outer, Element inner)
		{
			Assert.AreEqual(40, inner.LocalToParent(float2(0)).Y);
			outer.Height = 200;
			root.StepFrame();
			for (int i=0; i < 8; ++i)
			{
				root.StepFrame(0.1f);
				Assert.IsTrue(outer.ActualSize.Y < 200);
				var y = inner.ActualPosition.Y;
				Assert.IsTrue(y >= 39.9f && y <= 90.1f, "" + y);
			}
			root.StepFrame(2);
			Assert.AreEqual(90, inner.LocalToParent(float2(0)).Y);
		}

		[Test]
		public void NestedAnchor()
		{
			var p = new global::UX.LayoutAnimation.Nested();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				p.grid.Width = 200;
				root.StepFrame();
				root.StepFrame(0.2f);
				root.StepFrame(2);
				Assert.AreEqual(70, p.anchored.ActualSize.X);
				Assert.AreEqual(35, p.anchored.ActualAnchor.X);
			}
		}

		int _placed;
		float2 _placedSize, _placedPosition, _placedFrom;
		void OnPlaced(object s, PlacedArgs args)
		{
			_placed++;
			_placedSize = args.NewSize;
			_placedPosition = args.NewPosition;
			_placedFrom = args.PrevPosition;
		}

		[Test]
		//What changes in an element during and after its LayoutAnimation is still reported by Placed
		public void NestedPlaced()
		{
			var p = new global::UX.LayoutAnimation.Nested();
			using (var root = TestRootPanel.CreateWithChild(p,int2(1000)))
			{
				CheckNestedPlaced(root, p.panel, p.plain);
				CheckNestedPlaced(root, p.grid, p.gridPlain);
			}
		}

		void CheckPlaced(TestRootPanel root, Element inner, float width, float wait)
		{
			_placed = 0;
			inner.Width = width;
			root.StepFrame();
			if (wait > 0)
				root.StepFrame(wait);
			Assert.AreEqual(1, _placed);
			Assert.AreEqual(float2(width,20), _placedSize);
		}

		void CheckNestedPlaced(TestRootPanel root, Element outer, Element inner)
		{
			inner.Placed += OnPlaced;

			//just moving
			outer.X = 100;
			root.StepFrame();
			root.StepFrame(0.2f);
			CheckPlaced(root, inner, 30, 0);
			root.StepFrame(2);

			outer.Width = 200;
			root.StepFrame();
			root.StepFrame(0.2f);
			CheckPlaced(root, inner, 40, 2);
			Assert.AreEqual(200, outer.ActualSize.X);

			//only its position
			outer.Width = 300;
			root.StepFrame();
			root.StepFrame(0.2f);
			_placed = 0;
			inner.X = 25;
			root.StepFrame();
			root.StepFrame(2);
			Assert.AreEqual(1, _placed);
			Assert.AreEqual(25, _placedPosition.X);
			Assert.AreEqual(10, _placedFrom.X);

			CheckPlaced(root, inner, 50, 0);
			inner.Placed -= OnPlaced;
		}
	}
}
