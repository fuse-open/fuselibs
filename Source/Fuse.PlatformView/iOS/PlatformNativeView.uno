using Uno;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;

using Fuse;
using Fuse.Controls;
using Fuse.Controls.Native;
using Fuse.Controls.Native.iOS;

namespace Fuse.Controls.Native.iOS
{
	extern(!iOS) class PlatformNativeView
	{
		[UXConstructor]
		public PlatformNativeView([UXParameter("Host")]PlatformView host) { }
	}

	/**
		iOS-specific implementation that integrates SwiftUI views into Fuse applications.

		Acts as a bridge between Fuse's UI system and SwiftUI, handling view creation,
		data binding, and event communication. Uses SwiftUIHostingContainer to host
		SwiftUI views and SwiftUIViewFactory to manage view registration and data
		synchronization.
	*/
	[ForeignInclude(Language.ObjC, "@(Project.Name)-Swift.h")]
	[Require("source.include", "UIKit/UIKit.h")]
	[Require("source.include", "iOS/SwiftUIHostingContainer.h")]
	extern(iOS) class PlatformNativeView : LeafView, IPlatformView
	{

		static int _instanceIdCounter;

		static int NextInstanceId()
		{
			_instanceIdCounter++;
			return _instanceIdCounter;
		}

		PlatformView _host;
		int _instanceId;
		bool _loaded;
		bool _loadedPending;

		[UXConstructor]
		public PlatformNativeView([UXParameter("Host")]PlatformView host) : base(Create())
		{
			_host = host;
			_instanceId = NextInstanceId();
			Source = _host.ViewName;
		}

		public override void Dispose()
		{
			if (_loaded)
			{
				_host.OnUnloaded();
				_loaded = false;
			}

			_loadedPending = false;
			ClearSource(Handle, _instanceId);
			base.Dispose();
			_host = null;
		}

		void HandleLoaded()
		{
			_loadedPending = true;
		}

		void RaiseLoaded()
		{
			if (_host == null || !_loadedPending)
				return;

			_loadedPending = false;
			_loaded = true;
			_host.OnLoaded();
		}

		/**
			JSON object data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view through SwiftUIViewFactory.
		*/
		public string Data
		{
			set { SetData(Handle, _instanceId, value); }
		}

		/**
			JSON array data to pass to the SwiftUI view.
			Array changes are automatically synchronized with the SwiftUI view.
		*/
		public string DataArray
		{
			set { SetDataArray(Handle, _instanceId, value); }
		}

		/**
			Float data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view.
		*/
		public float DataFloat
		{
			set { SetDataFloat(Handle, _instanceId, value); }
		}

		/**
			Double data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view.
		*/
		public double DataDouble
		{
			set { SetDataDouble(Handle, _instanceId, value); }
		}

		/**
			Integer data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view.
		*/
		public int DataInteger
		{
			set { SetDataInteger(Handle, _instanceId, value); }
		}

		/**
			Boolean data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view.
		*/
		public bool DataBool
		{
			set { SetDataBool(Handle, _instanceId, value); }
		}

		/**
			String data to pass to the SwiftUI view.
			Changes are automatically synchronized with the SwiftUI view.
		*/
		public string DataString
		{
			set { SetDataString(Handle, _instanceId, value ?? ""); }
		}

		string _source;
		/**
			The name of the SwiftUI view to display.

			Should correspond to a view registered with SwiftUIViewFactory.
			Changing the source will replace the current SwiftUI view with the new one
			and re-synchronize the current data values.
		*/
		public string Source
		{
			get { return _source; }
			set
			{
				if (value == _source)
					return;

				_source = value;
				_loadedPending = false;

				if (_loaded)
				{
					_loaded = false;
					_host.OnUnloaded();
				}

				if (string.IsNullOrEmpty(value))
				{
					ClearSource(Handle, _instanceId);
					return;
				}

				SetSource(Handle, _instanceId, value,
					_host.OnDataIntegerChanged,
					_host.OnDataDoubleChanged,
					_host.OnDataFloatChanged,
					_host.OnDataBoolChanged,
					_host.OnDataStringChanged,
					_host.OnDataObjectChanged,
					_host.OnDataArrayChanged,
					_host.TriggerEvent,
					_host.OnViewNotFound,
					HandleLoaded,
					_host.OnAppeared,
					_host.OnDisappeared);
				_host.PublishState(this);

				if (_loadedPending)
					UpdateManager.PostAction(RaiseLoaded);
			}
		}

		/**
			Sends a command with optional JSON arguments to the SwiftUI view.
		*/
		public void Invoke(string command, string arguments)
		{
			InvokeCommand(Handle, _instanceId, command, arguments ?? "");
		}

		[Foreign(Language.ObjC)]
		static void InvokeCommand(ObjC.Object handle, int instanceId, string command, string arguments)
		@{
			[SwiftUIViewFactory invokeWithId:instanceId command:command arguments:arguments];
		@}

		/**
			JSON environment overrides (color scheme, layout direction) for the SwiftUI view.
		*/
		public string Environment
		{
			set { SetEnvironment(Handle, _instanceId, value ?? "{}"); }
		}

		[Foreign(Language.ObjC)]
		static void SetEnvironment(ObjC.Object handle, int instanceId, string json)
		@{
			[SwiftUIViewFactory setEnvironmentWithId:instanceId json:json];
		@}

		[Foreign(Language.ObjC)]
		void SetSource(ObjC.Object handle, int instanceId, string viewName,
			Action<int> intCallback,
			Action<double> doubleCallback,
			Action<float> floatCallback,
			Action<bool> boolCallback,
			Action<string> stringCallback,
			Action<string> objectCallback,
			Action<string> arrayCallback,
			Action<string, string> callback,
			Action<string> notFoundCallback,
			Action loadedCallback,
			Action appearedCallback,
			Action disappearedCallback)
		@{
			SwiftUIHostingContainer* swiftUIHostingContainer = (SwiftUIHostingContainer*)handle;
			UIViewController* hostingController = [SwiftUIViewFactory makeSwiftUIViewWithId:instanceId name:viewName dataIntegerCallback:intCallback dataDoubleCallback:doubleCallback dataFloatCallback:floatCallback dataBoolCallback:boolCallback dataStringCallback:stringCallback dataObjectCallback:objectCallback dataArrayCallback:arrayCallback eventCallback:callback notFoundCallback:notFoundCallback loadedCallback:loadedCallback appearedCallback:appearedCallback disappearedCallback:disappearedCallback];
			swiftUIHostingContainer.hostingController = hostingController;
			[swiftUIHostingContainer setNeedsLayout];
		@}

		[Foreign(Language.ObjC)]
		static void ClearSource(ObjC.Object handle, int instanceId)
		@{
			SwiftUIHostingContainer* swiftUIHostingContainer = (SwiftUIHostingContainer*)handle;
			swiftUIHostingContainer.hostingController = nil;
			[SwiftUIViewFactory disposeWithId:instanceId];
		@}

		[Foreign(Language.ObjC)]
		static void SetData(ObjC.Object handle, int instanceId, string data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId data:data isArray:NO];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataArray(ObjC.Object handle, int instanceId, string data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId data:data isArray:YES];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataFloat(ObjC.Object handle, int instanceId, float data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId dataFloat:data];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataDouble(ObjC.Object handle, int instanceId, double data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId dataDouble:data];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataInteger(ObjC.Object handle, int instanceId, int data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId dataInteger:data];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataBool(ObjC.Object handle, int instanceId, bool data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId dataBool:data];
		@}

		[Foreign(Language.ObjC)]
		static void SetDataString(ObjC.Object handle, int instanceId, string data)
		@{
			[SwiftUIViewFactory setDataWithId:instanceId dataString:data];
		@}

		/**
			Creates a SwiftUIHostingContainer configured for hosting SwiftUI views.
			The container is configured for proper touch handling, layout, and clipping behavior.
		*/
		[Foreign(Language.ObjC)]
		static ObjC.Object Create()
		@{
			SwiftUIHostingContainer* container  = [[SwiftUIHostingContainer alloc] init];
			[container setMultipleTouchEnabled:true];
			[container setAutoresizesSubviews:false];
			[container setTranslatesAutoresizingMaskIntoConstraints:false];
			[container setClipsToBounds:true];
			return container;
		@}
	}
}
