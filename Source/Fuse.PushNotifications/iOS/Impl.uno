using Uno;
using Uno.Collections;
using Fuse;
using Fuse.Platform;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.PushNotifications
{
	[Require("entity", "Fuse.PushNotifications.iOSImpl.OnNotificationRegistrationSucceeded(string)")]
	[Require("entity", "Fuse.PushNotifications.iOSImpl.OnNotificationRegistrationFailed(string)")]
	[Require("entity", "Fuse.PushNotifications.iOSImpl.OnReceivedNotification(string,bool)")]
	[Require("uContext.sourceFile.didFinishLaunching", "[self application:[notification object] initializePushNotifications:[notification userInfo]];")]
	[Require("uContext.sourceFile.declaration", "#include <iOS/AppDelegatePushNotify.h>")]
	[Require("appDelegate.sourceFile.declaration", "#include <iOS/AppDelegatePushNotify.h>")]
	[Require("appDelegate.sourceFile.didFinishLaunchingWithOptions", "[uPushNotificationCenterDelegate install];")]
	[Require("xcode.framework", "UserNotifications.framework")]
	[Require("source.include", "UserNotifications/UserNotifications.h")]
	extern(iOS)
	internal class iOSImpl
	{
		public static event EventHandler<KeyValuePair<string,bool>> ReceivedNotification;
		public static event EventHandler<string> NotificationRegistrationFailed;
		public static event EventHandler<string> NotificationRegistrationSucceeded;

		static List<KeyValuePair<string,bool>> _delayedNotifications = new List<KeyValuePair<string,bool>>();
		static string _delayedToken;
		static string _delayedFailure;
		static bool _waitingForForeground;

		static bool IsActive
		{
			get
			{
				return Lifecycle.State == ApplicationState.Foreground ||
					Lifecycle.State == ApplicationState.Interactive;
			}
		}

		static void WaitForForeground()
		{
			if (_waitingForForeground)
				return;
			_waitingForForeground = true;
			Lifecycle.EnteringForeground += DispatchDelayed;
		}

		static void DispatchDelayed(ApplicationState state)
		{
			Lifecycle.EnteringForeground -= DispatchDelayed;
			_waitingForForeground = false;

			var token = _delayedToken;
			var failure = _delayedFailure;
			_delayedToken = null;
			_delayedFailure = null;
			if (token != null)
				RaiseRegistrationSucceeded(token);
			if (failure != null)
				RaiseRegistrationFailed(failure);

			if (_delayedNotifications.Count > 0)
			{
				var notifications = _delayedNotifications;
				_delayedNotifications = new List<KeyValuePair<string,bool>>();
				foreach (var n in notifications)
					RaiseReceived(n);
			}
		}

		internal static void OnReceivedNotification(string notification, bool fromNotificationBar)
		{
			var n = new KeyValuePair<string,bool>(notification, fromNotificationBar);
			if (IsActive)
			{
				RaiseReceived(n);
				return;
			}
			_delayedNotifications.Add(n);
			WaitForForeground();
		}

		internal static void OnNotificationRegistrationFailed(string reason)
		{
			if (IsActive)
			{
				RaiseRegistrationFailed(reason);
				return;
			}
			_delayedToken = null;
			_delayedFailure = reason;
			WaitForForeground();
		}

		internal static void OnNotificationRegistrationSucceeded(string token)
		{
			if (IsActive)
			{
				RaiseRegistrationSucceeded(token);
				return;
			}
			_delayedFailure = null;
			_delayedToken = token;
			WaitForForeground();
		}

		static void RaiseReceived(KeyValuePair<string,bool> n)
		{
			var handler = ReceivedNotification;
			if (handler != null)
				handler(null, n);
		}

		static void RaiseRegistrationFailed(string reason)
		{
			var handler = NotificationRegistrationFailed;
			if (handler != null)
				handler(null, reason);
		}

		static void RaiseRegistrationSucceeded(string token)
		{
			var handler = NotificationRegistrationSucceeded;
			if (handler != null)
				handler(null, token);
		}

		[Foreign(Language.ObjC)]
		internal static void RegisterForPushNotifications()
		@{
			UNAuthorizationOptions options = UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge;
			[[UNUserNotificationCenter currentNotificationCenter] requestAuthorizationWithOptions:options
				completionHandler:^(BOOL granted, NSError* _Nullable error) {
					dispatch_async(dispatch_get_main_queue(), ^{
						[[UIApplication sharedApplication] registerForRemoteNotifications];
					});
				}];
		@}

		[Foreign(Language.ObjC)]
		internal static bool IsRegisteredForRemoteNotifications()
		@{
			__block BOOL registered = NO;
			if ([NSThread isMainThread]) {
				registered = [[UIApplication sharedApplication] isRegisteredForRemoteNotifications];
			} else {
				dispatch_sync(dispatch_get_main_queue(), ^{
					registered = [[UIApplication sharedApplication] isRegisteredForRemoteNotifications];
				});
			}
			if (!registered)
				return false;

			__block BOOL authorized = NO;
			dispatch_semaphore_t done = dispatch_semaphore_create(0);
			[[UNUserNotificationCenter currentNotificationCenter] getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings* settings) {
				UNAuthorizationStatus status = settings.authorizationStatus;
				authorized = status == UNAuthorizationStatusAuthorized || status == UNAuthorizationStatusProvisional;
				dispatch_semaphore_signal(done);
			}];
			dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC));
			return authorized;
		@}

		[Foreign(Language.ObjC)]
		internal static void ClearBadgeNumber()
		@{
			if (@available(iOS 16.0, *)) {
				[[UNUserNotificationCenter currentNotificationCenter] setBadgeCount:0 withCompletionHandler:nil];
			} else {
				dispatch_async(dispatch_get_main_queue(), ^{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
					[UIApplication sharedApplication].applicationIconBadgeNumber = 0;
#pragma clang diagnostic pop
				});
			}
		@}

		[Foreign(Language.ObjC)]
		internal static void ClearAllNotifications()
		@{
			[[UNUserNotificationCenter currentNotificationCenter] removeAllDeliveredNotifications];
			@{ClearBadgeNumber():call()};
		@}
	}
}
