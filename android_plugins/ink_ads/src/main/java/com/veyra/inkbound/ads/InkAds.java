package com.veyra.inkbound.ads;

import android.app.Activity;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

/**
 * Google AdMob rewarded ads for INKBOUND. Ads only play when the player taps to watch one.
 *
 * Players under 13 get child-directed requests (non-personalised, rated G only).
 *
 * Signals:
 *   rewarded()               the ad was watched to the end: give the reward
 *   closed()                 the ad was closed early: no reward
 *   unavailable(reason)      no ad could be shown (offline, none to fill): the game decides
 */
public class InkAds extends GodotPlugin {
    private static final String TAG = "InkAds";
    /** GOOGLE'S TEST rewarded ad unit. Replace with the game's own unit before release. */
    private static final String REWARDED_UNIT = "ca-app-pub-3940256099942544/5224354917";

    private RewardedAd ad;
    private boolean loading = false;
    private boolean earned = false;
    private boolean ready = false;

    public InkAds(Godot godot) {
        super(godot);
    }

    /** Daily reminder notification at hour:minute (local time); repeats every day. */
    @UsedByGodot
    public void schedule_reminder(int hour, int minute, String title, String text) {
        Activity act = getActivity();
        if (act != null) InkExtras.schedule(act.getApplicationContext(), hour, minute, title, text);
    }

    @UsedByGodot
    public void cancel_reminder() {
        Activity act = getActivity();
        if (act != null) InkExtras.cancel(act.getApplicationContext());
    }

    /** True when the app may post notifications (Android 13+ asks the player first). */
    @UsedByGodot
    public boolean can_notify() {
        Activity act = getActivity();
        if (act == null) return false;
        if (android.os.Build.VERSION.SDK_INT < 33) return true;
        return act.checkSelfPermission("android.permission.POST_NOTIFICATIONS")
                == android.content.pm.PackageManager.PERMISSION_GRANTED;
    }

    /** Asks for notification permission (Android 13+); the answer shows up in can_notify(). */
    @UsedByGodot
    public void ask_notify() {
        Activity act = getActivity();
        if (act != null && android.os.Build.VERSION.SDK_INT >= 33) {
            act.runOnUiThread(() -> act.requestPermissions(new String[] {"android.permission.POST_NOTIFICATIONS"}, 4712));
        }
    }

    /** Google Play's in-app review popup; emits review_done when it's over (shown or not). */
    @UsedByGodot
    public void request_review() {
        final Activity act = getActivity();
        if (act == null) {
            emitSignal("review_done");
            return;
        }
        act.runOnUiThread(() -> InkExtras.review(act, () -> emitSignal("review_done")));
    }

    /** Starts Firebase Analytics (on = whether the player allows usage stats). */
    @UsedByGodot
    public void analytics_start(String apiKey, String appId, String projectId, String senderId, boolean on) {
        Activity act = getActivity();
        if (act != null) InkExtras.startAnalytics(act.getApplicationContext(), apiKey, appId, projectId, senderId, on);
    }

    @UsedByGodot
    public void analytics_enabled(boolean on) {
        InkExtras.setAnalytics(on);
    }

    @UsedByGodot
    public void log_event(String name, String json) {
        InkExtras.log(name, json);
    }

    /** Opens Android's share sheet with a text message (for challenging a friend). */
    @UsedByGodot
    public void share(String text) {
        final Activity activity = getActivity();
        if (activity == null) return;
        activity.runOnUiThread(() -> {
            try {
                android.content.Intent send = new android.content.Intent(android.content.Intent.ACTION_SEND);
                send.setType("text/plain");
                send.putExtra(android.content.Intent.EXTRA_TEXT, text);
                activity.startActivity(android.content.Intent.createChooser(send, "Challenge a friend"));
            } catch (Exception e) {
                Log.w(TAG, "share failed", e);
            }
        });
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "InkAds";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("rewarded"));
        s.add(new SignalInfo("closed"));
        s.add(new SignalInfo("review_done"));
        s.add(new SignalInfo("unavailable", String.class));
        return s;
    }

    /** Starts AdMob and loads the first ad. child = the player said they're under 13. */
    @UsedByGodot
    public void init(boolean child) {
        Activity act = getActivity();
        if (act == null) {
            return;
        }
        RequestConfiguration.Builder cfg = MobileAds.getRequestConfiguration().toBuilder();
        if (child) {
            cfg.setTagForChildDirectedTreatment(RequestConfiguration.TAG_FOR_CHILD_DIRECTED_TREATMENT_TRUE);
            cfg.setTagForUnderAgeOfConsent(RequestConfiguration.TAG_FOR_UNDER_AGE_OF_CONSENT_TRUE);
            cfg.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G);
        } else {
            cfg.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_PG);
        }
        MobileAds.setRequestConfiguration(cfg.build());
        new Thread(() -> {
            MobileAds.initialize(act, status -> act.runOnUiThread(() -> {
                ready = true;
                load();
            }));
        }).start();
    }

    /** True when an ad is loaded and can be shown straight away. */
    @UsedByGodot
    public boolean is_ready() {
        return ad != null;
    }

    /** Shows a rewarded ad. placement is just a name for logs ("endless_continue"...). */
    @UsedByGodot
    public void show_rewarded(String placement) {
        Activity act = getActivity();
        if (act == null) {
            emitSignal("unavailable", "no activity");
            return;
        }
        act.runOnUiThread(() -> {
            if (ad == null) {
                load();
                emitSignal("unavailable", ready ? "no ad loaded" : "ads not started");
                return;
            }
            earned = false;
            RewardedAd showing = ad;
            ad = null;
            showing.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    emitSignal(earned ? "rewarded" : "closed");
                    load();
                }

                @Override
                public void onAdFailedToShowFullScreenContent(@NonNull AdError error) {
                    Log.w(TAG, "show failed: " + error.getMessage());
                    emitSignal("unavailable", error.getMessage());
                    load();
                }
            });
            Log.i(TAG, "showing rewarded ad for " + placement);
            showing.show(act, reward -> earned = true);
        });
    }

    private void load() {
        Activity act = getActivity();
        if (act == null || loading || ad != null || !ready) {
            return;
        }
        loading = true;
        act.runOnUiThread(() -> RewardedAd.load(act, REWARDED_UNIT, new AdRequest.Builder().build(),
                new RewardedAdLoadCallback() {
                    @Override
                    public void onAdLoaded(@NonNull RewardedAd loaded) {
                        loading = false;
                        ad = loaded;
                    }

                    @Override
                    public void onAdFailedToLoad(@NonNull LoadAdError error) {
                        loading = false;
                        Log.w(TAG, "load failed: " + error.getMessage());
                    }
                }));
    }
}
