using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.ScrollViewTest
{
	public class PullToReloadTest : TestBase
	{
		int _reloads;
		void OnReload(object sender, VisualEventArgs args)
		{
			_reloads++;
		}

		[Test]
		public void ReloadsWhenPulledPastThreshold()
		{
			var sv = new UX.PullToReload.Basic();
			using (var root = TestRootPanel.CreateWithChild(sv, int2(500,1000)))
			{
				_reloads = 0;
				sv.P.ReloadHandler += OnReload;

				sv.ScrollPosition = float2(0,-30);
				root.StepFrame(1);
				sv.ScrollPosition = float2(0,0);
				root.StepFrame(1);
				Assert.AreEqual(0, _reloads);

				sv.ScrollPosition = float2(0,-120);
				root.StepFrame(1);
				Assert.AreEqual(0, _reloads);
				sv.ScrollPosition = float2(0,0);
				root.StepFrame(1);
				Assert.AreEqual(1, _reloads);
			}
		}
	}
}
