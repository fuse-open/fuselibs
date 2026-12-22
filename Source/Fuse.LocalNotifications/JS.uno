using Uno;
using Uno.UX;
using Uno.Platform;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Fuse;
using Fuse.Scripting;
using Fuse.Reactive;

namespace Fuse.LocalNotifications
{
	/** Create, schedule and react to notifications created locally
		@scriptmodule FuseJS/LocalNotifications

		@include Docs/Guide.md

		## Remarks

		This module is an @EventEmitter, so the methods from @EventEmitter can be used to listen to events.

		You need to add a reference to `"Fuse.LocalNotifications"` in your project file to use this feature.
	*/
	[UXGlobalModule]
	public sealed class LocalNotify : NativeEventEmitterModule
	{
		static readonly LocalNotify _instance;

		public LocalNotify()
			: base(true,
				"receivedMessage")

		{
			if(_instance != null) return;
			Uno.UX.Resource.SetGlobalKey(_instance = this, "FuseJS/LocalNotifications");

			var onReceivedMessage = new NativeEvent("onReceivedMessage");

			On("receivedMessage", onReceivedMessage);

			AddMember(new NativeFunction("now", Now));
			AddMember(new NativeFunction("later", Later));
			AddMember(new NativeFunction("clearBadgeNumber", ClearBadgeNumber));
			AddMember(new NativeFunction("clearAllNotifications", ClearAllNotifications));
			AddMember(new NativeFunction("cancelScheduled", CancelScheduled));
			AddMember(onReceivedMessage);

			Fuse.LocalNotifications.Notify.ReceivedWithSource += OnReceived;
		}

		/**
			@scriptevent receivedMessage
			@param message A JSON string with the `title`, `body` and `payload` of the notification.
			@param fromNotificationBar `true` if the user tapped the notification, `false` if it fired while the app was in the foreground.
		*/
		void OnReceived(object sender, KeyValuePair<string,bool> message)
		{
			Emit("receivedMessage", message.Key, message.Value);
		}

		/** Displays a notification to the user after the time specified by `secondsFromNow` has passed.

			@scriptmethod later(secondsFromNow, title, body, payload, sound, badgeNumber)

			@param secondsFromNow (Number) How long in seconds until the notification fires.
			@param title (String) The title of the notification.
			@param body (String) The body text of the notification.
			@param payload (String) A string that is not shown in the notification itself, but will be present in the callback.
			@param sound (bool) A boolean specifying whether the device should make the default notification sound when it is shown in the notification bar.
			@param badgeNumber (Number) An optional parameter that is only used on iOS to put a badge number against the apps icon. This is often used for showing the quantity of 'things' that need the user's attention. For example an email app could show the number of unread emails.
		*/
		public object Later(Context context, object[] args)
		{
			if (args.Length > 0)
			{
				Fuse.LocalNotifications.Notify.Later(
					GetInt(args, 0, "secondsFromNow"),
					GetString(args, 1),
					GetString(args, 2),
					GetString(args, 3),
					GetBool(args, 4, true),
					GetInt(args, 5, "badgeNumber"));
			}
			return null;
		}

		/** Instantly displays a notification to the user.

			@scriptmethod now(title, body, payload, sound, badgeNumber)

			@param title (String) The title of the notification.
			@param body (String) The body text of the notification.
			@param payload (String) A string that is not shown in the notification itself, but will be present in the callback.
			@param sound (bool) A boolean specifying whether the device should make the default notification sound when it is shown in the notification bar.
			@param badgeNumber (Number) An optional parameter that is only used on iOS to put a badge number against the apps icon. This is often used for showing the quantity of 'things' that need the user's attention. For example an email app could show the number of unread emails.
		*/
		public object Now(Context context, object[] args)
		{
			if (args.Length > 0)
			{
				Fuse.LocalNotifications.Notify.Now(
					GetString(args, 0),
					GetString(args, 1),
					GetString(args, 2),
					GetBool(args, 3, true),
					GetInt(args, 4, "badgeNumber"));
			}
			return null;
		}

		static string GetString(object[] args, int index)
		{
			if (index >= args.Length || args[index] == null)
				return "";
			var s = args[index] as string;
			return s ?? args[index].ToString();
		}

		static bool GetBool(object[] args, int index, bool defaultValue)
		{
			if (index >= args.Length || args[index] == null)
				return defaultValue;
			if (args[index] is bool)
				return (bool)args[index];
			throw new Exception("Invalid value for argument " + index + " passed from JS to LocalNotifications");
		}

		static int GetInt(object[] args, int index, string argName)
		{
			if (index >= args.Length || args[index] == null)
				return 0;
			var arg = args[index];
			if (arg is int)
				return (int)arg;
			if (arg is double)
				return (int)((double)arg);
			throw new Exception("Invalid value for argument '" + argName + "' passed from JS to LocalNotifications");
		}

		/**
			@scriptmethod clearBadgeNumber

			Clears the badge number shown on the iOS home screen.
		*/
		public object ClearBadgeNumber(Context context, object[] args)
		{
			Fuse.LocalNotifications.Notify.ClearBadgeNumber();
			return null;
		}

		/**
			@scriptmethod clearAllNotifications

			Dismisses all currently active notifications created by our app.
			Scheduled notifications are not affected; use `cancelScheduled` for those.
		*/
		public object ClearAllNotifications(Context context, object[] args)
		{
			Fuse.LocalNotifications.Notify.ClearAllNotifications();
			return null;
		}

		/**
			@scriptmethod cancelScheduled

			Cancels all notifications scheduled with `later` that have not fired yet.
		*/
		public object CancelScheduled(Context context, object[] args)
		{
			Fuse.LocalNotifications.Notify.CancelScheduled();
			return null;
		}
	}
}
