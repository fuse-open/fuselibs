package com.fuse.PushNotifications;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationChannelGroup;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.media.AudioAttributes;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import com.google.firebase.messaging.RemoteMessage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

public final class PushNotificationHandler
{
	public interface Listener
	{
		void onToken(String token);
		void onTokenError(String message);
		void onMessage(String json, boolean fromNotificationBar);
	}

	public static final String ACTION = "fuseBackgroundNotify";
	public static final String EXTRA_PAYLOAD = "fuse.push.payload";

	static final String TAG = "Fuse.PushNotifications";
	static final int MAX_PENDING = 64;
	static final int MAX_IMAGE_BYTES = 8 * 1024 * 1024;
	static final int MAX_IMAGE_SIDE = 1440;
	static final int IMAGE_TIMEOUT_MS = 5000;

	static final Handler _mainHandler = new Handler(Looper.getMainLooper());
	static final Object _lock = new Object();
	static final ArrayList<String> _pending = new ArrayList<String>();
	static final AtomicInteger _nextId = new AtomicInteger((int)((System.currentTimeMillis() / 1000) & 0x3fffffff));
	static volatile Listener _listener;
	static volatile boolean _interactive;
	static String _lastDeliveredMessageId;

	private PushNotificationHandler() {}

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

	public static void onNewToken(final String token)
	{
		final Listener listener = _listener;
		if (listener == null || token == null)
			return;
		_mainHandler.post(new Runnable() {
			public void run() { listener.onToken(token); }
		});
	}

	public static void onTokenError(final String message)
	{
		final Listener listener = _listener;
		if (listener == null)
			return;
		_mainHandler.post(new Runnable() {
			public void run() { listener.onTokenError(message); }
		});
	}

	public static void onMessageReceived(Context context, RemoteMessage message)
	{
		JSONObject payload = payloadFromData(message.getData());
		addNotificationPart(payload, message.getNotification());
		String json = payload.toString();

		if (_interactive && _listener != null)
		{
			deliver(json, false);
			return;
		}

		JSONObject alert = findAlert(payload);
		if (alert != null)
			showNotification(context, alert, json);
		else
			queue(json);
	}

