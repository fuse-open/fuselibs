using Uno;
using Uno.Collections;
using Fuse;
using Fuse.Platform;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.LocalNotifications
{
	[Require("entity", "Fuse.LocalNotifications.iOSImpl.OnReceivedLocalNotification(string,bool)")]
	[Require("uContext.sourceFile.didFinishLaunching", "[self initializeLocalNotifications:[notification object]];")]
	[Require("uContext.sourceFile.declaration", "#include <iOS/AppDelegateLocalNotify.h>")]
	[Require("appDelegate.sourceFile.declaration", "#include <UserNotificationCenter.h>")]
	[Require("appDelegate.sourceFile.didFinishLaunchingWithOptions", "[uUserNotificationCenterDelegate install];")]
	[Require("xcode.framework", "UserNotifications.framework")]
	[Require("source.include", "UserNotifications/UserNotifications.h")]
	internal extern(iOS) static class iOSImpl
	{
		public static event EventHandler<KeyValuePair<string,bool>> ReceivedLocalNotification;

		static List<KeyValuePair<string,bool>> _delayed = new List<KeyValuePair<string,bool>>();
		static bool _waitingForForeground;

		internal static void OnReceivedLocalNotification(string notification, bool fromNotificationBar)
		{
			var n = new KeyValuePair<string,bool>(notification, fromNotificationBar);
			if (Lifecycle.State == ApplicationState.Foreground || Lifecycle.State == ApplicationState.Interactive)
			{
				Raise(n);
				return;
			}
			_delayed.Add(n);
			if (!_waitingForForeground)
			{
				_waitingForForeground = true;
				Lifecycle.EnteringForeground += DispatchDelayed;
			}
		}

		static void DispatchDelayed(ApplicationState state)
		{
			Lifecycle.EnteringForeground -= DispatchDelayed;
			_waitingForForeground = false;
			var delayed = _delayed;
			_delayed = new List<KeyValuePair<string,bool>>();
			foreach (var n in delayed)
				Raise(n);
		}

		static void Raise(KeyValuePair<string,bool> n)
		{
			var handler = ReceivedLocalNotification;
			if (handler != null)
				handler(null, n);
		}

		[Foreign(Language.ObjC)]
		internal static void Later(string title, string body, bool sound, string payload, int delaySeconds, int badgeNumber)
		@{
			UNMutableNotificationContent* content = [[UNMutableNotificationContent alloc] init];
			content.title = title ?: @"";
			content.body = body ?: @"";
			if (sound)
				content.sound = [UNNotificationSound defaultSound];
			if (badgeNumber > 0)
				content.badge = [NSNumber numberWithInt:badgeNumber];
			content.userInfo = [NSDictionary dictionaryWithObjectsAndKeys:content.title, @"title", content.body, @"body", (payload ?: @""), @"payload", nil];

			UNTimeIntervalNotificationTrigger* trigger = nil;
			if (delaySeconds > 0)
				trigger = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:delaySeconds repeats:NO];

			UNNotificationRequest* request = [UNNotificationRequest requestWithIdentifier:[[NSUUID UUID] UUIDString] content:content trigger:trigger];
			[[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:request withCompletionHandler:^(NSError* _Nullable error) {
				if (error != nil)
					NSLog(@"Fuse.LocalNotifications: could not schedule notification: %@", error.localizedDescription);
			}];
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
		@}

		[Foreign(Language.ObjC)]
		internal static void CancelScheduled()
		@{
			[[UNUserNotificationCenter currentNotificationCenter] removeAllPendingNotificationRequests];
		@}
	}
}
