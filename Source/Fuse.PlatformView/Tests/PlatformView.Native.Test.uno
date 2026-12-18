using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Uno.Testing;
using Uno.Threading;

using Fuse.Controls.Native;
using FuseTest;

namespace Fuse.Controls.PlatformViewTests
{
	delegate bool Condition();

	class NativeEvents
	{
		public List<string> Names = new List<string>();
		public List<string> Values = new List<string>();
		public string Log = "";

		public void OnEvent(object sender, PlatformViewArgs args)
		{
			Names.Add(args.EventName);
			Values.Add(args.EventValue);
		}

		public void OnLoaded(object sender, EventArgs args) { Log += "Loaded;"; }
		public void OnUnloaded(object sender, EventArgs args) { Log += "Unloaded;"; }

		public bool Has(string name)
		{
			return Names.Contains(name);
		}

		public string Last(string name)
		{
			for (int i = Values.Count - 1; i >= 0; i--)
				if (Names[i] == name)
					return Values[i];
			return null;
		}

		public PlatformView Host;

		public bool HasLoaded() { return Log.Contains("Loaded;"); }
		public bool HasTwoLoads() { return Log.Contains("Loaded;Unloaded;Loaded;"); }
		public bool HasEchoed() { return Has("echoed"); }
		public bool HasReported() { return Has("reported"); }
		public bool HasTwoEchoes() { return Values.Count >= 2; }

		public bool HasNativeValues()
		{
			return Host.DataString == "fromNative" && Host.DataBool && Host.DataInteger == 42;
		}
	}

	extern(iOS || Android) static class NativeSupport
	{
		extern(iOS) public static Fuse.Controls.Native.iOS.PlatformNativeView Create(PlatformView host)
		{
			return new Fuse.Controls.Native.iOS.PlatformNativeView(host);
		}

		extern(Android) public static Fuse.Controls.Native.Android.PlatformNativeView Create(PlatformView host)
		{
			return new Fuse.Controls.Native.Android.PlatformNativeView(host);
		}

		public static bool WaitFor(TestRootPanel root, Condition condition)
		{
			for (int i = 0; i < 500; i++)
			{
				root.IncrementFrame();
				if (condition())
					return true;
				Pump();
				Thread.Sleep(10);
			}
			return false;
		}

		public static void Pump()
		{
			if defined(iOS)
				PumpMainLoop();
			if defined(Android)
				CollectGarbage();
		}

		[Foreign(Language.ObjC)]
		extern(iOS) static void PumpMainLoop()
		@{
			[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
		@}

		[Foreign(Language.Java)]
		extern(Android) static void CollectGarbage()
		@{
			System.gc();
			System.runFinalization();
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) public static void Attach(ObjC.Object handle)
		@{
			UIView* view = (UIView*)handle;
			UIWindow* window = [UIApplication sharedApplication].windows.firstObject;
			view.frame = CGRectMake(0, 100, 200, 100);
			[window.rootViewController.view addSubview:view];
		@}

		[Foreign(Language.ObjC)]
		extern(iOS) public static void Detach(ObjC.Object handle)
		@{
			[(UIView*)handle removeFromSuperview];
		@}

		[Foreign(Language.Java)]
		extern(Android) public static void Attach(Java.Object handle)
		@{
			android.view.View view = (android.view.View)handle;
			com.fuse.Activity.getRootActivity().addContentView(view, new android.widget.FrameLayout.LayoutParams(400, 200));
		@}

		[Foreign(Language.Java)]
		extern(Android) public static void Detach(Java.Object handle)
		@{
			android.view.View view = (android.view.View)handle;
			android.view.ViewGroup parent = (android.view.ViewGroup)view.getParent();
			if (parent != null)
				parent.removeView(view);
		@}
	}

	public extern(iOS || Android) class PlatformViewNative : TestBase
	{
		[Test]
		public void LoadedIsRaisedAfterTheViewAppearsInTheTree()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.Loaded += events.OnLoaded;
				host.Unloaded += events.OnUnloaded;

				var native = NativeSupport.Create(host);
				host.Backend = native;

				Assert.AreEqual("", events.Log);
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasLoaded));

