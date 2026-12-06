using Uno;
using Uno.Testing;

using Fuse;
using Fuse.Controls;
using Fuse.Effects;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class GlassTest : TestBase
	{
		[Test]
		public void RerootingDoesNotPileUp()
		{
			var parent = new Panel();
			var glass = new Glass();
			var background = new Rectangle();
			var outer = new Panel();
			outer.Children.Add(parent);
			outer.Children.Add(background);

			using (var root = TestRootPanel.CreateWithChild(outer, int2(100, 100)))
			{
				for (int i = 0; i < 5; i++)
				{
					parent.Children.Add(glass);
					root.IncrementFrame();
					Assert.AreEqual(2, CountChildren(parent));
					parent.Children.Remove(glass);
					root.IncrementFrame();
					Assert.AreEqual(0, CountChildren(parent));
				}
			}
		}

		[Test]
		public void KeepsExplicitBackground()
		{
			var parent = new Panel();
			var glass = new Glass();
			var near = new Rectangle();
			var chosen = new Rectangle();
			var outer = new Panel();
			outer.Children.Add(parent);
			outer.Children.Add(near);
			outer.Children.Add(chosen);
			glass.Background = chosen;

			using (var root = TestRootPanel.CreateWithChild(outer, int2(100, 100)))
			{
				for (int i = 0; i < 3; i++)
				{
					parent.Children.Add(glass);
					root.IncrementFrame();
					parent.Children.Remove(glass);
					root.IncrementFrame();
					Assert.AreEqual(chosen, glass.Background);
				}
			}
		}

		static int CountChildren(Visual v)
		{
			var n = 0;
			for (var c = v.FirstChild<Node>(); c != null; c = c.NextSibling<Node>())
				n++;
			return n;
		}
	}
}
