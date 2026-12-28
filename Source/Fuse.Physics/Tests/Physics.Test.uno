using Uno;
using Uno.Testing;
using Fuse.Elements;

using FuseTest;

namespace Fuse.Physics.Test
{
	public class PhysicsTest : TestBase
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
		public void AxisLimitsSignificance()
		{
			var p = new UX.Physics.AxisX();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				var gesture = (Fuse.Input.IGesture)p.drag;
				root.PointerPress(float2(50,50));
				root.PointerSlide(float2(50,50), float2(52,80), 300);
				Assert.AreEqual(2, gesture.Priority.Significance, 0.01f);
				root.PointerSlide(float2(52,80), float2(82,80), 300);
				Assert.IsTrue(gesture.Priority.Significance >= 10);
				root.PointerRelease(float2(82,80));
			}
		}

		[Test]
		public void UnrootWhileDragging()
		{
			var p = new UX.Physics.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				DragAndHold(root, float2(50,50), float2(150,50));
				p.Children.Remove(p.box);
				root.StepFrame();
				root.PointerRelease(float2(150,50));
				root.StepFrame();
			}
		}

		[Test]
		public void SleepsWhenIdle()
		{
			var p = new UX.Physics.Basic();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 5);
				var world = World.FindWorld(p.box);
				Assert.IsFalse(world.IsSimulating);

				root.PointerPress(float2(50,50));
				root.PointerSlide(float2(50,50), float2(150,50), 300);
				Assert.IsTrue(world.IsSimulating);
				root.PointerRelease();
				Settle(root, 240);
				Assert.IsFalse(world.IsSimulating);

				p.drag.Translation = float2(120,30);
				Settle(root, 5);
				Assert.AreEqual(120, p.box.WorldPosition.X, 0.01f);
				Assert.AreEqual(30, p.box.WorldPosition.Y, 0.01f);
				Assert.IsFalse(world.IsSimulating);
			}
		}

		[Test]
		public void AttractorSleepsAndWakes()
		{
			var p = new UX.Physics.Attractor();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 600);
				var world = World.FindWorld(p.box);
				Assert.AreEqual(175, p.box.WorldPosition.X, 1);
				Assert.AreEqual(175, p.box.WorldPosition.Y, 1);
				Assert.IsFalse(world.IsSimulating);

				p.well.X = 50;
				Settle(root, 600);
				Assert.AreEqual(75, p.box.WorldPosition.X, 1);
				Assert.AreEqual(175, p.box.WorldPosition.Y, 1);
				Assert.IsFalse(world.IsSimulating);
			}
		}

		[Test]
		public void SpringSleepsAndWakes()
		{
			var p = new UX.Physics.SpringPair();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400)))
			{
				Settle(root, 900);
				var world = World.FindWorld(p.a);
				Assert.AreEqual(100, Vector.Length(p.a.WorldPosition - p.b.WorldPosition), 1);
				Assert.IsFalse(world.IsSimulating);

				p.b.X = 350;
				Settle(root, 900);
				Assert.AreEqual(100, Vector.Length(p.a.WorldPosition - p.b.WorldPosition), 1);
				Assert.IsFalse(world.IsSimulating);
			}
		}

		int _fieldEntered;
		int _fieldExited;
		void OnFieldEntered(object s, ForceFieldEventArgs a) { _fieldEntered++; }
		void OnFieldExited(object s, ForceFieldEventArgs a) { _fieldExited++; }

		[Test]
		public void ForceFieldIgnoresBodiesBeforeLayout()
		{
			var p = new UX.Physics.FieldOnRoot();
			_fieldEntered = 0;
			_fieldExited = 0;
			p.entered.Handler += OnFieldEntered;
			p.exited.Handler += OnFieldExited;
			var holder = new Fuse.Controls.Panel();
			using (var root = TestRootPanel.CreateWithChild(holder, int2(400)))
			{
				Settle(root, 2);
				holder.Children.Add(p);
				Settle(root, 10);
				Assert.AreEqual(0, _fieldEntered);
				Assert.AreEqual(0, _fieldExited);
				Assert.AreEqual(float2(0), p.ball.ActualPosition - float2(20));

				DragAndHold(root, float2(40,40), float2(330,330));
				root.StepFrame();
				Assert.AreEqual(1, _fieldEntered);
				root.PointerRelease();
			}
		}
	}
}
