using Uno;
using Uno.Collections;
using Uno.Testing;
using Uno.UX;

using Fuse;
using Fuse.Controls;
using Fuse.Triggers.Actions;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class WebViewTest : TestBase
	{
		static List<WeakReference<WebView>> _views = new List<WeakReference<WebView>>();

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void WebViewFreed()
		{
			_views.Clear();
			LeakCheck.CountKept(NewWebView);
			var count = new ImageSourceTest.CountAlive<WebView>(_views);
			LeakCheck.InPool(count.Run);
			Assert.IsTrue(count.Alive <= 1, "Kept " + count.Alive + " of " + _views.Count + " WebViews");
			_views.Clear();
		}

		static Node NewWebView()
		{
			var wv = new WebView { Height = 4 };
			wv.HTMLSource = new HTML();
			wv.HTMLSource.Source = "<h1>Hello</h1>";
			var load = new LoadHtml();
			load.HTMLSource = new HTML();
			load.HTMLSource.Source = "<p>more</p>";
			var loaded = new Fuse.Triggers.PageLoaded();
			loaded.Actions.Add(load);
			wv.Children.Add(loaded);
			_views.Add(new WeakReference<WebView>(wv));
			return wv;
		}

		[Test]
		public void StateReachesNativeClient()
		{
			var wv = new WebView();
			wv.Url = "https://example.com/";
			wv.BaseUrl = "https://example.com/base/";
			var first = new FakeClient();
			wv.WebViewClient = first;
			Assert.AreEqual("https://example.com/", first.Url);
			Assert.AreEqual("https://example.com/base/", first.BaseUrl);

			first.Url = "https://example.com/next";
			wv.WebViewClient = null;
			Assert.AreEqual("https://example.com/next", wv.Url);
			var second = new FakeClient();
			wv.WebViewClient = second;
			Assert.AreEqual("https://example.com/next", second.Url);

			var html = new WebView();
			html.HTMLSource = new HTML();
			html.HTMLSource.Source = "<h1>Hi</h1>";
			var third = new FakeClient();
			html.WebViewClient = third;
			Assert.AreEqual("<h1>Hi</h1>", third.Source);
		}

		class FakeClient : IWebView
		{
			public string Source { get; set; }
			public string BaseUrl { get; set; }
			public string Url { get; set; }
			public FileSource File { get; set; }
			public bool ZoomEnabled { get; set; }
			public bool ScrollEnabled { get; set; }
			public string DocumentTitle { get { return ""; } }
			public double Progress { get { return 0; } }
			public bool CanGoBack { get { return false; } }
			public bool CanGoForward { get { return false; } }
			public void GoBack() { }
			public void GoForward() { }
			public void Reload() { }
			public void Stop() { }
			public void Eval(string js) { }
			public void Eval(string js, Action<string> handler) { }
			public void LoadUrl(string url) { Url = url; }
			public void LoadHtml(string html) { Source = html; }
			public void LoadHtml(string html, string baseUrl) { Source = html; }
			public event ValueChangedHandler<double> ProgressChanged;
			public event Fuse.Navigation.HistoryChangedHandler HistoryChanged;
			public event EventHandler PageLoaded;
			public event EventHandler BeginLoading;
			public event EventHandler UrlChanged;
			public event EventHandler URISchemeHandler;
			public event EventHandler BeginDownload;
			public event EventHandler FileDownloaded;
		}

		[Test]
		public void HTMLSourceSetsSource()
		{
			var wv = new WebView();
			wv.HTMLSource = new HTML();
			wv.HTMLSource.Source = "<h1>Hi</h1>";
			Assert.AreEqual("<h1>Hi</h1>", wv.Source);
			Assert.AreEqual("<h1>Hi</h1>", wv.HTMLSource.Source);
		}
	}
}
