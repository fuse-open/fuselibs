package com.fuse.LocalNotifications;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.media.RingtoneManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import java.util.ArrayList;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import org.json.JSONException;
import org.json.JSONObject;

public final class LocalNotificationHandler
{
	public interface Listener
	{
		void onMessage(String json, boolean fromNotificationBar);
	}

	public static final String ACTION = "com.fuse.LocalNotifications.strPayload";
	public static final String ACTION_ALARM = "com.fuse.LocalNotifications.ALARM";
	public static final String EXTRA_PAYLOAD = "fuse.local.payload";
	static final String EXTRA_ID = "fuse.local.id";
	static final String EXTRA_SOUND = "fuse.local.sound";

	static final String TAG = "Fuse.LocalNotifications";
	static final String PREFS = "com.fuse.LocalNotifications.scheduled";
	static final int MAX_PENDING = 64;

	static final Handler _mainHandler = new Handler(Looper.getMainLooper());
	static final Object _lock = new Object();
	static final ArrayList<String> _pending = new ArrayList<String>();
	static final AtomicInteger _nextId = new AtomicInteger((int)((System.currentTimeMillis() / 1000) & 0x3fffffff));
	static volatile Listener _listener;
	static volatile boolean _interactive;

	private LocalNotificationHandler() {}

	public static void setListener(Listener listener)
	{
		_listener = listener;
	}

	public static void setInteractive(boolean interactive)
	{
		_interactive = interactive;
		if (interactive)
			flushPending();
	}

	public static void schedule(Context context, String title, String body, String payload, boolean sound, int delaySeconds)
	{
		context = context.getApplicationContext();
		String json = payloadJson(title, body, payload);
		int id = _nextId.incrementAndGet();

		if (delaySeconds <= 0)
		{
			fire(context, id, json, sound);
			return;
		}

		long at = System.currentTimeMillis() + delaySeconds * 1000L;
		store(context, id, json, sound, at);
		setAlarm(context, id, json, sound, at);
	}

	public static void onAlarm(Context context, Intent intent)
	{
		String json = intent.getStringExtra(EXTRA_PAYLOAD);
		int id;
		boolean sound;
		if (json != null)
		{
			id = intent.getIntExtra(EXTRA_ID, 0);
			sound = intent.getBooleanExtra(EXTRA_SOUND, false);
			unstore(context, id);
		}
		else
		{
			if (!intent.hasExtra(ACTION))
				return;
			id = intent.getIntExtra("id", 0);
			sound = intent.getBooleanExtra("sound", false);
			json = payloadJson(intent.getStringExtra("title"), intent.getStringExtra("body"), intent.getStringExtra(ACTION));
		}
		fire(context, id, json, sound);
	}

	public static void onBoot(Context context)
	{
		SharedPreferences prefs = prefs(context);
		long now = System.currentTimeMillis();
		for (Map.Entry<String, ?> entry : prefs.getAll().entrySet())
		{
			int id;
			JSONObject stored;
			try
			{
				id = Integer.parseInt(entry.getKey());
				stored = new JSONObject(String.valueOf(entry.getValue()));
			}
			catch (NumberFormatException | JSONException e)
			{
				prefs.edit().remove(entry.getKey()).apply();
				continue;
			}
			String json = stored.optString("json", "{}");
			boolean sound = stored.optBoolean("sound", false);
			long at = stored.optLong("at", now);
			if (at <= now)
			{
				prefs.edit().remove(entry.getKey()).apply();
				showNotification(context, id, json, sound);
			}
			else
			{
				setAlarm(context, id, json, sound, at);
			}
		}
	}

	public static boolean handleIntent(Intent intent)
	{
		if (intent == null || !ACTION.equals(intent.getAction()))
			return false;
		String json = intent.getStringExtra(EXTRA_PAYLOAD);
		if (json == null)
			json = payloadJson(intent.getStringExtra("title"), intent.getStringExtra("body"), intent.getStringExtra(ACTION));
		intent.setAction(null);
		deliver(json, true);
		return true;
	}

	public static void cancelScheduled(Context context)
	{
		context = context.getApplicationContext();
		AlarmManager alarmManager = (AlarmManager)context.getSystemService(Context.ALARM_SERVICE);
		SharedPreferences prefs = prefs(context);
		for (String key : prefs.getAll().keySet())
		{
			try
			{
				int id = Integer.parseInt(key);
				PendingIntent pendingIntent = PendingIntent.getBroadcast(context, id, alarmIntent(context),
					PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_NO_CREATE);
				if (pendingIntent != null)
				{
					if (alarmManager != null)
						alarmManager.cancel(pendingIntent);
					pendingIntent.cancel();
				}
			}
			catch (NumberFormatException e)
			{
			}
		}
		prefs.edit().clear().apply();
	}

	public static void clearAll(Context context)
	{
		NotificationManagerCompat.from(context).cancelAll();
	}

	static void fire(Context context, int id, String json, boolean sound)
	{
		if (_interactive && _listener != null)
			deliver(json, false);
		else
			showNotification(context, id, json, sound);
	}