	public static boolean handleIntent(Intent intent)
	{
		if (intent == null)
			return false;
		Bundle extras = intent.getExtras();
		if (extras == null)
			return false;

		String json = null;
		if (ACTION.equals(intent.getAction()))
		{
			json = extras.getString(EXTRA_PAYLOAD);
			if (json == null)
				json = bundleToJson(extras).toString();
			intent.setAction(null);
		}
		else
		{
			String messageId = extras.getString("google.message_id");
			if (messageId == null)
				return false;
			intent.removeExtra("google.message_id");
			synchronized (_lock)
			{
				if (messageId.equals(_lastDeliveredMessageId))
					return true;
				_lastDeliveredMessageId = messageId;
			}
			json = systemNotificationPayload(extras).toString();
		}

		deliver(json, true);
		return true;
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

	public static void clearAll(Context context)
	{
		NotificationManagerCompat.from(context).cancelAll();
	}

	public static boolean areNotificationsEnabled(Context context)
	{
		return NotificationManagerCompat.from(context).areNotificationsEnabled();
	}

	static JSONObject payloadFromData(Map<String, String> data)
	{
		JSONObject result = new JSONObject();
		if (data == null)
			return result;
		for (Map.Entry<String, String> entry : data.entrySet())
		{
			String key = entry.getKey();
			if (key == null)
				continue;
			try
			{
				result.put(key, parseValue(entry.getValue()));
			}
			catch (JSONException e)
			{
				Log.w(TAG, "Skipping data entry '" + key + "'");
			}
		}
		return result;
	}

	static Object parseValue(String value)
	{
		if (value == null)
			return "";
		String trimmed = value.trim();
		if (trimmed.length() > 1)
		{
			char first = trimmed.charAt(0);
			try
			{
				if (first == '{')
					return new JSONObject(trimmed);
				if (first == '[')
					return new JSONArray(trimmed);
			}
			catch (JSONException e)
			{
			}
		}
		return value;
	}

	static void addNotificationPart(JSONObject payload, RemoteMessage.Notification notification)
	{
		if (notification == null || payload.has("notification"))
			return;
		try
		{
			JSONObject alert = new JSONObject();
			if (notification.getTitle() != null)
				alert.put("title", notification.getTitle());
			if (notification.getBody() != null)
				alert.put("body", notification.getBody());
			if (notification.getChannelId() != null)
				alert.put("notificationChannelId", notification.getChannelId());
			if (notification.getImageUrl() != null)
			{
				alert.put("notificationStyle", "bigpicturestyle");
				alert.put("featuredImage", notification.getImageUrl().toString());
			}
			payload.put("notification", new JSONObject().put("alert", alert));
		}
		catch (JSONException e)
		{
		}
	}

	static JSONObject systemNotificationPayload(Bundle extras)
	{
		JSONObject result = new JSONObject();
		for (String key : extras.keySet())
		{
			if (key.startsWith("google.") || key.startsWith("gcm.") || key.equals("from") || key.equals("collapse_key"))
				continue;
			Object value = extras.get(key);
			if (!(value instanceof String))
				continue;
			try
			{
				result.put(key, parseValue((String)value));
			}
			catch (JSONException e)
			{
			}
		}
		return result;
	}

	static JSONObject bundleToJson(Bundle bundle)
	{
		JSONObject result = new JSONObject();
		if (bundle == null)
			return result;
		for (String key : bundle.keySet())
		{
			Object value = bundle.get(key);
			try
			{
				if (value instanceof Bundle)
					result.put(key, bundleToJson((Bundle)value));
				else if (value instanceof String || value instanceof Boolean || value instanceof Integer
					|| value instanceof Long || value instanceof Double)
					result.put(key, value);
			}
			catch (JSONException e)
			{
			}
		}
		return result;
	}

	static JSONObject findAlert(JSONObject payload)
	{
		JSONObject alert = alertIn(payload.optJSONObject("notification"));
		if (alert == null)
			alert = alertIn(payload.optJSONObject("aps"));
		return alert;
	}

	static JSONObject alertIn(JSONObject section)
	{
		if (section == null)
			return null;
		Object alert = section.opt("alert");
		if (alert instanceof JSONObject)
			return (JSONObject)alert;
		if (alert instanceof String)
		{
			try
			{
				JSONObject result = new JSONObject(section.toString());
				result.remove("alert");
				result.put("title", alert);
				return result;
			}
			catch (JSONException e)
			{
				return null;
			}
		}
		return null;
	}

	static String opt(JSONObject json, String key)
	{
		Object value = json.opt(key);
		if (value == null || value == JSONObject.NULL)
			return "";
		return value.toString();
	}

	static boolean isSet(String value)
	{
		return value != null && !value.isEmpty();
	}

	static String lower(String value)
	{
		return value == null ? "" : value.toLowerCase(java.util.Locale.ROOT);
	}

	static String setting(String value, String fallback)
	{
		return isSet(value) ? value : fallback;
	}

	static Integer parseColor(String value)
	{
		if (!isSet(value))
			return null;
		try
		{
			return Color.parseColor(value);
		}
		catch (IllegalArgumentException e)
		{
			try
			{
				return Color.parseColor("#" + value);
			}
			catch (IllegalArgumentException e2)
			{
				Log.w(TAG, "Invalid color '" + value + "'");
				return null;
			}
		}
	}

	static void showNotification(Context context, JSONObject alert, String json)
	{
		try
		{
			NotificationManager manager = (NotificationManager)context.getSystemService(Context.NOTIFICATION_SERVICE);
			if (manager == null)
				return;

			String channelId = createChannel(manager, alert);
			int id = _nextId.incrementAndGet();

			Intent intent = new Intent(context, @(activity.package).@(activity.name).class);
			intent.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
			intent.setAction(ACTION);
			intent.putExtra(EXTRA_PAYLOAD, json);
			PendingIntent pendingIntent = PendingIntent.getActivity(context, id, intent,
				PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

			String title = opt(alert, "title");
			String body = opt(alert, "body");
			NotificationCompat.Builder builder = new NotificationCompat.Builder(context, channelId)
				.setSmallIcon(@(activity.package).R.mipmap.notif)
				.setContentText(body)
				.setAutoCancel(true)
				.setContentIntent(pendingIntent);

			if (isSet(title))
			{
				String noTitleMinApi = "@(project.android.notification.noTitleStyleMinAPIVersion)";
				if (!isSet(noTitleMinApi) || Build.VERSION.SDK_INT < parseInt(noTitleMinApi, Integer.MAX_VALUE))
					builder.setContentTitle(title);
			}

			String badgeNumber = opt(alert, "notificationBadgeNumber");
			if (isSet(badgeNumber))
				builder.setNumber(parseInt(badgeNumber, 0));

			switch (lower(opt(alert, "notificationBadgeIconType")))
			{
				case "none": builder.setBadgeIconType(NotificationCompat.BADGE_ICON_NONE); break;
				case "small": builder.setBadgeIconType(NotificationCompat.BADGE_ICON_SMALL); break;
				case "large": builder.setBadgeIconType(NotificationCompat.BADGE_ICON_LARGE); break;
			}

			switch (lower(setting(opt(alert, "notificationLockscreenVisibility"), "@(project.android.notification.notificationLockscreenVisibility)")))
			{
				case "public": builder.setVisibility(NotificationCompat.VISIBILITY_PUBLIC); break;
				case "secret": builder.setVisibility(NotificationCompat.VISIBILITY_SECRET); break;
				case "private": builder.setVisibility(NotificationCompat.VISIBILITY_PRIVATE); break;
			}

			String category = lower(opt(alert, "notificationCategory"));
			switch (category)
			{
				case "alarm": builder.setCategory(NotificationCompat.CATEGORY_ALARM); break;
				case "reminder": builder.setCategory(NotificationCompat.CATEGORY_REMINDER); break;
				case "event": builder.setCategory(NotificationCompat.CATEGORY_EVENT); break;
				case "call": builder.setCategory(NotificationCompat.CATEGORY_CALL); break;
				case "message": builder.setCategory(NotificationCompat.CATEGORY_MESSAGE); break;
				case "email": builder.setCategory(NotificationCompat.CATEGORY_EMAIL); break;
				case "promo": builder.setCategory(NotificationCompat.CATEGORY_PROMO); break;
				case "recommendation": builder.setCategory(NotificationCompat.CATEGORY_RECOMMENDATION); break;
				case "social": builder.setCategory(NotificationCompat.CATEGORY_SOCIAL); break;
				case "error": builder.setCategory(NotificationCompat.CATEGORY_ERROR); break;
				case "progress": builder.setCategory(NotificationCompat.CATEGORY_PROGRESS); break;
				case "service": builder.setCategory(NotificationCompat.CATEGORY_SERVICE); break;
				case "status": builder.setCategory(NotificationCompat.CATEGORY_STATUS); break;
				case "system": builder.setCategory(NotificationCompat.CATEGORY_SYSTEM); break;
				case "transport": builder.setCategory(NotificationCompat.CATEGORY_TRANSPORT); break;
			}

			switch (lower(opt(alert, "notificationPriority")))
			{
				case "high": builder.setPriority(NotificationCompat.PRIORITY_HIGH); break;
				case "low": builder.setPriority(NotificationCompat.PRIORITY_LOW); break;
				case "max": builder.setPriority(NotificationCompat.PRIORITY_MAX); break;
				case "min": builder.setPriority(NotificationCompat.PRIORITY_MIN); break;
				default: builder.setPriority(NotificationCompat.PRIORITY_DEFAULT); break;
			}

			Integer color = parseColor(setting(opt(alert, "color"), "@(project.android.notificationIcon.color)"));
			if (color != null)
				builder.setColor(color);

			String style = lower(opt(alert, "notificationStyle"));
			String bigTitle = opt(alert, "bigTitle");
			String bigBody = opt(alert, "bigBody");
			if (style.equals("bigtextstyle"))
			{
				builder.setStyle(new NotificationCompat.BigTextStyle()
					.bigText(bigBody)
					.setBigContentTitle(bigTitle));
			}
			else if (style.equals("bigpicturestyle"))
			{
				NotificationCompat.BigPictureStyle pictureStyle = new NotificationCompat.BigPictureStyle();
				if (isSet(bigTitle))
					pictureStyle.setBigContentTitle(bigTitle);
				if (isSet(bigBody))
					pictureStyle.setSummaryText(bigBody);
				Bitmap picture = loadImage(context, opt(alert, "featuredImage"));
				if (picture != null)
				{
					pictureStyle.bigPicture(picture);
					builder.setStyle(pictureStyle);
				}
			}

			String sound = opt(alert, "sound");
			Notification notification = builder.build();
			if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O)
			{
				if (isSet(sound))
					notification.defaults |= Notification.DEFAULT_SOUND;
				notification.defaults |= Notification.DEFAULT_LIGHTS | Notification.DEFAULT_VIBRATE;
			}
			manager.notify(id, notification);
		}
		catch (RuntimeException e)
		{
			Log.e(TAG, "Could not show notification", e);
		}
	}

	static int parseInt(String value, int fallback)
	{
		try
		{
			return Integer.parseInt(value.trim());
		}
		catch (RuntimeException e)
		{
			return fallback;
		}
	}

	static boolean parseBool(String value)
	{
		return Boolean.parseBoolean(value == null ? "" : value.trim());
	}

	static String createChannel(NotificationManager manager, JSONObject alert)
	{
		String channelId = setting("@(project.android.notification.defaultChannelId)", "default_channel");
		String channelName = setting("@(project.android.notification.defaultChannelName)", "App");
		String payloadChannelId = opt(alert, "notificationChannelId");
		String payloadChannelName = opt(alert, "notificationChannelName");
		if (isSet(payloadChannelId) && isSet(payloadChannelName))
		{
			channelId = payloadChannelId;
			channelName = payloadChannelName;
		}

		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O)
			return channelId;

		if (isSet(payloadChannelId) && !isSet(payloadChannelName) && manager.getNotificationChannel(payloadChannelId) != null)
			return payloadChannelId;

		int importance = NotificationManager.IMPORTANCE_DEFAULT;
		switch (lower(setting(opt(alert, "notificationChannelImportance"), "@(project.android.notification.defaultChannelImportance)")))
		{
			case "urgent": importance = NotificationManager.IMPORTANCE_HIGH; break;
			case "high": importance = NotificationManager.IMPORTANCE_DEFAULT; break;
			case "medium": importance = NotificationManager.IMPORTANCE_LOW; break;
			case "low": importance = NotificationManager.IMPORTANCE_MIN; break;
			case "none": importance = NotificationManager.IMPORTANCE_NONE; break;
		}

		NotificationChannel channel = new NotificationChannel(channelId, channelName, importance);
		channel.setDescription(setting(opt(alert, "notificationChannelDescription"), "@(project.android.notification.defaultChannelDescription)"));

		Integer lightColor = parseColor(setting(opt(alert, "notificationChannelLightColor"), "@(project.android.notification.defaultChannelLightColor)"));
		if (lightColor != null)
		{
			channel.enableLights(true);
			channel.setLightColor(lightColor);
		}

		if (parseBool(setting(opt(alert, "notificationChannelIsVibrationOn"), "@(project.android.notification.notificationChannelIsVibrationOn)")))
		{
			channel.enableVibration(true);
			channel.setVibrationPattern(new long[] { 0, 250, 250, 250 });
		}

		if (parseBool(setting(opt(alert, "notificationChannelIsSoundOn"), "@(project.android.notification.notificationChannelIsSoundOn)")))
		{
			String category = lower(opt(alert, "notificationCategory"));
			boolean alarm = category.equals("alarm") || category.equals("reminder");
			Uri soundUri = RingtoneManager.getDefaultUri(alarm ? RingtoneManager.TYPE_ALARM : RingtoneManager.TYPE_NOTIFICATION);
			AudioAttributes attributes = new AudioAttributes.Builder()
				.setUsage(alarm ? AudioAttributes.USAGE_ALARM : AudioAttributes.USAGE_NOTIFICATION)
				.setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
				.build();
			channel.setSound(soundUri, attributes);
		}

		switch (lower(setting(opt(alert, "notificationChannelLockscreenVisibility"), "@(project.android.notification.notificationChannelLockscreenVisibility)")))
		{
			case "public": channel.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC); break;
			case "secret": channel.setLockscreenVisibility(Notification.VISIBILITY_SECRET); break;
			case "private": channel.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE); break;
		}

		String showBadge = setting(opt(alert, "notificationChannelIsShowBadgeOn"), "@(project.android.notification.notificationChannelIsShowBadgeOn)");
		if (isSet(showBadge))
			channel.setShowBadge(parseBool(showBadge));

		String groupId = setting("@(project.android.notification.defaultChannelGroupId)", "default_group");
		String groupName = setting("@(project.android.notification.defaultChannelGroupName)", "Categories");
		String payloadGroupId = opt(alert, "notificationChannelGroupId");
		String payloadGroupName = opt(alert, "notificationChannelGroupName");
		if (isSet(payloadGroupId) && isSet(payloadGroupName))
		{
			groupId = payloadGroupId;
			groupName = payloadGroupName;
		}
		manager.createNotificationChannelGroup(new NotificationChannelGroup(groupId, groupName));
		channel.setGroup(groupId);
		manager.createNotificationChannel(channel);
		return channelId;
	}

	static Bitmap loadImage(Context context, String source)
	{
		if (!isSet(source))
			return null;
		byte[] data = null;
		if (source.startsWith("https://") || source.startsWith("http://"))
		{
			data = download(source);
		}
		else
		{
			int resourceId = com.fuse.R.get(source);
			if (resourceId != -1)
			{
				try
				{
					data = readAll(context.getResources().openRawResource(resourceId));
				}
				catch (RuntimeException e)
				{
					data = null;
				}
			}
			else
			{
				data = readAll(BundleFiles.OpenBundledFile(context, "@(project.name)", source));
			}
		}
		if (data == null)
		{
			Log.w(TAG, "Could not load notification image '" + source + "'");
			return null;
		}
		return decode(data);
	}

	static byte[] download(String url)
	{
		HttpURLConnection connection = null;
		try
		{
			connection = (HttpURLConnection)new URL(url).openConnection();
			connection.setConnectTimeout(IMAGE_TIMEOUT_MS);
			connection.setReadTimeout(IMAGE_TIMEOUT_MS);
			if (connection.getResponseCode() != HttpURLConnection.HTTP_OK)
				return null;
			if (connection.getContentLength() > MAX_IMAGE_BYTES)
				return null;
			return readAll(connection.getInputStream());
		}
		catch (IOException | RuntimeException e)
		{
			Log.w(TAG, "Could not download notification image: " + e);
			return null;
		}
		finally
		{
			if (connection != null)
				connection.disconnect();
		}
	}

	static byte[] readAll(InputStream stream)
	{
		if (stream == null)
			return null;
		try
		{
			ByteArrayOutputStream buffer = new ByteArrayOutputStream();
			byte[] chunk = new byte[16 * 1024];
			int read;
			while ((read = stream.read(chunk)) != -1)
			{
				if (buffer.size() + read > MAX_IMAGE_BYTES)
					return null;
				buffer.write(chunk, 0, read);
			}
			return buffer.toByteArray();
		}
		catch (IOException e)
		{
			return null;
		}
		finally
		{
			try
			{
				stream.close();
			}
			catch (IOException e)
			{
			}
		}
	}

	static Bitmap decode(byte[] data)
	{
		BitmapFactory.Options bounds = new BitmapFactory.Options();
		bounds.inJustDecodeBounds = true;
		BitmapFactory.decodeByteArray(data, 0, data.length, bounds);
		if (bounds.outWidth <= 0 || bounds.outHeight <= 0)
			return null;
		int sampleSize = 1;
		while (bounds.outWidth / (sampleSize * 2) >= MAX_IMAGE_SIDE || bounds.outHeight / (sampleSize * 2) >= MAX_IMAGE_SIDE)
			sampleSize *= 2;
		BitmapFactory.Options options = new BitmapFactory.Options();
		options.inSampleSize = sampleSize;
		try
		{
			return BitmapFactory.decodeByteArray(data, 0, data.length, options);
		}
		catch (OutOfMemoryError e)
		{
			Log.w(TAG, "Notification image is too large");
			return null;
		}
	}
}
