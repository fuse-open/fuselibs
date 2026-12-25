using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Animations.Test
{
	public class AttractTest: TestBase
	{
		[Test]
		public void Basic()
		{	
			var p =  new UX.Attract.Basic();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(50, p.T.X);
				
				p.slider.Value = 100;
				root.StepFrame(1f);
				Assert.AreEqual(75, p.T.X);
				
				root.StepFrame(1f);
				Assert.AreEqual(100,p.T.X);
			}
		}
		
		[Test]
		public void JavaScript()
		{	
			var p =  new UX.Attract.JavaScript();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.StepFrameJS();
				Assert.AreEqual(50, p.T.X);
				
				p.callUpdate.Perform();
				root.StepFrameJS(1f);
				Assert.AreEqual(75, p.T.X);
				
				root.StepFrameJS(1f);
				Assert.AreEqual(100,p.T.X);
			}
		}

		[Test]
		public void Degrees()
		{
			var p = new UX.Attract.Degrees();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(90, p.R.Degrees, 1e-2);
			}
		}

		[Test]
		public void AttractorEnabled()
		{
			var p = new UX.Attractor.Enabled();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.IsFalse(p.A.IsEnabled);
				p.A.Value = 10;
				Assert.AreEqual(10, p.T.X);

				p.A.IsEnabled = true;
				p.A.Value = 20;
				Assert.AreEqual(10, p.T.X);
				root.StepFrame(0.1f);
				Assert.IsTrue(p.T.X > 10 && p.T.X < 20);

				p.A.IsEnabled = false;
				var x = p.T.X;
				root.StepFrame(0.1f);
				Assert.AreEqual(x, p.T.X);
			}
		}
	}
}
