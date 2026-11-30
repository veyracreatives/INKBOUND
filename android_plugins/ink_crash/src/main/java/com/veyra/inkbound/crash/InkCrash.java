package com.veyra.inkbound.crash;

import android.app.Activity;
import android.content.Context;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.crashlytics.FirebaseCrashlytics;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * Firebase Crashlytics for INKBOUND: crash reports (Java and native), plus script errors
 * from the game sent as non-fatal reports. Firebase is started from code with the
 * project's settings, so no google-services.json or Gradle plugin is needed.
 */
public class InkCrash extends GodotPlugin {
    private static final String TAG = "InkCrash";
    private FirebaseCrashlytics crashlytics;

    public InkCrash(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "InkCrash";
    }

    /** Starts Firebase + Crashlytics. appId is the Firebase Android app id (1:...:android:...). */
    @UsedByGodot
    public boolean start(String appId, String apiKey, String projectId, String senderId) {
        Activity activity = getActivity();
        if (activity == null || appId.isEmpty()) return false;
        try {
            Context ctx = activity.getApplicationContext();
            if (FirebaseApp.getApps(ctx).isEmpty()) {
                FirebaseOptions options = new FirebaseOptions.Builder()
                        .setApplicationId(appId)
                        .setApiKey(apiKey)
                        .setProjectId(projectId)
                        .setGcmSenderId(senderId)
                        .build();
                FirebaseApp.initializeApp(ctx, options);
            }
            crashlytics = FirebaseCrashlytics.getInstance();
            crashlytics.setCrashlyticsCollectionEnabled(true);
            return true;
        } catch (Exception e) {
            Log.w(TAG, "Crashlytics could not start", e);
            return false;
        }
    }

    /** A breadcrumb shown with the next crash report. */
    @UsedByGodot
    public void log(String message) {
        if (crashlytics != null) crashlytics.log(message);
    }

    @UsedByGodot
    public void setUser(String id) {
        if (crashlytics != null) crashlytics.setUserId(id);
    }

    @UsedByGodot
    public void setKey(String key, String value) {
        if (crashlytics != null) crashlytics.setCustomKey(key, value);
    }

    /** A script error from the game, reported as a non-fatal issue. */
    @UsedByGodot
    public void recordError(String message, String where) {
        if (crashlytics == null) return;
        GodotScriptError e = new GodotScriptError(message);
        e.setStackTrace(new StackTraceElement[]{new StackTraceElement("GDScript", where, where, 0)});
        crashlytics.recordException(e);
    }

    /** Debug builds only: makes a real crash to check reports arrive. */
    @UsedByGodot
    public void testCrash() {
        Activity activity = getActivity();
        if (activity != null) {
            activity.runOnUiThread(() -> {
                throw new RuntimeException("INKBOUND test crash");
            });
        }
    }

    static class GodotScriptError extends Exception {
        GodotScriptError(String message) {
            super(message);
        }
    }
}
