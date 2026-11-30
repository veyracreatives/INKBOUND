package com.veyra.inkbound.billing;

import android.app.Activity;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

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
import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Google Play Billing for INKBOUND: the VIP subscription and the paid looks.
 *
 * Signals:
 *   connected(ok: bool)
 *   products(json: String)              [{"id", "price", "type"}] with Play's local prices
 *   purchased(product_id, token)        a purchase went through (already acknowledged)
 *   owned(type: String, json: String)   what the player owns now ("inapp" or "subs"):
 *                                       [{"id", "token"}], tokens let a server verify them
 *   failed(reason: String)              "cancelled", "pending", "unavailable" or a message
 */
public class InkBilling extends GodotPlugin implements PurchasesUpdatedListener {
    private static final String TAG = "InkBilling";

    private BillingClient client;
    private final Map<String, ProductDetails> details = new HashMap<>();
    private final List<String> inappIds = new ArrayList<>();
    private final List<String> subsIds = new ArrayList<>();

    public InkBilling(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "InkBilling";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("connected", Boolean.class));
        s.add(new SignalInfo("products", String.class));
        s.add(new SignalInfo("purchased", String.class, String.class));
        s.add(new SignalInfo("owned", String.class, String.class));
        s.add(new SignalInfo("failed", String.class));
        return s;
    }

    /** Connects to Google Play, loads prices for these products and what the player owns. */
    @UsedByGodot
    public void start(String inappCsv, String subsCsv) {
        inappIds.clear();
        subsIds.clear();
        for (String id : inappCsv.split(",")) if (!id.isEmpty()) inappIds.add(id);
        for (String id : subsCsv.split(",")) if (!id.isEmpty()) subsIds.add(id);
        Activity activity = getActivity();
        if (activity == null) {
            send("connected", false);
            return;
        }
        if (client == null) {
            client = BillingClient.newBuilder(activity)
                    .setListener(this)
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection()
                    .build();
        }
        if (client.isReady()) {
            loadAll();
            return;
        }
        client.startConnection(new BillingClientStateListener() {
            @Override
            public void onBillingSetupFinished(@NonNull BillingResult result) {
                boolean ok = result.getResponseCode() == BillingClient.BillingResponseCode.OK;
                if (!ok) Log.w(TAG, "setup failed: " + result.getDebugMessage());
                send("connected", ok);
                if (ok) loadAll();
            }

            @Override
            public void onBillingServiceDisconnected() {
                Log.w(TAG, "billing service disconnected");
            }
        });
    }

    /** Re-checks what the player owns (e.g. after coming back to the game). */
    @UsedByGodot
    public void refresh() {
        if (client != null && client.isReady()) queryOwned();
    }

    /** Opens Google Play's purchase sheet for a product. */
    @UsedByGodot
    public void buy(String productId) {
        Activity activity = getActivity();
        ProductDetails pd = details.get(productId);
        if (activity == null || client == null || !client.isReady() || pd == null) {
            send("failed", "unavailable");
            return;
        }
        BillingFlowParams.ProductDetailsParams.Builder p = BillingFlowParams.ProductDetailsParams.newBuilder()
                .setProductDetails(pd);
        if (BillingClient.ProductType.SUBS.equals(pd.getProductType())) {
            List<ProductDetails.SubscriptionOfferDetails> offers = pd.getSubscriptionOfferDetails();
            if (offers == null || offers.isEmpty()) {
                send("failed", "unavailable");
                return;
            }
            p.setOfferToken(offers.get(0).getOfferToken());
        }
        List<BillingFlowParams.ProductDetailsParams> list = new ArrayList<>();
        list.add(p.build());
        BillingFlowParams flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(list).build();
        activity.runOnUiThread(() -> {
            BillingResult r = client.launchBillingFlow(activity, flow);
            if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                send("failed", reason(r));
            }
        });
    }

    @Override
    public void onPurchasesUpdated(@NonNull BillingResult result, @Nullable List<Purchase> purchases) {
        int code = result.getResponseCode();
        if (code == BillingClient.BillingResponseCode.OK && purchases != null) {
            for (Purchase p : purchases) handle(p, true);
        } else if (code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
            queryOwned();
        } else {
            send("failed", reason(result));
        }
    }

    private void loadAll() {
        queryProducts();
        queryOwned();
    }

    private void queryProducts() {
        // Play wants one product type per query.
        queryGroup(inappIds, BillingClient.ProductType.INAPP);
        queryGroup(subsIds, BillingClient.ProductType.SUBS);
    }

    private void queryGroup(List<String> ids, String type) {
        if (ids.isEmpty()) return;
        List<QueryProductDetailsParams.Product> group = new ArrayList<>();
        for (String id : ids) {
            group.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(type).build());
        }
        QueryProductDetailsParams params = QueryProductDetailsParams.newBuilder().setProductList(group).build();
        client.queryProductDetailsAsync(params, (r, res) -> {
            if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                Log.w(TAG, "product query failed: " + r.getDebugMessage());
                return;
            }
            JSONArray out = new JSONArray();
            for (ProductDetails pd : res.getProductDetailsList()) {
                details.put(pd.getProductId(), pd);
                try {
                    JSONObject o = new JSONObject();
                    o.put("id", pd.getProductId());
                    o.put("type", pd.getProductType());
                    o.put("price", price(pd));
                    out.put(o);
                } catch (Exception e) {
                    Log.w(TAG, "bad product", e);
                }
            }
            send("products", out.toString());
        });
    }

    private void queryOwned() {
        for (String type : new String[]{BillingClient.ProductType.INAPP, BillingClient.ProductType.SUBS}) {
            client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build(), (r, list) -> {
                if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) return;
                JSONArray out = new JSONArray();
                for (Purchase p : list) {
                    if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) continue;
                    handle(p, false);
                    for (String id : p.getProducts()) {
                        try {
                            JSONObject o = new JSONObject();
                            o.put("id", id);
                            o.put("token", p.getPurchaseToken());
                            out.put(o);
                        } catch (Exception e) {
                            Log.w(TAG, "bad purchase", e);
                        }
                    }
                }
                send2("owned", type, out.toString());
            });
        }
    }

    /** Acknowledges a purchase (Play refunds unacknowledged ones after 3 days) and reports it. */
    private void handle(Purchase p, boolean announce) {
        if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) {
            if (announce) send("failed", "pending");
            return;
        }
        if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) return;
        if (!p.isAcknowledged()) {
            AcknowledgePurchaseParams ack = AcknowledgePurchaseParams.newBuilder()
                    .setPurchaseToken(p.getPurchaseToken()).build();
            client.acknowledgePurchase(ack, r -> {
                if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                    Log.w(TAG, "acknowledge failed: " + r.getDebugMessage());
                }
            });
        }
        if (announce) {
            for (String id : p.getProducts()) send2("purchased", id, p.getPurchaseToken());
        }
    }

    private static String price(ProductDetails pd) {
        if (BillingClient.ProductType.SUBS.equals(pd.getProductType())) {
            List<ProductDetails.SubscriptionOfferDetails> offers = pd.getSubscriptionOfferDetails();
            if (offers != null && !offers.isEmpty()) {
                List<ProductDetails.PricingPhase> phases = offers.get(0).getPricingPhases().getPricingPhaseList();
                if (!phases.isEmpty()) return phases.get(phases.size() - 1).getFormattedPrice();
            }
            return "";
        }
        ProductDetails.OneTimePurchaseOfferDetails one = pd.getOneTimePurchaseOfferDetails();
        return one != null ? one.getFormattedPrice() : "";
    }

    private static String reason(BillingResult r) {
        switch (r.getResponseCode()) {
            case BillingClient.BillingResponseCode.USER_CANCELED:
                return "cancelled";
            case BillingClient.BillingResponseCode.ITEM_UNAVAILABLE:
            case BillingClient.BillingResponseCode.FEATURE_NOT_SUPPORTED:
            case BillingClient.BillingResponseCode.BILLING_UNAVAILABLE:
                return "unavailable";
            case BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE:
            case BillingClient.BillingResponseCode.NETWORK_ERROR:
                return "offline";
            default:
                return String.valueOf(r.getDebugMessage());
        }
    }

    private void send(String signal, Object value) {
        runOnRenderThread(() -> emitSignal(signal, value));
    }

    private void send2(String signal, String a, String b) {
        runOnRenderThread(() -> emitSignal(signal, a, b));
    }
}
