package com.godot.game;

import android.os.Bundle;
import android.util.Log;

import com.google.firebase.analytics.FirebaseAnalytics;

import org.godotengine.godot.Dictionary;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Firebase Analytics for scripts/cloud.gd (singleton "SheruAnalytics"). */
public class SheruAnalytics extends GodotPlugin {
	public SheruAnalytics(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "SheruAnalytics";
	}

	private FirebaseAnalytics fa() {
		return getActivity() == null ? null : FirebaseAnalytics.getInstance(getActivity());
	}

	@UsedByGodot
	public void logEvent(String name, Dictionary params) {
		FirebaseAnalytics f = fa();
		if (f == null) {
			return;
		}
		Bundle b = new Bundle();
		for (String k : params.keySet()) {
			Object v = params.get(k);
			if (v instanceof Integer || v instanceof Long) {
				b.putLong(k, ((Number) v).longValue());
			} else if (v instanceof Float || v instanceof Double) {
				b.putDouble(k, ((Number) v).doubleValue());
			} else if (v != null) {
				b.putString(k, v.toString());
			}
		}
		f.logEvent(name, b);
	}

	@UsedByGodot
	public void setScreen(String name) {
		FirebaseAnalytics f = fa();
		if (f == null) {
			return;
		}
		Bundle b = new Bundle();
		b.putString(FirebaseAnalytics.Param.SCREEN_NAME, name);
		b.putString(FirebaseAnalytics.Param.SCREEN_CLASS, "Godot");
		f.logEvent(FirebaseAnalytics.Event.SCREEN_VIEW, b);
	}

	@UsedByGodot
	public void setUserProperty(String key, String value) {
		FirebaseAnalytics f = fa();
		if (f != null) {
			f.setUserProperty(key, value);
		}
	}
}
