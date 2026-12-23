using Uno;
using Uno.Testing;

using FuseTest;

namespace Polyfills.Window.Test
{
	public class FetchTest : ModelTestBase
	{
		[Test]
		//a string that is sent without a `Content-Type` is plain text
		public void ContentTypeOfString()
		{
			var p = new UX.Fetch.ContentTypeOfString();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.StepFrameJS();
				Assert.AreEqual("text/plain;charset=UTF-8", p.unspecified.StringValue);
				Assert.AreEqual("application/json", p.json.StringValue);
			}
		}
	}
}
