using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.LocalNotifications
{
	public static class Notify
	{
		extern(Android)
		static Notify()
		{
			AndroidImpl.Init();
		}

		extern(iOS)
		static Notify()
		{
			iOSImpl.ReceivedLocalNotification += OnReceived;
		}

		public static void Now(string title, string body, string payload, bool sound=true, int badgeNumber=0)
		{
			Later(0, title, body, payload, sound, badgeNumber);
		}

		public static extern(Android) void Later(int secondsFromNow, string title, string body, string payload, bool sound=true,
												 int badgeNumber=0)
		{
			AndroidImpl.Later(title ?? "", body ?? "", sound, payload ?? "", Math.Max(0, secondsFromNow));
		}

		public static extern(iOS) void Later(int secondsFromNow, string title, string body, string payload, bool sound=true,
											 int badgeNumber=0)
		{
			iOSImpl.Later(title ?? "", body ?? "", sound, payload ?? "", Math.Max(0, secondsFromNow), badgeNumber);
		}

		public static extern(!MOBILE) void Later(int secondsFromNow, string title, string body, string payload, bool sound=true,
												 int badgeNumber=0)
		{
			debug_log "Sorry Fuse.LocalNotifications are not supported on this backend";
		}

		static List<KeyValuePair<string,bool>> _pendingNotifications = new List<KeyValuePair<string,bool>>();
		static event EventHandler<string> _receivedNotification;
		static event EventHandler<KeyValuePair<string,bool>> _receivedNotificationWithSource;

		public static event EventHandler<string> Received
		{
			add
			{
				_receivedNotification += value;
				FlushPending();
			}
			remove
			{
				_receivedNotification -= value;
			}
		}

		internal static event EventHandler<KeyValuePair<string,bool>> ReceivedWithSource
		{
			add
			{
				_receivedNotificationWithSource += value;
				FlushPending();
			}
			remove
			{
				_receivedNotificationWithSource -= value;
			}
		}

		static void FlushPending()
		{
			if (_pendingNotifications.Count == 0)
				return;
			var pending = _pendingNotifications;
			_pendingNotifications = new List<KeyValuePair<string,bool>>();
			foreach (var n in pending)
				Raise(n);
		}

		internal static void OnReceived(object sender, KeyValuePair<string,bool> message)
		{
			if (_receivedNotification == null && _receivedNotificationWithSource == null)
			{
				_pendingNotifications.Add(message);
				return;
			}
			Raise(message);
		}

		static void Raise(KeyValuePair<string,bool> message)
		{
			var received = _receivedNotification;
			if (received != null)
				received(null, message.Key);
			var withSource = _receivedNotificationWithSource;
			if (withSource != null)
				withSource(null, message);
		}

		public extern(iOS) static void ClearBadgeNumber()
		{
			iOSImpl.ClearBadgeNumber();
		}

		public extern(!iOS) static void ClearBadgeNumber() { }

		public extern(iOS) static void ClearAllNotifications()
		{
			iOSImpl.ClearAllNotifications();
		}

		public extern(Android) static void ClearAllNotifications()
		{
			AndroidImpl.ClearAllNotifications();
		}

		public extern(!iOS && !Android) static void ClearAllNotifications() { }

		public extern(iOS) static void CancelScheduled()
		{
			iOSImpl.CancelScheduled();
		}

		public extern(Android) static void CancelScheduled()
		{
			AndroidImpl.CancelScheduled();
		}

		public extern(!iOS && !Android) static void CancelScheduled() { }
	}
}
