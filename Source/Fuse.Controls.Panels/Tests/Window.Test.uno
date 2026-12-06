using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.Panels.Test
{
	public class WindowTest : TestBase
	{
		[Test]
		public void DetachedCapsNotResized()
		{
			using (var root = TestRootPanel.CreateWithChild(new Panel(), int2(200, 100)))
			{
				var caps = Fuse.Reactive.WindowCaps.Attach(root.RootViewport);
				Assert.AreEqual(200f, (float)caps["width"]);
				caps.Detach();

				root.Layout(int2(300, 100));
				Assert.AreEqual(200f, (float)caps["width"]);

				var caps2 = Fuse.Reactive.WindowCaps.Attach(root.RootViewport);
				Assert.AreEqual(300f, (float)caps2["width"]);
				root.Layout(int2(400, 100));
				Assert.AreEqual(400f, (float)caps2["width"]);
				caps2.Detach();
			}
		}
	}
}
