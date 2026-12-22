using Uno;
using Uno.Collections;
using Fuse;
using Fuse.Android.Permissions;
using Fuse.Platform;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.LocalNotifications
{
	[ForeignInclude(Language.Java,
					"android.content.Intent",
					"com.fuse.LocalNotifications.LocalNotificationHandler")]
	internal extern(Android) static class AndroidImpl
	{
		static bool _init = false;
		static bool _permissionRequested = false;
		static List<KeyValuePair<string,bool>> _cachedMessages = new List<KeyValuePair<string,bool>>();

		internal static void Init()
		{
			if (_init)
				return;
			_init = true;
			Lifecycle.EnteringInteractive += OnEnteringInteractive;
			Lifecycle.ExitedInteractive += OnExitedInteractive;
			JInit();
			if (Lifecycle.State == ApplicationState.Interactive)
				OnEnteringInteractive(ApplicationState.Interactive);
		}

		[Foreign(Language.Java)]
		static void JInit()
		@{
			LocalNotificationHandler.setListener(new LocalNotificationHandler.Listener() {
				public void onMessage(String json, boolean fromNotificationBar) {
					@{OnReceived(string,bool):call(json, fromNotificationBar)};
				}
			});
			com.fuse.Activity.subscribeToIntents(new com.fuse.Activity.IntentListener() {
				public void onIntent(Intent intent) {
					LocalNotificationHandler.handleIntent(intent);
				}
			}, LocalNotificationHandler.ACTION);
		@}

		internal static void Later(string title, string body, bool sound, string payload, int delaySeconds)
		{
			UpdateManager.PostAction(RequestPermission);
			JLater(title, body, sound, payload, delaySeconds);
		}

		[Foreign(Language.Java)]
		static void JLater(string title, string body, bool sound, string payload, int delaySeconds)
		@{
			LocalNotificationHandler.schedule(com.fuse.Activity.getRootActivity(), title, body, payload, sound, delaySeconds);
		@}

		static void RequestPermission()
		{
			if (_permissionRequested || !NeedsPermissionRequest())
				return;
			_permissionRequested = true;
			Permissions.Request(new PlatformPermission[] { Permissions.Android.POST_NOTIFICATIONS }).Then(OnPermissions, OnRejected);
		}

		[Foreign(Language.Java)]
		static bool NeedsPermissionRequest()
		@{
			return android.os.Build.VERSION.SDK_INT >= 33
				&& androidx.core.content.ContextCompat.checkSelfPermission(com.fuse.Activity.getRootActivity(), "android.permission.POST_NOTIFICATIONS")
					!= android.content.pm.PackageManager.PERMISSION_GRANTED;
		@}

		static void OnPermissions(PlatformPermission[] grantedPermissions)
		{
			if (grantedPermissions.Length != 1)
				debug_log "Fuse.LocalNotifications: notification permission was not granted";
		}

		static void OnRejected(Exception e)
		{
			debug_log "Fuse.LocalNotifications: notification permission was not granted: " + e.Message;
		}

		static void OnReceived(string json, bool fromNotificationBar)
		{
			var message = new KeyValuePair<string,bool>(json, fromNotificationBar);
			if (Lifecycle.State != ApplicationState.Interactive)
			{
				_cachedMessages.Add(message);
				return;
			}
			Notify.OnReceived(null, message);
		}

		static void OnEnteringInteractive(ApplicationState newState)
		{
			if (_cachedMessages.Count > 0)
			{
				var messages = _cachedMessages;
				_cachedMessages = new List<KeyValuePair<string,bool>>();
				foreach (var message in messages)
					Notify.OnReceived(null, message);
			}
			SetInteractive(true);
		}

		static void OnExitedInteractive(ApplicationState newState)
		{
			SetInteractive(false);
		}

		[Foreign(Language.Java)]
		static void SetInteractive(bool interactive)
		@{
			LocalNotificationHandler.setInteractive(interactive);
		@}

		[Foreign(Language.Java)]
		internal static void ClearAllNotifications()
		@{
			LocalNotificationHandler.clearAll(com.fuse.Activity.getRootActivity());
		@}

		[Foreign(Language.Java)]
		internal static void CancelScheduled()
		@{
			LocalNotificationHandler.cancelScheduled(com.fuse.Activity.getRootActivity());
		@}
	}
}