	static void deliver(final String json, final boolean fromNotificationBar)
	{
		final Listener listener = _listener;
		if (listener == null)
		{
			queue(json);
			return;
		}
		_mainHandler.post(new Runnable() {
			public void run() { listener.onMessage(json, fromNotificationBar); }
		});
	}

	static void queue(String json)
	{
		synchronized (_lock)
		{
			if (_pending.size() >= MAX_PENDING)
				_pending.remove(0);
			_pending.add(json);
		}
		if (_interactive && _listener != null)
			flushPending();
	}

	static void flushPending()
	{
		final Listener listener = _listener;
		if (listener == null)
			return;
		final ArrayList<String> messages;
		synchronized (_lock)
		{
			if (_pending.isEmpty())
				return;
			messages = new ArrayList<String>(_pending);
			_pending.clear();
		}
		_mainHandler.post(new Runnable() {
			public void run() {
				for (String json : messages)
					listener.onMessage(json, true);
			}
		});
	}

	static String payloadJson(String title, String body, String payload)
	{
		JSONObject result = new JSONObject();
		try
		{
			result.put("title", title != null ? title : "");
			result.put("body", body != null ? body : "");
			result.put("payload", payload != null ? payload : "");
		}
		catch (JSONException e)
		{
		}
		return result.toString();
	}

	static SharedPreferences prefs(Context context)
	{
		return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
	}

	static void store(Context context, int id, String json, boolean sound, long at)
	{
		try
		{
			JSONObject stored = new JSONObject();
			stored.put("json", json);
			stored.put("sound", sound);
			stored.put("at", at);
			prefs(context).edit().putString(Integer.toString(id), stored.toString()).apply();
		}
		catch (JSONException e)
		{
		}
	}

	static void unstore(Context context, int id)
	{
		prefs(context).edit().remove(Integer.toString(id)).apply();
	}

	static Intent alarmIntent(Context context)
	{
		Intent intent = new Intent(context, LocalNotificationReceiver.class);
		intent.setAction(ACTION_ALARM);
		return intent;
	}

	static void setAlarm(Context context, int id, String json, boolean sound, long at)
	{
		AlarmManager alarmManager = (AlarmManager)context.getSystemService(Context.ALARM_SERVICE);
		if (alarmManager == null)
			return;

		Intent intent = alarmIntent(context);
		intent.putExtra(EXTRA_ID, id);
		intent.putExtra(EXTRA_PAYLOAD, json);
		intent.putExtra(EXTRA_SOUND, sound);
		PendingIntent pendingIntent = PendingIntent.getBroadcast(context, id, intent,
			PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

		try
		{
			if (Build.VERSION.SDK_INT >= 31 && !alarmManager.canScheduleExactAlarms())
				alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pendingIntent);
			else if (Build.VERSION.SDK_INT >= 23)
				alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pendingIntent);
			else
				alarmManager.setExact(AlarmManager.RTC_WAKEUP, at, pendingIntent);
		}
		catch (SecurityException e)
		{
			alarmManager.set(AlarmManager.RTC_WAKEUP, at, pendingIntent);
		}
	}

	static String setting(String value, String fallback)
	{
		return value != null && !value.isEmpty() ? value : fallback;
	}

	static String createChannel(NotificationManager manager)
	{
		String channelId = setting("@(project.android.notification.defaultChannelId)", "default_channel");
		if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(channelId) == null)
		{
			NotificationChannel channel = new NotificationChannel(channelId,
				setting("@(project.android.notification.defaultChannelName)", "App"),
				NotificationManager.IMPORTANCE_DEFAULT);
			channel.setDescription("@(project.android.notification.defaultChannelDescription)");
			manager.createNotificationChannel(channel);
		}
		return channelId;
	}

	static void showNotification(Context context, int id, String json, boolean sound)
	{
		try
		{
			NotificationManager manager = (NotificationManager)context.getSystemService(Context.NOTIFICATION_SERVICE);
			if (manager == null)
				return;

			JSONObject message = new JSONObject(json);
			String channelId = createChannel(manager);

			Intent intent = new Intent(context, @(activity.package).@(activity.name).class);
			intent.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
			intent.setAction(ACTION);
			intent.putExtra(EXTRA_PAYLOAD, json);
			PendingIntent contentIntent = PendingIntent.getActivity(context, id, intent,
				PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

			NotificationCompat.Builder builder = new NotificationCompat.Builder(context, channelId)
				.setSmallIcon(@(activity.package).R.mipmap.notif)
				.setContentTitle(message.optString("title"))
				.setContentText(message.optString("body"))
				.setWhen(System.currentTimeMillis())
				.setAutoCancel(true)
				.setPriority(NotificationCompat.PRIORITY_DEFAULT)
				.setContentIntent(contentIntent);

			if (sound)
				builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION));
			else
				builder.setSilent(true);

			Notification notification = builder.build();
			if (Build.VERSION.SDK_INT < 26)
			{
				if (sound)
					notification.defaults |= Notification.DEFAULT_SOUND;
				notification.defaults |= Notification.DEFAULT_LIGHTS | Notification.DEFAULT_VIBRATE;
			}
			manager.notify(id, notification);
		}
		catch (JSONException | RuntimeException e)
		{
			Log.e(TAG, "Could not show notification", e);
		}
	}
}
