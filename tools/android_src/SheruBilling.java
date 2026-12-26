package com.godot.game;

import android.app.Activity;
import android.util.Log;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** One-time Google Play products for scripts/shop.gd (singleton "SheruBilling"). Google Play's own sheet takes the payment. */
public class SheruBilling extends GodotPlugin implements PurchasesUpdatedListener {
	private BillingClient client;
	private final Map<String, ProductDetails> products = new HashMap<>();
	private String[] ids = {};

	public SheruBilling(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "SheruBilling";
	}

	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> s = new HashSet<>();
		s.add(new SignalInfo("product", String.class, String.class));
		s.add(new SignalInfo("purchased", String.class));
		s.add(new SignalInfo("failed", String.class));
		return s;
	}

	@UsedByGodot
	public void start(String[] productIds) {
		Activity a = getActivity();
		if (a == null || client != null) {
			return;
		}
		ids = productIds;
		client = BillingClient.newBuilder(a).setListener(this).enableAutoServiceReconnection()
				.enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()).build();
		client.startConnection(new BillingClientStateListener() {
			@Override
			public void onBillingSetupFinished(BillingResult r) {
				if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
					Log.w("SheruBilling", "setup " + r.getResponseCode());
					return;
				}
				query();
				restore();
			}

			@Override
			public void onBillingServiceDisconnected() {
			}
		});
	}

	private void query() {
		List<QueryProductDetailsParams.Product> l = new ArrayList<>();
		for (String id : ids) {
			l.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id)
					.setProductType(BillingClient.ProductType.INAPP).build());
		}
		client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(l).build(), (r, res) -> {
			for (ProductDetails d : res.getProductDetailsList()) {
				products.put(d.getProductId(), d);
				ProductDetails.OneTimePurchaseOfferDetails o = d.getOneTimePurchaseOfferDetails();
				emitSignal("product", d.getProductId(), o == null ? "" : o.getFormattedPrice());
			}
		});
	}

	/** Purchases already paid for (new phone, reinstall, app closed mid-purchase). */
	private void restore() {
		client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(),
				(r, list) -> {
					for (Purchase p : list) {
						handle(p);
					}
				});
	}

	@UsedByGodot
	public void buy(String id) {
		Activity a = getActivity();
		ProductDetails d = products.get(id);
		if (a == null || client == null || d == null) {
			emitSignal("failed", "Google Play is not ready");
			return;
		}
		a.runOnUiThread(() -> client.launchBillingFlow(a, BillingFlowParams.newBuilder().setProductDetailsParamsList(
				Collections.singletonList(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build())).build()));
	}

	@Override
	public void onPurchasesUpdated(BillingResult r, List<Purchase> list) {
		int code = r.getResponseCode();
		if (code == BillingClient.BillingResponseCode.OK && list != null) {
			for (Purchase p : list) {
				handle(p);
			}
		} else if (code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
			restore();
		} else {
			emitSignal("failed", code == BillingClient.BillingResponseCode.USER_CANCELED ? "" : "code " + code);
		}
	}

	private void handle(Purchase p) {
		if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) {
			return;   // pending (cash / slow UPI): comes back through the listener or restore()
		}
		for (String id : p.getProducts()) {
			emitSignal("purchased", id);
		}
		if (!p.isAcknowledged()) {   // not acknowledged in 3 days = Google refunds it
			client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.getPurchaseToken()).build(), r -> {
			});
		}
	}
}