				native.Dispose();
				Assert.AreEqual("Loaded;Unloaded;", events.Log);
			}
		}

		[Test]
		public void ViewNameChangeRaisesUnloadedThenLoaded()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.Loaded += events.OnLoaded;
				host.Unloaded += events.OnUnloaded;

				var native = NativeSupport.Create(host);
				host.Backend = native;
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasLoaded));

				host.ViewName = "OtherView";
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasTwoLoads));
				Assert.AreEqual("Loaded;Unloaded;Loaded;", events.Log);

				native.Dispose();
			}
		}

		[Test]
		public void InlineViewWithExplicitNameIsRegistered()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new UX.InlineExplicit();
				host.Loaded += events.OnLoaded;
				root.Children.Add(host);

				Assert.AreEqual("SecondView", host.ViewName);

				var native = NativeSupport.Create(host);
				host.Backend = native;
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasLoaded));
				native.Dispose();
			}
		}

		[Test]
		public void InlineViewWithoutNameGetsGeneratedName()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new UX.InlineAuto();
				host.Loaded += events.OnLoaded;
				root.Children.Add(host);

				Assert.IsTrue(host.ViewName.StartsWith("fuse-inline-"));

				var native = NativeSupport.Create(host);
				host.Backend = native;
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasLoaded));
				native.Dispose();
			}
		}

		[Test]
		public void InlineViewFromReferencedLibraryIsRegistered()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new FusePlatformViewTestLibrary.LibraryView();
				host.Loaded += events.OnLoaded;
				root.Children.Add(host);

				Assert.IsTrue(host.ViewName.StartsWith("fuse-inline-"));

				var native = NativeSupport.Create(host);
				host.Backend = native;
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasLoaded));
				native.Dispose();
			}
		}

		[Test]
		public void UnknownViewNameIsReported()
		{
			using (var root = new TestRootPanel())
			{
				var host = new PlatformView();
				host.ViewName = "NoSuchView";

				using (var dg = new RecordDiagnosticGuard())
				{
					var native = NativeSupport.Create(host);
					host.Backend = native;

					var diagnostics = dg.DequeueAll();
					Assert.AreEqual(1, diagnostics.Count);
					Assert.Contains("NoSuchView", diagnostics[0].Message);

					native.Dispose();
				}
			}
		}

		[Test]
		public void CommandRoundTrip()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.EventHandler += events.OnEvent;

				var native = NativeSupport.Create(host);
				host.Backend = native;
				NativeSupport.Attach(native.Handle);

				host.Invoke("echo", "hello");

				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasEchoed));
				Assert.Contains("hello", events.Last("echoed"));

				NativeSupport.Detach(native.Handle);
				native.Dispose();
			}
		}

		[Test]
		public void NativeChangesReachFuse()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.EventHandler += events.OnEvent;
				events.Host = host;

				var native = NativeSupport.Create(host);
				host.Backend = native;
				NativeSupport.Attach(native.Handle);

				host.Invoke("setNative");

				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasNativeValues));
				Assert.AreEqual("fromNative", host.DataString);
				Assert.AreEqual(true, host.DataBool);
				Assert.AreEqual(42, host.DataInteger);

				NativeSupport.Detach(native.Handle);
				native.Dispose();
			}
		}

		[Test]
		public void FuseValuesReachNativeAfterNativeChangedThem()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.EventHandler += events.OnEvent;
				events.Host = host;

				var native = NativeSupport.Create(host);
				host.Backend = native;
				NativeSupport.Attach(native.Handle);

				host.DataString = "a";
				host.DataBool = false;
				host.DataInteger = 1;
				host.Invoke("setNative");
				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasNativeValues));

				host.DataString = "a";
				host.DataBool = false;
				host.DataInteger = 1;
				host.Invoke("report");

				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasReported));
				Assert.AreEqual("a|false|1", events.Last("reported"));

				NativeSupport.Detach(native.Handle);
				native.Dispose();
			}
		}

		[Test]
		public void ViewNameChangeKeepsData()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.EventHandler += events.OnEvent;
				host.DataString = "kept";
				host.DataInteger = 9;

				var native = NativeSupport.Create(host);
				host.Backend = native;
				NativeSupport.Attach(native.Handle);

				host.ViewName = "OtherView";
				host.ViewName = "EchoView";
				host.Invoke("report");

				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasReported));
				Assert.AreEqual("kept|false|9", events.Last("reported"));

				NativeSupport.Detach(native.Handle);
				native.Dispose();
			}
		}

		[Test]
		public void CommandsSentBeforeTheViewAppearsAreDelivered()
		{
			using (var root = new TestRootPanel())
			{
				var events = new NativeEvents();
				var host = new PlatformView();
				host.ViewName = "EchoView";
				host.EventHandler += events.OnEvent;

				var native = NativeSupport.Create(host);
				host.Backend = native;

				host.Invoke("echo", "first");
				host.Invoke("echo", "second");
				NativeSupport.Attach(native.Handle);

				Assert.IsTrue(NativeSupport.WaitFor(root, events.HasTwoEchoes));
				Assert.Contains("first", events.Values[0]);
				Assert.Contains("second", events.Values[1]);

				NativeSupport.Detach(native.Handle);
				native.Dispose();
			}
		}
	}
}
