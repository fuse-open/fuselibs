using Uno;
using Uno.Compiler.ExportTargetInterop;
using Uno.Testing;
using Uno.Threading;

using FuseTest;

namespace Fuse.Controls.PlatformViewTests
{
	public extern(iOS || Android) class PlatformViewLeaks : TestBase
	{
		delegate void Scenario(WeakReference<PlatformView> host, WeakReference<object> native);

		[Test]
		public void HostWithoutNativeView()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, HostOnly));
		}

		[Test]
		public void NativeViewWithoutSource()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, NoSource));
		}

		[Test]
		public void PlainViewDisposed()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Plain));
		}

		[Test]
		public void CreatedAndDisposed()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Created));
		}

		[Test]
		public void WithDataAndEventHandlers()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, WithData));
		}

		[Test]
		public void ViewNameChanged()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Renamed));
		}

		[Test]
		public void ViewNameCleared()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Cleared));
		}

		[Test]
		public void AttachedAndDisposed()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Attached));
		}

		[Test]
		public void CommandsNeverDelivered()
		{
			using (var root = new TestRootPanel())
				Assert.IsTrue(IsFreedAfter(root, Queued));
		}

		static void HostOnly(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			host.SetTarget(view);
		}

		static void NoSource(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			var created = NativeSupport.Create(view);
			view.Backend = created;
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Plain(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "OtherView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Created(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void WithData(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			view.EventHandler += Ignore;
			view.Loaded += IgnoreLifecycle;
			view.Unloaded += IgnoreLifecycle;
			view.DataString = "text";
			view.DataBool = true;
			view.DataInteger = 1;
			view.DataFloat = 1.5f;
			view.DataDouble = 2.5;
			view.SetArgument("key", "value");
			var created = NativeSupport.Create(view);
			view.Backend = created;
			view.DataString = "changed";
			view.SetArgument("key", "other");
			view.Invoke("echo", "x");
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Renamed(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			view.ViewName = "OtherView";
			view.ViewName = "EchoView";
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Cleared(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			view.ViewName = "";
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Attached(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			NativeSupport.Attach(created.Handle);
			for (int i = 0; i < 20; i++)
			{
				NativeSupport.Pump();
				Thread.Sleep(10);
			}
			NativeSupport.Detach(created.Handle);
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Queued(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			var view = new PlatformView();
			view.ViewName = "EchoView";
			var created = NativeSupport.Create(view);
			view.Backend = created;
			for (int i = 0; i < 10; i++)
				view.Invoke("echo", "unread");
			created.Dispose();
			host.SetTarget(view);
			native.SetTarget(created);
		}

		static void Ignore(object sender, PlatformViewArgs args) { }
		static void IgnoreLifecycle(object sender, EventArgs args) { }

		static bool IsFreedAfter(TestRootPanel root, Scenario scenario)
		{
			var host = new WeakReference<PlatformView>(null);
			var native = new WeakReference<object>(null);
			scenario(host, native);

			for (int i = 0; i < 300; i++)
			{
				if (!IsAlive(host, native))
					return true;
				Step(root);
				Thread.Sleep(10);
			}

			return false;
		}

		static void Step(TestRootPanel root)
		{
			extern "::uAutoReleasePool __pool";
			root.IncrementFrame();
			NativeSupport.Pump();
		}

		static bool IsAlive(WeakReference<PlatformView> host, WeakReference<object> native)
		{
			extern "::uAutoReleasePool __pool";
			PlatformView h;
			object n;
			return host.TryGetTarget(out h) || native.TryGetTarget(out n);
		}
	}
}
