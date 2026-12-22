package com.fuse.LocalNotifications;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class LocalNotificationReceiver extends BroadcastReceiver
{
	@Override
	public void onReceive(Context context, Intent intent)
	{
		if (intent != null)
			LocalNotificationHandler.onAlarm(context.getApplicationContext(), intent);
	}
}
