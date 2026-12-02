package com.veyra.inkbound.ads;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;

import com.google.android.play.core.review.ReviewInfo;
import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.analytics.FirebaseAnalytics;

import org.json.JSONObject;

import java.util.Calendar;
import java.util.Iterator;

/**
 * Daily reminder notifications, Google Play's in-app review popup and Firebase Analytics,
 * used by InkAds (the game's one Android plugin).
 */
final class InkExtras {
    static final String TAG = "InkExtras";
    static final String PREFS = "ink_reminder";
    static final String CHANNEL = "daily";
    static final int REQUEST = 4711;

    private InkExtras() {}

    // ------------------------------------------------------------------ daily reminder

    /** Remembers the reminder and sets a daily alarm at hour:minute (local time). */
    static void schedule(Context ctx, int hour, int minute, String title, String text) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("on", true).putInt("hour", hour).putInt("minute", minute)
                .putString("title", title).putString("text", text).apply();
        setAlarm(ctx);
    }

    static void cancel(Context ctx) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("on", false).apply();
        AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
        if (am != null) am.cancel(pending(ctx));
    }

    /** (Re)sets the alarm from the saved reminder, if it's on (also after a reboot). */
    static void setAlarm(Context ctx) {
        SharedPreferences p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!p.getBoolean("on", false)) return;
        Calendar c = Calendar.getInstance();
        c.set(Calendar.HOUR_OF_DAY, p.getInt("hour", 18));
        c.set(Calendar.MINUTE, p.getInt("minute", 0));
        c.set(Calendar.SECOND, 0);
        if (c.getTimeInMillis() <= System.currentTimeMillis() + 60_000L) {
            c.add(Calendar.DAY_OF_YEAR, 1);
        }
        AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        // Inexact: Android may move it a little to save battery, which is fine for a nudge.
        am.setInexactRepeating(AlarmManager.RTC_WAKEUP, c.getTimeInMillis(), AlarmManager.INTERVAL_DAY, pending(ctx));
    }

    static PendingIntent pending(Context ctx) {
        Intent i = new Intent(ctx, ReminderReceiver.class);
        return PendingIntent.getBroadcast(ctx, REQUEST, i,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    /** Shows the reminder notification (tapping it opens the game). */
    static void show(Context ctx) {
        SharedPreferences p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!p.getBoolean("on", false)) return;
        NotificationManager nm = (NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return;
        if (Build.VERSION.SDK_INT >= 33 && ctx.checkSelfPermission("android.permission.POST_NOTIFICATIONS")
                != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            return;
        }
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "Daily reminder", NotificationManager.IMPORTANCE_DEFAULT);
            ch.setDescription("A nudge when the daily challenge is ready");
            nm.createNotificationChannel(ch);
        }
        Intent open = ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName());
        if (open == null) return;
        open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent tap = PendingIntent.getActivity(ctx, REQUEST + 1, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        android.app.Notification.Builder b = Build.VERSION.SDK_INT >= 26
                ? new android.app.Notification.Builder(ctx, CHANNEL)
                : new android.app.Notification.Builder(ctx);
        b.setSmallIcon(R.drawable.ic_ink_notify)
                .setContentTitle(p.getString("title", "INKBOUND"))
                .setContentText(p.getString("text", "Your daily challenge is ready!"))
                .setContentIntent(tap)
                .setAutoCancel(true);
        nm.notify(REQUEST, b.build());
    }

    // ------------------------------------------------------------------ review

    /** Google Play's own "rate this app" popup. Play decides whether it actually shows. */
    static void review(Activity act, Runnable done) {
        try {
            ReviewManager rm = ReviewManagerFactory.create(act);
            rm.requestReviewFlow().addOnCompleteListener(task -> {
                if (!task.isSuccessful()) {
                    done.run();
                    return;
                }
                ReviewInfo info = task.getResult();
                rm.launchReviewFlow(act, info).addOnCompleteListener(t -> done.run());
            });
        } catch (Exception e) {
            Log.w(TAG, "review failed", e);
            done.run();
        }
    }

    // ------------------------------------------------------------------ analytics

    private static FirebaseAnalytics analytics;

    /** Starts Firebase Analytics with the game's Firebase settings (no google-services.json). */
    static void startAnalytics(Context ctx, String apiKey, String appId, String projectId, String senderId, boolean on) {
        try {
            if (FirebaseApp.getApps(ctx).isEmpty()) {
                FirebaseOptions o = new FirebaseOptions.Builder()
                        .setApiKey(apiKey).setApplicationId(appId).setProjectId(projectId)
                        .setGcmSenderId(senderId).build();
                FirebaseApp.initializeApp(ctx, o);
            }
            analytics = FirebaseAnalytics.getInstance(ctx);
            analytics.setAnalyticsCollectionEnabled(on);
        } catch (Exception e) {
            Log.w(TAG, "analytics failed to start", e);
            analytics = null;
        }
    }

    static void setAnalytics(boolean on) {
        if (analytics != null) analytics.setAnalyticsCollectionEnabled(on);
    }

    /** Logs an event; params is a JSON object of strings and numbers. */
    static void log(String name, String params) {
        if (analytics == null) return;
        try {
            Bundle b = new Bundle();
            JSONObject j = new JSONObject(params == null || params.isEmpty() ? "{}" : params);
            Iterator<String> keys = j.keys();
            while (keys.hasNext()) {
                String k = keys.next();
                Object v = j.get(k);
                if (v instanceof Integer || v instanceof Long) b.putLong(k, ((Number) v).longValue());
                else if (v instanceof Number) b.putDouble(k, ((Number) v).doubleValue());
                else b.putString(k, String.valueOf(v));
            }
            analytics.logEvent(name, b);
        } catch (Exception e) {
            Log.w(TAG, "log failed: " + name, e);
        }
    }
}
