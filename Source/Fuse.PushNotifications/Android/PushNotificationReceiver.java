package com.fuse.PushNotifications;

import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

public class PushNotificationReceiver extends FirebaseMessagingService
{
	@Override
	public void onNewToken(String token)
	{
		PushNotificationHandler.onNewToken(token);
	}

	@Override
	public void onMessageReceived(RemoteMessage message)
	{
		PushNotificationHandler.onMessageReceived(this, message);
	}
}
