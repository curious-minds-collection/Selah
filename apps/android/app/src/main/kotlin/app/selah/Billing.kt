package app.selah

import android.app.Activity
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams

/**
 * Google Play Billing for the one-time Supporter unlock.
 * Created only when [Monetization.PAYMENTS_ENABLED] is true. The last known entitlement is cached in
 * SharedPreferences so the app stays fully usable offline; billing failures never surface as errors.
 */
class SupporterBilling(context: Context) : PurchasesUpdatedListener {
    private val prefs = context.getSharedPreferences("selah", Context.MODE_PRIVATE)
    private var details: ProductDetails? = null

    var owned by mutableStateOf(prefs.getBoolean(KEY, false))
        private set
    var price by mutableStateOf<String?>(null)
        private set

    private val client: BillingClient = BillingClient.newBuilder(context.applicationContext)
        .setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()

    /** Connects, loads the price, and re-checks ownership. Safe to call repeatedly. */
    fun refresh() {
        if (client.isReady) { load(); return }
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) load()
            }
            override fun onBillingServiceDisconnected() = Unit
        })
    }

    private fun load() {
        val product = QueryProductDetailsParams.Product.newBuilder()
            .setProductId(Monetization.SUPPORTER_PRODUCT_ID)
            .setProductType(BillingClient.ProductType.INAPP).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(product)).build()) { _, list ->
            details = list.firstOrNull()
            price = details?.oneTimePurchaseOfferDetails?.formattedPrice
        }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()) { result, purchases ->
            // Only trust a successful query; an offline failure keeps the cached entitlement.
            if (result.responseCode == BillingClient.BillingResponseCode.OK) apply(purchases)
        }
    }

    fun purchase(activity: Activity) {
        val d = details ?: run { refresh(); return }
        val params = BillingFlowParams.newBuilder().setProductDetailsParamsList(
            listOf(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build())).build()
        client.launchBillingFlow(activity, params)
    }

    /** Play has no separate restore call; re-querying owned purchases is the restore. */
    fun restore() = refresh()

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        if (result.responseCode == BillingClient.BillingResponseCode.OK && purchases != null) apply(purchases)
    }

    private fun apply(purchases: List<Purchase>) {
        val mine = purchases.filter {
            Monetization.SUPPORTER_PRODUCT_ID in it.products && it.purchaseState == Purchase.PurchaseState.PURCHASED
        }
        mine.filterNot { it.isAcknowledged }.forEach {
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(it.purchaseToken).build()) { }
        }
        owned = mine.isNotEmpty()
        prefs.edit().putBoolean(KEY, owned).apply()
    }

    private companion object { const val KEY = "supporterOwned" }
}
