using Uno;
using Uno.Collections;
using Uno.Testing;

using FuseTest;

namespace Fuse.Controls.PlatformViewTests
{
	public class PlatformViewHost : TestBase
	{
		class Recorder
		{
			public PlatformViewArgs Last;
			public int Count;

			public void OnEvent(object sender, PlatformViewArgs args)
			{
				Last = args;
				Count++;
			}
		}

		static PlatformView Create(FakeBackend backend)
		{
			var view = new PlatformView();
			view.Backend = backend;
			return view;
		}

		[Test]
		public void ChangedValueIsPushed()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.DataString = "a";
			view.DataBool = true;
			view.DataInteger = 3;
			view.DataFloat = 1.5f;
			view.DataDouble = 2.5;

			Assert.AreEqual(1, backend.Count("DataString=a"));
			Assert.AreEqual(1, backend.Count("DataBool=True"));
			Assert.AreEqual(1, backend.Count("DataInteger=3"));
			Assert.AreEqual(1, backend.Count("DataFloat=1.5"));
			Assert.AreEqual(1, backend.Count("DataDouble=2.5"));
		}

		[Test]
		public void UnchangedValueIsNotPushed()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.DataString = "a";
			view.DataString = "a";
			view.DataBool = false;
			view.DataInteger = 0;

