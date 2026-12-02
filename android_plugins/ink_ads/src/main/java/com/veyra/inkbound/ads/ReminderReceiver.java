package com.veyra.inkbound.ads;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/**
 * Fires once a day for the reminder notification, and after the phone restarts (alarms are
 * cleared on reboot) to set the daily alarm again.
 */
public class ReminderReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context ctx, Intent intent) {
        String action = intent.getAction();
        if (Intent.ACTION_BOOT_COMPLETED.equals(action) || "android.intent.action.MY_PACKAGE_REPLACED".equals(action)) {
            InkExtras.setAlarm(ctx);
            return;
        }
        InkExtras.show(ctx);
    }
}
