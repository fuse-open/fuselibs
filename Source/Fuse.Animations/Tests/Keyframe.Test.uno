using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Animations.Test
{
	public class KeyframeTest : TestBase
	{
		[Test]
		public void Expression()
		{
			var p = new UX.Keyframe.Expression();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(300, p.p.Width.Value);
				
				p.t.Pulse();
				root.StepFrame(0.5f);
				Assert.AreEqual(350, p.p.Width.Value, 1e-4);
				root.StepFrame(1f);
				Assert.AreEqual(300, p.p.Width.Value, 1e-4);
			}
		}

		[Test]
		public void Delay()
		{
			var p = new UX.Keyframe.Delay();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				root.StepFrame(0.5f);
				Assert.AreEqual(0, p.T.X);
				Assert.AreEqual(0, p.T.Y);

				root.StepFrame(0.75f);
				Assert.AreEqual(50, p.T.X, 1e-3);
				Assert.AreEqual(12.5f, p.T.Y, 1e-3);

				root.StepFrame(0.25f);
				Assert.AreEqual(100, p.T.X, 1e-3);

				root.StepFrame(1f);
				Assert.AreEqual(50, p.T.X, 1e-3);
				Assert.AreEqual(20, p.T.Y, 1e-3);
				Assert.AreEqual(30, p.T.Z, 1e-3);

				p.W.Value = false;
				root.StepFrame(1.5f);
				Assert.AreEqual(0, p.T.X, 1e-3);
				Assert.AreEqual(0, p.T.Y, 1e-3);
				root.StepFrame(1f);
				Assert.AreEqual(0, p.T.X);
				Assert.AreEqual(0, p.T.Y);
				Assert.AreEqual(0, p.T.Z);
			}
		}

		[Test]
		public void Discrete()
		{
			var p = new UX.Keyframe.Discrete();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				p.WZero.Value = true;
				root.StepFrame(0.1f);
				Assert.AreEqual(Fuse.Elements.Visibility.Visible, p.One.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Visible, p.Two.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Hidden, p.Zero.Visibility);

				root.StepFrame(0.4f);
				Assert.AreEqual(Fuse.Elements.Visibility.Hidden, p.One.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Hidden, p.Two.Visibility);

				root.StepFrame(0.3f);
				root.StepFrame(0.1f);
				Assert.AreEqual(Fuse.Elements.Visibility.Hidden, p.One.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Collapsed, p.Two.Visibility);

				p.W.Value = false;
				p.WZero.Value = false;
				root.StepFrame(1f);
				root.StepFrame(0.1f);
				Assert.AreEqual(Fuse.Elements.Visibility.Visible, p.One.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Visible, p.Two.Visibility);
				Assert.AreEqual(Fuse.Elements.Visibility.Visible, p.Zero.Visibility);
			}
		}
	}
}
