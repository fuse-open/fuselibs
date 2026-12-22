using Uno;
using Uno.Collections;
using Fuse;
using Fuse.Android.Permissions;
using Fuse.Platform;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.PushNotifications
{
	[ForeignInclude(Language.Java,
					"android.app.Activity",
					"android.content.Intent",
					"com.fuse.PushNotifications.PushNotificationHandler",
					"com.google.android.gms.common.ConnectionResult",
					"com.google.android.gms.common.GoogleApiAvailability",
					"com.google.firebase.messaging.FirebaseMessaging"
					)]
	extern(Android)
	internal class AndroidImpl
	{
		public static event EventHandler<string> RegistrationSucceeded;
		public static event EventHandler<string> RegistrationFailed;
		public static event EventHandler<KeyValuePair<string,bool>> ReceivedNotification;

		static bool _init = false;
		static List<KeyValuePair<string,bool>> _cachedMessages = new List<KeyValuePair<string,bool>>();
		const int PlayServicesResolutionRequest = 9000;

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
			PushNotificationHandler.setListener(new PushNotificationHandler.Listener() {
				public void onToken(String token) {
					@{OnRegistrationSucceeded(string):call(token)};
				}
				public void onTokenError(String message) {
					@{OnRegistrationFailed(string):call(message)};
				}
				public void onMessage(String json, boolean fromNotificationBar) {
					@{OnReceived(string,bool):call(json, fromNotificationBar)};
				}
			});

			com.fuse.Activity.IntentListener intentListener = new com.fuse.Activity.IntentListener() {
				public void onIntent(Intent intent) {
					PushNotificationHandler.handleIntent(intent);
				}
			};
			com.fuse.Activity.subscribeToIntents(intentListener, PushNotificationHandler.ACTION);
			com.fuse.Activity.subscribeToIntents(intentListener, Intent.ACTION_MAIN);

			if (@{CheckPlayServices():call()}) {
				FirebaseMessaging.getInstance().getToken().addOnCompleteListener(new com.google.android.gms.tasks.OnCompleteListener<String>() {
					public void onComplete(com.google.android.gms.tasks.Task<String> task) {
						if (task.isSuccessful() && task.getResult() != null) {
							PushNotificationHandler.onNewToken(task.getResult());
						} else {
							Exception e = task.getException();
							PushNotificationHandler.onTokenError(e != null ? e.toString() : "Could not get the Firebase registration token");
						}
					}
				});
			} else {
				@{OnRegistrationFailed(string):call("Google Play Services is not available or needs to be updated")};
			}

			#if (!@(project.android.pushNotifications.registerOnLaunch:isSet)) || @(project.android.pushNotifications.registerOnLaunch:or(0))
				@{RegisterForPushNotifications():call()};
			#endif
		@}

		[Foreign(Language.Java)]
		static bool CheckPlayServices()
		@{
			Activity activity = com.fuse.Activity.getRootActivity();
			GoogleApiAvailability availability = GoogleApiAvailability.getInstance();
			int result = availability.isGooglePlayServicesAvailable(activity);
			if (result == ConnectionResult.SUCCESS)
				return true;
			if (availability.isUserResolvableError(result)) {
				android.app.Dialog dialog = availability.getErrorDialog(activity, result, @{PlayServicesResolutionRequest});
				if (dialog != null)
					dialog.show();
			}
			return false;
		@}

		internal static void RegisterForPushNotifications()
		{
			if (NeedsPermissionRequest())
				Permissions.Request(new PlatformPermission[] { Permissions.Android.POST_NOTIFICATIONS }).Then(OnPermissions, OnRejected);
		}

		[Foreign(Language.Java)]
		static bool NeedsPermissionRequest()
		@{
			return android.os.Build.VERSION.SDK_INT >= 33;
		@}

		static void OnPermissions(PlatformPermission[] grantedPermissions)
		{
			if (grantedPermissions.Length != 1)
				OnRegistrationFailed("Push notification permission was not granted");
		}

		static void OnRejected(Exception e)
		{
			OnRegistrationFailed(e.Message);
		}

		static void OnRegistrationSucceeded(string token)
		{
			var handler = RegistrationSucceeded;
			if (handler != null)
				handler(null, token);
		}

		static void OnRegistrationFailed(string message)
		{
			var handler = RegistrationFailed;
			if (handler != null)
				handler(null, message);
		}

		static void OnReceived(string json, bool fromNotificationBar)
		{
			var message = new KeyValuePair<string,bool>(json, fromNotificationBar);
			if (Lifecycle.State != ApplicationState.Interactive)
			{
				_cachedMessages.Add(message);
				return;
			}
			var handler = ReceivedNotification;
			if (handler != null)
				handler(null, message);
		}

		static void OnEnteringInteractive(ApplicationState newState)
		{
			if (_cachedMessages.Count > 0)
			{
				var messages = _cachedMessages;
				_cachedMessages = new List<KeyValuePair<string,bool>>();
				var handler = ReceivedNotification;
				if (handler != null)
				{
					foreach (var message in messages)
						handler(null, message);
				}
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
			PushNotificationHandler.setInteractive(interactive);
		@}

		[Foreign(Language.Java)]
		internal static void ClearAllNotifications()
		@{
			PushNotificationHandler.clearAll(com.fuse.Activity.getRootActivity().getApplicationContext());
		@}

		[Foreign(Language.Java)]
		internal static bool AreNotificationsEnabled()
		@{
			return PushNotificationHandler.areNotificationsEnabled(com.fuse.Activity.getRootActivity().getApplicationContext());
		@}
	}
}
