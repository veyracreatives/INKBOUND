package com.veyra.inkbound.googlesignin;

import android.app.Activity;
import android.os.CancellationSignal;
import android.util.Log;

import androidx.annotation.NonNull;
import java.util.HashSet;
import androidx.core.content.ContextCompat;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Set;
import java.util.concurrent.Executor;

/**
 * "Sign in with Google" for INKBOUND through Android's Credential Manager.
 * Gives the game a Google ID token, which services/account.gd trades for a Firebase sign-in.
 *
 * Signals: signed_in(id_token: String), failed(reason: String). The reason is "cancelled"
 * when the player closes the sheet, "no_account" when the phone has no Google account.
 */
public class InkGoogleSignIn extends GodotPlugin {
    private static final String TAG = "InkGoogleSignIn";

    public InkGoogleSignIn(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "InkGoogleSignIn";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("signed_in", String.class));
        signals.add(new SignalInfo("failed", String.class));
        return signals;
    }

    /** Shows Google's account sheet. webClientId is the Firebase project's Web client ID. */
    @UsedByGodot
    public void signIn(String webClientId) {
        Activity activity = getActivity();
        if (activity == null) {
            send("failed", "no activity");
            return;
        }
        activity.runOnUiThread(() -> {
            try {
                CredentialManager manager = CredentialManager.create(activity);
                GetSignInWithGoogleOption option = new GetSignInWithGoogleOption.Builder(webClientId).build();
                GetCredentialRequest request = new GetCredentialRequest.Builder()
                        .addCredentialOption(option)
                        .build();
                Executor main = ContextCompat.getMainExecutor(activity);
                manager.getCredentialAsync(activity, request, new CancellationSignal(), main,
                        new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                            @Override
                            public void onResult(GetCredentialResponse response) {
                                handle(response.getCredential());
                            }

                            @Override
                            public void onError(@NonNull GetCredentialException e) {
                                Log.w(TAG, "sign-in failed", e);
                                if (e instanceof GetCredentialCancellationException) {
                                    send("failed", "cancelled");
                                } else if (e instanceof NoCredentialException) {
                                    send("failed", "no_account");
                                } else {
                                    send("failed", String.valueOf(e.getMessage()));
                                }
                            }
                        });
            } catch (Exception e) {
                Log.w(TAG, "sign-in could not start", e);
                send("failed", String.valueOf(e.getMessage()));
            }
        });
    }

    /** Forgets the chosen Google account, so the next sign-in asks again. */
    @UsedByGodot
    public void signOut() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        CredentialManager.create(activity).clearCredentialStateAsync(new ClearCredentialStateRequest(),
                new CancellationSignal(), ContextCompat.getMainExecutor(activity),
                new CredentialManagerCallback<Void, ClearCredentialException>() {
                    @Override
                    public void onResult(Void unused) {
                    }

                    @Override
                    public void onError(@NonNull ClearCredentialException e) {
                        Log.w(TAG, "sign-out failed", e);
                    }
                });
    }

    private void handle(Credential credential) {
        if (credential instanceof CustomCredential
                && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(credential.getType())) {
            try {
                GoogleIdTokenCredential google = GoogleIdTokenCredential.createFrom(credential.getData());
                send("signed_in", google.getIdToken());
            } catch (Exception e) {
                Log.w(TAG, "bad Google credential", e);
                send("failed", "bad credential");
            }
        } else {
            send("failed", "unexpected credential");
        }
    }

    /** Signals go out on Godot's thread so the game's handlers run safely. */
    private void send(String signal, String value) {
        runOnRenderThread(() -> emitSignal(signal, value));
    }
}
