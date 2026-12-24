using Uno;
using Uno.Testing;
using Fuse.Elements;

using FuseTest;

namespace Fuse.Physics.Test
{
	public class DraggableTest : TestBase
	{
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

		[Test]
		public void DragMovesElement()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(150,50));
				Assert.AreEqual(1.0, p.whileDragging.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0.0, p.whileDragging.Progress);
				Assert.AreEqual(1, p.ended.PerformedCount);
				Assert.AreEqual(100, p.box.WorldPosition.X, 3);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 3);
			}
		}

		[Test]
		public void FollowsPointerInScaledParent()
		{
			var p = new UX.Draggable.Scaled();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(150,50));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(100, p.box.WorldPosition.X, 3);
			}
		}

		[Test]
		public void UnrootWhilePressed()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerPress(float2(50,50));
				p.holder.Children.Remove(p.box);
				Settle(root, 5);
				root.PointerRelease();
			}
		}

		[Test]
		public void UnrootWhileDragging()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(150,50));
				p.holder.Children.Remove(p.box);
				Settle(root, 5);
				root.PointerRelease();
				Assert.AreEqual(0.0, p.whileDragging.Progress);
			}
		}

		[Test]
		public void DragAfterReroot()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.holder.Children.Remove(p.box);
				Settle(root, 2);
				p.holder.Children.Add(p.box);
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(150,50));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(100, p.box.WorldPosition.X, 3);
			}
		}

		[Test]
		public void ReturnOnMissAfterFling()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerSwipe(float2(25,25), float2(25,150), 1500);
				Settle(root, 120);
				Assert.AreEqual(0, p.box.WorldPosition.X, 1);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void SourceRemovedOverTarget()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(300,300));
				Assert.AreEqual(1.0, p.over.Progress);
				Assert.AreEqual(1.0, p.dropping.Progress);
				p.holder.Children.Remove(p.box);
				Settle(root, 5);
				root.PointerRelease();
				Assert.AreEqual(0.0, p.dropping.Progress);
			}
		}

		[Test]
		public void DraggingOverAfterReroot()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				Assert.AreEqual(1.0, p.over.Progress);
				root.PointerRelease();
				Settle(root, 10);
				p.holder.Children.Remove(p.box);
				Settle(root, 2);
				p.holder.Children.Add(p.box);
				Settle(root, 10);
				Assert.AreEqual(205, p.box.WorldPosition.X, 3);
				var at = float2(p.box.WorldPosition.X, p.box.WorldPosition.Y) + float2(15);
				DragAndHold(root, at, float2(25,25));
				Assert.AreEqual(0.0, p.over.Progress);
				Assert.AreEqual(10, p.box.WorldPosition.X, 3);
				root.PointerRelease();
				Settle(root, 10);
				DragAndHold(root, float2(25,25), float2(300,300));
				Assert.AreEqual(1.0, p.over.Progress);
				root.PointerRelease();
			}
		}

		[Test]
		public void ClassTargetAddedLater()
		{
			var p = new UX.Draggable.ClassTarget();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				var zone = new UX.DropZone();
				zone.Alignment = Fuse.Elements.Alignment.TopLeft;
				zone.X = 250;
				zone.Y = 250;
				p.zones.Children.Add(zone);
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(300,300));
				Assert.AreEqual(1.0, p.over.Progress);
				root.PointerRelease();
			}
		}

		[Test]
		public void ClassTargetFoundWhenMovedFromCode()
		{
			var p = new UX.Draggable.ClassTarget();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				var zone = new UX.DropZone();
				zone.Alignment = Fuse.Elements.Alignment.TopLeft;
				zone.X = 250;
				zone.Y = 250;
				p.zones.Children.Add(zone);
				Settle(root, 2);
				p.drag.Translation = float2(275, 275);
				Settle(root, 2);
				Assert.AreEqual(1.0, p.over.Progress);
				p.drag.Translation = float2(0, 0);
				Settle(root, 2);
				Assert.AreEqual(0.0, p.over.Progress);
			}
		}

		[Test]
		public void SettlesAfterFling()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerSwipe(float2(50,50), float2(150,50), 1500);
				Settle(root, 180);
				var t = p.drag.Translation;
				Settle(root, 60);
				Assert.AreEqual(t, p.drag.Translation);
			}
		}

		[Test]
		public void DeactivateOnDrop()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				Assert.AreEqual(1.0, p.over.Progress);
				Assert.AreEqual(1.0, p.overOff.Progress);
				Assert.AreEqual(1.0, p.dropping.Progress);
				Assert.AreEqual(1.0, p.droppingOff.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1.0, p.over.Progress);
				Assert.AreEqual(0.0, p.overOff.Progress);
				Assert.AreEqual(1.0, p.dropping.Progress);
				Assert.AreEqual(0.0, p.droppingOff.Progress);

				DragAndHold(root, float2(215,215), float2(240,240));
				Assert.AreEqual(1.0, p.overOff.Progress);
				Assert.AreEqual(1.0, p.droppingOff.Progress);
				root.PointerRelease();
				Settle(root);
			}
		}

		[Test]
		public void AreaThreshold()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				Assert.AreEqual(1.0, p.over.Progress);
				Assert.AreEqual(0.0, p.overHalf.Progress);
				root.PointerMove(float2(300,300));
				for (int i = 0; i < 20; ++i)
					root.PointerMove(float2(300,300));
				Assert.AreEqual(1.0, p.overHalf.Progress);
				root.PointerRelease();
				Settle(root);
			}
		}

		[Test]
		public void DropReachesTarget()
		{
			var p = new UX.Draggable.Drop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				object received = null;
				p.received.Handler += (object s, DroppableEventArgs a) => { received = a.Data; };
				p.dropped.Data = "payload";
				p.dropped.DataTranferMode = DataTransferMode.Move;
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(300,300));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.receivedCount.PerformedCount);
				Assert.AreEqual("payload", received);
				Assert.AreEqual(null, p.dropped.Data);
				Assert.AreEqual(275, p.box.WorldPosition.X, 3);
			}
		}

		[Test]
		public void ReturnOnMissWithClassTarget()
		{
			var p = new UX.Draggable.ClassTarget();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(200,100));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.box.WorldPosition.X, 1);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void StartedAndEndedPulse()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerPress(float2(50,50));
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(0, p.started.PerformedCount);
				Assert.AreEqual(0, p.ended.PerformedCount);
				DragAndHold(root, float2(50,50), float2(150,50));
				Assert.AreEqual(1, p.started.PerformedCount);
				Assert.AreEqual(0, p.ended.PerformedCount);
				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(1, p.ended.PerformedCount);
			}
		}

		[Test]
		public void AxisLock()
		{
			var p = new UX.Draggable.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				p.drag.Axis = Axis2D.X;
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(150,120));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(100, p.box.WorldPosition.X, 3);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 0.01f);
			}
		}

		[Test]
		public void FollowsPointerInRotatedParent()
		{
			var p = new UX.Draggable.Rotated();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				Assert.AreEqual(200, p.box.WorldPosition.X, 1);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 1);
				DragAndHold(root, float2(175,25), float2(275,25));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(300, p.box.WorldPosition.X, 3);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 3);
			}
		}

		[Test]
		public void BoundsFollowResize()
		{
			var p = new UX.Draggable.Bounds();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(50,50), float2(350,50));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(200, p.box.WorldPosition.X, 1);
				p.area.Width = 200;
				Settle(root);
				Assert.AreEqual(100, p.box.WorldPosition.X, 1);
			}
		}

		static void AssertRatio(float expected, float actual)
		{
			Assert.AreEqual(expected, actual, 0.001f);
		}

		[Test]
		public void OverlapRatio()
		{
			var p = new UX.Draggable.Overlap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				AssertRatio(0.25f, Overlap.Ratio(p.big, p.shifted));
				AssertRatio(1, Overlap.Ratio(p.inner, p.big));
				AssertRatio(1, Overlap.Ratio(p.big, p.inner));
				Assert.AreEqual(Float.MinValue, Overlap.Ratio(p.big, p.touching));
				Assert.AreEqual(Float.MinValue, Overlap.Ratio(p.corner, p.diamond));
				AssertRatio(1, Overlap.Ratio(p.inner, p.diamond));
				AssertRatio(0.25f, Overlap.Ratio(p.scaled, p.far));
				AssertRatio(0.25f, Overlap.Ratio(p.far, p.scaled));
				Assert.AreEqual(Float.MinValue, Overlap.Ratio(p.hiddenProbe, p.clipped));
				AssertRatio(1, Overlap.Ratio(p.visibleProbe, p.clipped));
				Assert.AreEqual(Float.MinValue, Overlap.Ratio(p.big, p.invisible));
			}
		}

		[Test]
		public void DropOntoListItem()
		{
			var p = new UX.Draggable.List();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(150,250));
				root.PointerRelease();
				Settle(root, 5);
				root.StepFrameJS();
				Assert.AreEqual("b:7:7", p.resultText.Value);
			}
		}

		[Test]
		public void DropOntoRecycledListItem()
		{
			var p = new UX.Draggable.RecycledList();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				root.StepFrameJS();
				Settle(root, 2);
				p.scroll.ScrollPosition = float2(0, 1000);
				Settle(root, 5);
				int rows = 0;
				for (var r = p.list.FirstChild<UX.RecycledRow>(); r != null; r = r.NextSibling<UX.RecycledRow>())
					rows++;
				Assert.IsTrue(rows > 0 && rows < 20);
				DragAndHold(root, float2(25,25), float2(225,75));
				root.PointerRelease();
				Settle(root, 5);
				root.StepFrameJS();
				Assert.AreEqual("r21", p.resultText.Value);
			}
		}

		[Test]
		public void DragOnlyFromHandle()
		{
			var p = new UX.Draggable.Handle();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(80,80), float2(180,80));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.01f);

				DragAndHold(root, float2(10,10), float2(110,10));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(100, p.box.WorldPosition.X, 3);
			}
		}

		[Test]
		public void SnapToTarget()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				root.PointerRelease();
				root.StepFrame();
				root.StepFrame();
				Assert.AreEqual(0, p.received.PerformedCount);
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.AreEqual(275, p.box.WorldPosition.X, 1);
				Assert.AreEqual(275, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void SnapToVisiblePartOfTarget()
		{
			var p = new UX.Draggable.SnapClipped();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(240,215));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(225, p.box.WorldPosition.X, 1);
				Assert.AreEqual(200, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void ReturnOnHit()
		{
			var p = new UX.Draggable.ReturnOnHit();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.IsTrue(p.box.WorldPosition.X > 50);
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void MissOnOneDroppedDoesNotReturnHit()
		{
			var p = new UX.Draggable.TwoTargets();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(250,275));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.AreEqual(0, p.binned.PerformedCount);
				Assert.AreEqual(275, p.box.WorldPosition.X, 1);
				Assert.AreEqual(275, p.box.WorldPosition.Y, 1);

				DragAndHold(root, float2(300,300), float2(150,150));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void DropsOnlyOnBestOverlap()
		{
			var p = new UX.Draggable.TwoTargets();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(250,240));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.binned.PerformedCount);
				Assert.AreEqual(0, p.received.PerformedCount);
				Assert.AreEqual(275, p.box.WorldPosition.X, 1);
				Assert.AreEqual(165, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void GrabDuringSnapDrops()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				root.PointerRelease();
				root.StepFrame();
				root.StepFrame();
				Assert.AreEqual(0, p.received.PerformedCount);
				var at = p.box.WorldPosition.XY + float2(25);
				DragAndHold(root, at, at - float2(100));
				root.StepFrame();
				Assert.AreEqual(1, p.received.PerformedCount);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
			}
		}

		[Test]
		public void RemovedDuringSnapDoesNotDrop()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(230,230));
				root.PointerRelease();
				root.StepFrame();
				p.Children.Remove(p.box);
				Settle(root);
				Assert.AreEqual(0, p.received.PerformedCount);
			}
		}

		[Test]
		public void ReturnIsAnimated()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(125,25));
				root.PointerRelease();
				root.StepFrame();
				root.StepFrame();
				Assert.IsTrue(p.box.WorldPosition.X > 5);
				Settle(root);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.01f);
				Assert.AreEqual(0, p.received.PerformedCount);
			}
		}

		[Test]
		public void DropAction()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.go.Value = true;
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
				Assert.AreEqual(275, p.box.WorldPosition.X, 1);
				Assert.AreEqual(275, p.box.WorldPosition.Y, 1);
			}
		}

		[Test]
		public void DropActionIgnoresHiddenTarget()
		{
			var p = new UX.Draggable.Snap();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.target.Visibility = Visibility.Hidden;
				p.go.Value = true;
				Settle(root);
				Assert.AreEqual(0, p.received.PerformedCount);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.01f);
			}
		}

		[Test]
		public void TransformedElementFollowsPointer()
		{
			var p = new UX.Draggable.Transformed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(75,75), float2(175,95));
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(float2(175,95), Vector.TransformCoordinate(float2(25), p.rotated.WorldTransform), 1);

				DragAndHold(root, float2(75,275), float2(175,295));
				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(float2(175,295), Vector.TransformCoordinate(float2(25), p.scaled.WorldTransform), 1);
			}
		}

		[Test]
		public void RotatedElementGrabbedOffCenterStaysUnderPointer()
		{
			var p = new UX.Draggable.RotatedGrab();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400,500)))
			{
				Settle(root, 2);
				var center = float2(245,365);
				var press = float2(255,360);
				var to = float2(155,200);
				var grab = p.diamond.WindowToLocal(press);
				Assert.AreEqual(center, Vector.TransformCoordinate(float2(30), p.diamond.WorldTransform), 0.5f);

				DragAndHold(root, press, to);
				root.StepFrame();
				Assert.AreEqual(to, Vector.TransformCoordinate(grab, p.diamond.WorldTransform), 0.5f);

				root.PointerRelease();
				Settle(root, 5);
				Assert.AreEqual(to + (center - press) * 1.1f, Vector.TransformCoordinate(float2(30), p.diamond.WorldTransform), 0.5f);

				p.diamondDrag.Translation = float2(0);
				Settle(root, 2);
				Assert.AreEqual(center, Vector.TransformCoordinate(float2(30), p.diamond.WorldTransform), 0.5f);
			}
		}

		[Test]
		public void QuickSwipeScrollsWithHold()
		{
			var p = new UX.Draggable.Hold();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerSwipe(float2(50,90), float2(50,10), 300);
				Settle(root);
				Assert.IsTrue(p.scroll.ScrollPosition.Y > 10);
				Assert.AreEqual(0, p.started.PerformedCount);
				Assert.AreEqual(float2(0), p.drag.Translation);
			}
		}

		[Test]
		public void HoldStartsDrag()
		{
			var p = new UX.Draggable.Hold();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				root.PointerPress(float2(50,50));
				Settle(root, 10);
				Assert.AreEqual(0, p.started.PerformedCount);
				Settle(root, 20);
				Assert.AreEqual(1, p.started.PerformedCount);
				Assert.AreEqual(1.0, p.whileDragging.Progress);

				root.PointerSlide(float2(50,50), float2(50,150), 300);
				for (int i = 0; i < 20; ++i)
					root.PointerMove(float2(50,150));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.scroll.ScrollPosition.Y, 0.01f);
				Assert.AreEqual(100, p.box.WorldPosition.Y, 3);
			}
		}

		static readonly float4 Red = float4(1,0,0,1);
		static readonly float4 Blue = float4(0,0,1,1);

		[Test]
		public void ClippedWithoutDrawOnTop()
		{
			var p = new UX.Draggable.OnTop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(225,225));
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(Blue, int2(225,225), 0.01f);
				root.PointerRelease();
			}
		}

		[Test]
		public void DrawOnTopWhileDropActionSnaps()
		{
			var p = new UX.Draggable.OnTopDrop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.go.Value = true;
				for (int i = 0; i < 4; ++i)
					root.StepFrame();
				var center = (int2)(p.box.WorldPosition.XY + float2(25));
				Assert.IsTrue(center.X > 110);
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(Red, center, 0.01f);
				Settle(root, 240);
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(Blue, int2(250,250), 0.01f);
			}
		}

		[Test]
		public void DrawOnTopWhileDragging()
		{
			var p = new UX.Draggable.OnTop();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				p.drag.DrawOnTop = true;
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(225,225));
				using (var fb = root.CaptureDraw())
				{
					fb.AssertPixel(Red, int2(225,225), 0.01f);
					fb.AssertPixel(Blue, int2(290,290), 0.01f);
				}
				root.PointerRelease();
				Settle(root, 240);
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(Blue, int2(225,225), 0.01f);
			}
		}

		[Test]
		public void OverlapModePicksLargestOverlap()
		{
			var p = new UX.Draggable.PointerTarget();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(190,10), float2(340,220));
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.gotBig.PerformedCount);
				Assert.AreEqual(0, p.gotSmall.PerformedCount);
			}
		}

		[Test]
		public void PointerModePicksTargetUnderPointer()
		{
			var p = new UX.Draggable.PointerTarget();
			p.drag.TargetMode = DragTargetMode.Pointer;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(190,10), float2(340,220));
				Assert.AreEqual(1.0, p.overSmall.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.gotBig.PerformedCount);
				Assert.AreEqual(1, p.gotSmall.PerformedCount);
				Assert.AreEqual(0.0, p.overSmall.Progress);

				p.drag.Translation = float2(0);
				Settle(root, 2);
				DragAndHold(root, float2(190,10), float2(395,395));
				Assert.AreEqual(0.0, p.overSmall.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.gotBig.PerformedCount);
				Assert.AreEqual(1, p.gotSmall.PerformedCount);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.5f);
			}
		}

		[Test]
		public void RefusedDropReturnsAndShowsRefusal()
		{
			var p = new UX.Draggable.Refuse();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(280,280));
				Assert.AreEqual(0.0, p.overOk.Progress);
				Assert.AreEqual(1.0, p.overRefused.Progress);
				Assert.AreEqual(0.0, p.byOk.Progress);
				Assert.AreEqual(1.0, p.byRefused.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.received.PerformedCount);
				Assert.AreEqual(0, p.box.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, p.box.WorldPosition.Y, 0.5f);

				p.targetDropped.Accept = true;
				DragAndHold(root, float2(25,25), float2(280,280));
				Assert.AreEqual(1.0, p.overOk.Progress);
				Assert.AreEqual(0.0, p.overRefused.Progress);
				Assert.AreEqual(1.0, p.byOk.Progress);
				Assert.AreEqual(0.0, p.byRefused.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(1, p.received.PerformedCount);
			}
		}

		int _groupIndexA = -1;
		int _groupSizeA = -1;
		int _groupIndexB = -1;
		int _groupSizeB = -1;
		void OnGroupA(object s, DroppableEventArgs a) { _groupIndexA = a.GroupIndex; _groupSizeA = a.GroupSize; }
		void OnGroupB(object s, DroppableEventArgs a) { _groupIndexB = a.GroupIndex; _groupSizeB = a.GroupSize; }

		[Test]
		public void SelectedGroupMovesAndDropsTogether()
		{
			var p = new UX.Draggable.Group();
			p.gotA.Handler += OnGroupA;
			p.gotB.Handler += OnGroupB;
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(225,225));
				root.StepFrame();
				Assert.AreEqual(200, p.a.WorldPosition.X, 3);
				Assert.AreEqual(200, p.a.WorldPosition.Y, 3);
				Assert.AreEqual(260, p.b.WorldPosition.X, 3);
				Assert.AreEqual(200, p.b.WorldPosition.Y, 3);
				Assert.AreEqual(120, p.c.WorldPosition.X, 0.01f);
				Assert.AreEqual(0, p.c.WorldPosition.Y, 0.01f);
				Assert.AreEqual(1.0, p.aDragging.Progress);
				Assert.AreEqual(1.0, p.bDragging.Progress);

				root.PointerRelease();
				root.StepFrame();
				Assert.AreEqual(0, _groupIndexA);
				Assert.AreEqual(2, _groupSizeA);
				Assert.AreEqual(1, _groupIndexB);
				Assert.AreEqual(2, _groupSizeB);
				Assert.AreEqual(0.0, p.bDragging.Progress);
				Settle(root);
				Assert.AreEqual(0, p.a.WorldPosition.X, 0.5f);
				Assert.AreEqual(60, p.b.WorldPosition.X, 0.5f);
				Assert.AreEqual(0, p.b.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void UnselectedElementDragsAlone()
		{
			var p = new UX.Draggable.Group();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(145,25), float2(145,125));
				root.StepFrame();
				Assert.AreEqual(100, p.c.WorldPosition.Y, 3);
				Assert.AreEqual(0, p.a.WorldPosition.Y, 0.01f);
				Assert.AreEqual(0, p.b.WorldPosition.Y, 0.01f);
				Assert.AreEqual(0.0, p.aDragging.Progress);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.c.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void GroupChangedAfterRooting()
		{
			var p = new UX.Draggable.Group();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				p.cDrag.Selected = true;
				p.cDrag.Group = null;
				DragAndHold(root, float2(25,25), float2(25,125));
				root.StepFrame();
				Assert.AreEqual(100, p.b.WorldPosition.Y, 3);
				Assert.AreEqual(0, p.c.WorldPosition.Y, 0.01f);
				root.PointerRelease();
				Settle(root);

				p.cDrag.Group = "g";
				DragAndHold(root, float2(25,25), float2(25,125));
				root.StepFrame();
				Assert.AreEqual(100, p.c.WorldPosition.Y, 3);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.c.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void GroupMissReturnsAll()
		{
			var p = new UX.Draggable.Group();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(85,25), float2(85,125));
				root.StepFrame();
				Assert.AreEqual(100, p.a.WorldPosition.Y, 3);
				Assert.AreEqual(100, p.b.WorldPosition.Y, 3);
				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0, p.a.WorldPosition.Y, 0.5f);
				Assert.AreEqual(0, p.b.WorldPosition.Y, 0.5f);
			}
		}

		[Test]
		public void GroupScalesAroundSamePoint()
		{
			var p = new UX.Draggable.GroupScale();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(10,25), float2(10,225));
				root.StepFrame();
				var aLeft = Vector.TransformCoordinate(float2(0), p.a.WorldTransform);
				var bLeft = Vector.TransformCoordinate(float2(0), p.b.WorldTransform);
				Assert.AreEqual(5, aLeft.X, 0.5f);
				Assert.AreEqual(aLeft.X, bLeft.X, 0.5f);
				Assert.AreEqual(1.0, p.bFollowing.Progress);

				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(0.0, p.bFollowing.Progress);
				var aEnd = Vector.TransformCoordinate(float2(0), p.a.WorldTransform);
				var bEnd = Vector.TransformCoordinate(float2(0), p.b.WorldTransform);
				Assert.AreEqual(aEnd.X, bEnd.X, 0.5f);
				Assert.AreEqual(aEnd.Y + 60, bEnd.Y, 0.5f);
			}
		}

		[Test]
		public void StackLayoutGathersUnderDragged()
		{
			var p = new UX.Draggable.GroupStack();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 2);
				DragAndHold(root, float2(25,25), float2(225,125));
				Settle(root, 30);
				Assert.AreEqual(float2(200,100), p.a.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(200,106), p.b.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(200,112), p.c.WorldPosition.XY, 0.5f);
				Assert.AreEqual(0.0, p.aFollowing.Progress);
				Assert.AreEqual(1.0, p.bFollowing.Progress);

				root.PointerRelease();
				Settle(root);
				Assert.AreEqual(float2(0,0), p.a.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(0,60), p.b.WorldPosition.XY, 0.5f);
				Assert.AreEqual(float2(0,120), p.c.WorldPosition.XY, 0.5f);
			}
		}
	}
}
