package com.godot.game;

import android.app.Activity;
import android.os.CancellationSignal;
import android.util.Log;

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

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

/** "Sign in with Google" for scripts/account.gd (singleton "SheruLogin"). Gives Godot a Google ID token, nothing else. */
public class SheruLogin extends GodotPlugin {
	public SheruLogin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "SheruLogin";
	}

	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> s = new HashSet<>();
		s.add(new SignalInfo("token", String.class));
		s.add(new SignalInfo("failed", String.class));   // "" = the player closed the sheet
		return s;
	}

	/** webClientId: the Firebase project's OAuth *web* client. */
	@UsedByGodot
	public void signIn(String webClientId) {
		Activity a = getActivity();
		if (a == null) {
			emitSignal("failed", "no activity");
			return;
		}
		a.runOnUiThread(() -> {
			GetCredentialRequest req = new GetCredentialRequest.Builder()
					.addCredentialOption(new GetSignInWithGoogleOption.Builder(webClientId).build())
					.build();
			CredentialManager.create(a).getCredentialAsync(a, req, new CancellationSignal(), a.getMainExecutor(),
					new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
						@Override
						public void onResult(GetCredentialResponse r) {
							Credential c = r.getCredential();
							if (c instanceof CustomCredential
									&& GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(c.getType())) {
								emitSignal("token", GoogleIdTokenCredential.createFrom(c.getData()).getIdToken());
							} else {
								emitSignal("failed", "not a Google account");
							}
						}

						@Override
						public void onError(GetCredentialException e) {
							Log.w("SheruLogin", "sign-in failed: " + e.getType());
							emitSignal("failed", e instanceof GetCredentialCancellationException ? "" : e.getType());
						}
					});
		});
	}

	@UsedByGodot
	public void signOut() {
		Activity a = getActivity();
		if (a == null) {
			return;
		}
		a.runOnUiThread(() -> CredentialManager.create(a).clearCredentialStateAsync(new ClearCredentialStateRequest(),
				new CancellationSignal(), a.getMainExecutor(), new CredentialManagerCallback<Void, ClearCredentialException>() {
					@Override
					public void onResult(Void v) {
					}

					@Override
					public void onError(ClearCredentialException e) {
					}
				}));
	}
}
