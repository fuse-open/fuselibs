using Uno;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;

using Fuse;
using Fuse.Controls;
using Fuse.Controls.Native;
using Fuse.Controls.Native.Android;

namespace Fuse.Controls.Native.Android
{
	extern(!Android) class PlatformNativeView
	{
		[UXConstructor]
		public PlatformNativeView([UXParameter("Host")]PlatformView host) { }
	}

	/**
		Android-specific implementation that integrates Jetpack Compose views into Fuse applications.

		Acts as a bridge between Fuse's UI system and Jetpack Compose, handling view creation,
		data binding, and event communication. Uses ComposeContainer to host Compose views
		and manages view registration through the viewRegistration system.
	*/
	extern(Android) class PlatformNativeView : LeafView, IPlatformView
	{

		PlatformView _host;
		bool _loaded;
		bool _loadedPending;

		[UXConstructor]
		public PlatformNativeView([UXParameter("Host")]PlatformView host) : base(Create())
		{
			_host = host;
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
			DisposeContainer(Handle);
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
			JSON object data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view through ComposeContainer.
		*/
		public string Data
		{
			set { SetDataObject(Handle, value); }
		}

		/**
			JSON array data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public string DataArray
		{
			set { SetDataArray(Handle, value); }
		}

		/**
			Float data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public float DataFloat
		{
			set { SetDataFloat(Handle, value); }
		}

		/**
			Double data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public double DataDouble
		{
			set { SetDataDouble(Handle, value); }
		}

		/**
			Integer data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public int DataInteger
		{
			set { SetDataInteger(Handle, value); }
		}

		/**
			Boolean data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public bool DataBool
		{
			set { SetDataBool(Handle, value); }
		}

		/**
			String data to pass to the Jetpack Compose view.
			Changes are automatically synchronized with the Compose view.
		*/
		public string DataString
		{
			set { SetDataString(Handle, value ?? ""); }
		}

		string _source;
		/**
			The name of the Jetpack Compose view to display.

			Should correspond to a view registered with the ComposeViewFactory.
			Changing the source will replace the current Compose view with the new one.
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
					ClearSource(Handle);
					return;
				}

				SetSource(Handle, value,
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
			Sends a command with optional JSON arguments to the Compose view.
		*/
		public void Invoke(string command, string arguments)
		{
			InvokeCommand(Handle, command, arguments ?? "");
		}

		[Foreign(Language.Java)]
		static void InvokeCommand(Java.Object handle, string command, string arguments)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.invoke(command, arguments);
		@}

		/**
			JSON environment overrides (color scheme, layout direction) for the Compose view.
		*/
		public string Environment
		{
			set { SetEnvironment(Handle, value ?? "{}"); }
		}

		[Foreign(Language.Java)]
		static void SetEnvironment(Java.Object handle, string json)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setEnvironment(json);
		@}

		[Foreign(Language.Java)]
		static void SetSource(Java.Object handle, string content,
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
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.showView(content,
				integer ->
				{
					intCallback.run(integer);
					return null;
				},
				aDouble ->
				{
					doubleCallback.run((aDouble));
					return null;
				},
				aFloat ->
				{
					floatCallback.run((aFloat));
					return null;
				},
				aBoolean ->
				{
					boolCallback.run(aBoolean);
					return null;
				},
				aString -> {
					stringCallback.run(aString);
					return null;
				},
				anObject -> {
					objectCallback.run(anObject);
					return null;
				},
				anArray -> {
					arrayCallback.run(anArray);
					return null;
				},
				(key, value) -> {
					callback.run(key, value);
					return null;
				},
				name -> {
					notFoundCallback.run(name);
					return null;
				},
				() -> {
					loadedCallback.run();
					return null;
				},
				() -> {
					appearedCallback.run();
					return null;
				},
				() -> {
					disappearedCallback.run();
					return null;
				}
			);
		@}

		[Foreign(Language.Java)]
		static void ClearSource(Java.Object handle)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.clearView();
		@}

		[Foreign(Language.Java)]
		static void DisposeContainer(Java.Object handle)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.dispose();
		@}

		/**
			Creates a ComposeContainer configured for hosting Jetpack Compose views.
			The container is configured for proper focus handling and layout behavior.
		*/
		[Foreign(Language.Java)]
		static Java.Object Create()
		@{
			com.fuse.android.kt.ComposeContainer composeContainer = new com.fuse.android.kt.ComposeContainer(com.fuse.Activity.getRootActivity());
			composeContainer.setFocusable(true);
			composeContainer.setFocusableInTouchMode(true);
			composeContainer.setLayoutParams(new android.widget.FrameLayout.LayoutParams(android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.MATCH_PARENT));

			return composeContainer;
		@}

		[Foreign(Language.Java)]
		static void SetDataObject(Java.Object handle, string data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataObject(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataArray(Java.Object handle, string data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataArray(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataInteger(Java.Object handle, int data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataInteger(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataFloat(Java.Object handle, float data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataFloat(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataDouble(Java.Object handle, double data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataDouble(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataBool(Java.Object handle, bool data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataBool(data);
		@}

		[Foreign(Language.Java)]
		static void SetDataString(Java.Object handle, string data)
		@{
			com.fuse.android.kt.ComposeContainer composeView = (com.fuse.android.kt.ComposeContainer)handle;
			composeView.setDataString(data);
		@}
	}
}