			Assert.AreEqual(1, backend.Calls.Count);
		}

		[Test]
		public void NativeChangeIsNotEchoedBack()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.OnDataStringChanged("native");
			view.OnDataBoolChanged(true);
			view.OnDataIntegerChanged(7);
			view.OnDataFloatChanged(1.5f);
			view.OnDataDoubleChanged(2.5);

			Assert.AreEqual(0, backend.Calls.Count);
			Assert.AreEqual("native", view.DataString);
			Assert.AreEqual(true, view.DataBool);
			Assert.AreEqual(7, view.DataInteger);
			Assert.AreEqual(1.5f, view.DataFloat);
			Assert.AreEqual(2.5, view.DataDouble);
		}

		[Test]
		public void FuseValueIsPushedAfterNativeChangedIt()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.DataString = "a";
			view.OnDataStringChanged("b");
			view.DataString = "a";

			Assert.AreEqual(2, backend.Count("DataString=a"));

			view.DataBool = true;
			view.OnDataBoolChanged(false);
			view.DataBool = true;

			Assert.AreEqual(2, backend.Count("DataBool=True"));

			view.DataInteger = 1;
			view.OnDataIntegerChanged(2);
			view.DataInteger = 1;

			Assert.AreEqual(2, backend.Count("DataInteger=1"));
		}

		[Test]
		public void ObjectIsPushedAfterNativeChangedIt()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.SetArgument("k", "v");
			Assert.AreEqual(1, backend.Count("Data={\"k\":\"v\"}"));

			view.OnDataObjectChanged("{\"k\":\"native\"}");
			view.SetArgument("k", "v");

			Assert.AreEqual(2, backend.Count("Data={\"k\":\"v\"}"));
		}

		[Test]
		public void ObjectWithSameJsonIsPushedOnce()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.SetArgument("k", "v");
			view.SetArgument("k", "v");

			Assert.AreEqual(1, backend.Count("Data={\"k\":\"v\"}"));
		}

		[Test]
		public void NativeObjectChangeIsNotEchoedBack()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.OnDataObjectChanged("{\"k\":\"native\"}");
			view.OnDataArrayChanged("[1,2]");

			Assert.AreEqual(0, backend.Calls.Count);
			Assert.IsTrue(view.DataObject != null);
			Assert.IsTrue(view.DataArray != null);
		}

		[Test]
		public void InvalidNativeJsonIsReported()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			using (var dg = new RecordDiagnosticGuard())
			{
				view.OnDataObjectChanged("{not json");
				view.OnDataArrayChanged("[not json");

				Assert.AreEqual(2, dg.DequeueAll().Count);
			}

			Assert.IsTrue(view.DataObject == null);
			Assert.IsTrue(view.DataArray == null);
		}

		[Test]
		public void ArgumentsAreMergedIntoObject()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.SetArgument("a", 1);
			view.SetArgument("b", "two");
			Assert.AreEqual(1, backend.Count("Data={\"a\":1,\"b\":\"two\"}"));

			view.RemoveArgument("a");
			Assert.AreEqual(1, backend.Count("Data={\"b\":\"two\"}"));

			view.ClearArguments();
			Assert.AreEqual(1, backend.Count("Data={}"));
		}

		[Test]
		public void ArgumentWithoutKeyIsReported()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			using (var dg = new RecordDiagnosticGuard())
			{
				view.SetArgument("", 1);
				Assert.AreEqual(1, dg.DequeueAll().Count);
			}

			Assert.AreEqual(0, backend.Calls.Count);
		}

		[Test]
		public void BatchedUpdatesArePushedOnceOnNextFrame()
		{
			using (var root = new TestRootPanel())
			{
				var backend = new FakeBackend();
				var view = Create(backend);
				view.DataUpdateMode = PlatformViewDataUpdateMode.Batched;

				view.DataString = "a";
				view.DataString = "b";
				view.DataString = "c";
				view.DataInteger = 5;

				Assert.AreEqual(0, backend.Calls.Count);

				root.CompleteNextFrame();

				Assert.AreEqual(1, backend.Count("DataString=c"));
				Assert.AreEqual(1, backend.Count("DataInteger=5"));
				Assert.AreEqual(2, backend.Calls.Count);

				root.CompleteNextFrame();
				Assert.AreEqual(2, backend.Calls.Count);
			}
		}

		[Test]
		public void SwitchingToImmediateFlushesBatchedUpdates()
		{
			var backend = new FakeBackend();
			var view = Create(backend);
			view.DataUpdateMode = PlatformViewDataUpdateMode.Batched;

			view.DataString = "late";
			Assert.AreEqual(0, backend.Calls.Count);

			view.DataUpdateMode = PlatformViewDataUpdateMode.Immediate;
			Assert.AreEqual(1, backend.Count("DataString=late"));
		}

		[Test]
		public void PublishStateSendsEverythingToANewView()
		{
			var source = new FakeBackend();
			var view = Create(source);
			view.DataString = "s";
			view.DataBool = true;
			view.DataInteger = 4;
			view.DataFloat = 1.5f;
			view.DataDouble = 2.5;
			view.SetArgument("k", "v");
			view.ColorScheme = PlatformViewColorScheme.Dark;

			var created = new FakeBackend();
			view.PublishState(created);

			Assert.AreEqual(1, created.Count("DataString=s"));
			Assert.AreEqual(1, created.Count("DataBool=True"));
			Assert.AreEqual(1, created.Count("DataInteger=4"));
			Assert.AreEqual(1, created.Count("DataFloat=1.5"));
			Assert.AreEqual(1, created.Count("DataDouble=2.5"));
			Assert.AreEqual(1, created.Count("Data={\"k\":\"v\"}"));

			var environment = "";
			for (int i = 0; i < created.Calls.Count; i++)
				if (created.Calls[i].StartsWith("Environment="))
					environment = created.Calls[i];
			Assert.Contains("\"colorScheme\":\"dark\"", environment);
		}

		[Test]
		public void PublishStateDiscardsPendingBatchedUpdates()
		{
			using (var root = new TestRootPanel())
			{
				var backend = new FakeBackend();
				var view = Create(backend);
				view.DataUpdateMode = PlatformViewDataUpdateMode.Batched;
				view.DataString = "pending";

				view.PublishState(backend);
				var afterPublish = backend.Calls.Count;
				root.CompleteNextFrame();

				Assert.AreEqual(afterPublish, backend.Calls.Count);
			}
		}

		[Test]
		public void EnvironmentFollowsProperties()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.ColorScheme = PlatformViewColorScheme.Light;
			view.LayoutDirection = PlatformViewLayoutDirection.RightToLeft;
			view.AccessibilityLabel = "label";
			view.AccessibilityHint = "hint";

			var last = backend.Calls[backend.Calls.Count - 1];
			Assert.Contains("\"colorScheme\":\"light\"", last);
			Assert.Contains("\"layoutDirection\":\"rtl\"", last);
			Assert.Contains("\"accessibilityLabel\":\"label\"", last);
			Assert.Contains("\"accessibilityHint\":\"hint\"", last);
		}

		[Test]
		public void ViewNameChangeSwitchesSource()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.ViewName = "First";
			view.ViewName = "Second";

			Assert.AreEqual(1, backend.Count("Source=First"));
			Assert.AreEqual(1, backend.Count("Source=Second"));
		}

		[Test]
		public void InvokeSerializesArguments()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			view.Invoke("go");
			view.Invoke("select", 3);

			Assert.AreEqual(1, backend.Count("Invoke=go()"));
			Assert.AreEqual(1, backend.Count("Invoke=select(3)"));
		}

		[Test]
		public void InvokeWithoutCommandIsReported()
		{
			var backend = new FakeBackend();
			var view = Create(backend);

			using (var dg = new RecordDiagnosticGuard())
			{
				view.Invoke("");
				Assert.AreEqual(1, dg.DequeueAll().Count);
			}

			Assert.AreEqual(0, backend.Calls.Count);
		}

		[Test]
		public void NativeEventsParseJsonPayloads()
		{
			var view = Create(new FakeBackend());
			var recorder = new Recorder();
			view.EventHandler += recorder.OnEvent;

			view.TriggerEvent("plain", "text");
			Assert.AreEqual("plain", recorder.Last.EventName);
			Assert.AreEqual("text", recorder.Last.EventValue);
			Assert.IsTrue(recorder.Last.EventData == null);

			view.TriggerEvent("structured", "{\"index\":2}");
			Assert.AreEqual("{\"index\":2}", recorder.Last.EventValue);
			Assert.IsTrue(recorder.Last.EventData != null);
			Assert.AreEqual(2, recorder.Count);
		}

		[Test]
		public void LifecycleEventsAreRaised()
		{
			var view = Create(new FakeBackend());
			var recorder = new LifecycleRecorder();
			view.Loaded += recorder.OnLoaded;
			view.Appeared += recorder.OnAppeared;
			view.Disappeared += recorder.OnDisappeared;
			view.Unloaded += recorder.OnUnloaded;

			view.OnLoaded();
			view.OnAppeared();
			view.OnDisappeared();
			view.OnUnloaded();

			Assert.AreEqual("LoadedAppearedDisappearedUnloaded", recorder.Log);
		}

		class LifecycleRecorder
		{
			public string Log = "";
			public void OnLoaded(object sender, EventArgs args) { Log += "Loaded"; }
			public void OnAppeared(object sender, EventArgs args) { Log += "Appeared"; }
			public void OnDisappeared(object sender, EventArgs args) { Log += "Disappeared"; }
			public void OnUnloaded(object sender, EventArgs args) { Log += "Unloaded"; }
		}
	}
}
