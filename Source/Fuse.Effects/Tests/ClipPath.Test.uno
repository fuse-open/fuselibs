using Uno;
using Uno.Testing;

using Fuse.Controls;

using FuseTest;

namespace Fuse.Effects.Test
{
	public class ClipPathTest : TestBase
	{
		[Test]
		public void HitTestFollowsClip()
		{
			var p = new global::UX.ClipPathHitTest();
			using (var root = TestRootPanel.CreateWithChild(p, int2(300,100)))
			{
				Assert.AreEqual(p.tri, p.GetHitWindowPoint(float2(50,80)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(5,20)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(95,20)));
				Assert.AreEqual(p.plain, p.GetHitWindowPoint(float2(250,20)));
			}
		}
	}
}
