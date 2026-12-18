package com.ma.toolix

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.Uri
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.TelephonyManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address

/**
 * Reads the device's connections for Network info. Everything except the
 * Wi-Fi name works without a runtime permission. The name needs precise
 * location, which is asked for only when the user taps for it.
 */
internal class NetworkInfo(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val context: Context = activity.applicationContext
    private val connectivity = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private val methods = MethodChannel(messenger, "com.ma.toolix/network")
    private val events = EventChannel(messenger, "com.ma.toolix/network/changes")
    private var watcher: ConnectivityManager.NetworkCallback? = null
    private var asking: MethodChannel.Result? = null

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        onCancel(null)
        asking?.error("cancelled", null, null)
        asking = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "snapshot" -> result.success(snapshot())
            "wifiName" -> wifiName(call.argument<Boolean>("ask") == true, result)
            "openSettings" -> {
                activity.startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", context.packageName, null),
                    ),
                )
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // Changes to the default network, its signal included, are forwarded on
    // the main thread. Dart reads a new snapshot after a short pause.
    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        onCancel(null)
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) = changed()
            override fun onLost(network: Network) = changed()
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = changed()
            override fun onLinkPropertiesChanged(network: Network, link: LinkProperties) = changed()
            private fun changed() {
                main.post { sink.success(null) }
            }
        }
        connectivity.registerDefaultNetworkCallback(callback)
        watcher = callback
    }

    override fun onCancel(arguments: Any?) {
        watcher?.let { runCatching { connectivity.unregisterNetworkCallback(it) } }
        watcher = null
    }

    @Suppress("DEPRECATION")
    private fun snapshot(): Map<String, Any?> {
        val active = connectivity.activeNetwork
        val activeCaps = active?.let { connectivity.getNetworkCapabilities(it) }
        var wifi: Map<String, Any?>? = null
        var cellularLink: LinkProperties? = null
        for (network in connectivity.allNetworks) {
            val caps = connectivity.getNetworkCapabilities(network) ?: continue
            val link = connectivity.getLinkProperties(network) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
            when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) && wifi == null ->
                    wifi = wifiDetails(caps, link)
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) && cellularLink == null ->
                    cellularLink = link
            }
        }
        val activeLink = active?.let { connectivity.getLinkProperties(it) }
        return mapOf(
            "transports" to transports(activeCaps),
            "interface" to activeLink?.interfaceName,
            "online" to activeCaps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
            "metered" to activeCaps?.let {
                !it.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            },
            "lowData" to (connectivity.restrictBackgroundStatus ==
                ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED),
            "wifi" to wifi,
            "cellular" to cellular(cellularLink),
        )
    }

    private fun transports(caps: NetworkCapabilities?): List<String> {
        if (caps == null) return emptyList()
        return listOf(
            NetworkCapabilities.TRANSPORT_WIFI to "wifi",
            NetworkCapabilities.TRANSPORT_CELLULAR to "cellular",
            NetworkCapabilities.TRANSPORT_ETHERNET to "ethernet",
            NetworkCapabilities.TRANSPORT_VPN to "vpn",
            NetworkCapabilities.TRANSPORT_BLUETOOTH to "bluetooth",
        ).filter { caps.hasTransport(it.first) }.map { it.second }
    }

    @Suppress("DEPRECATION")
    private fun wifiDetails(caps: NetworkCapabilities, link: LinkProperties): Map<String, Any?> {
        // Location-sensitive fields stay redacted here, so this never needs
        // a permission. The name is read separately.
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            caps.transportInfo as? WifiInfo
        } else {
            context.getSystemService(WifiManager::class.java)?.connectionInfo
        }
        return mapOf(
            "interface" to link.interfaceName,
            "gateway" to gateway(link),
            "dns" to link.dnsServers.mapNotNull { it.hostAddress },
            "rssi" to info?.rssi?.takeIf { it > -127 && it < 0 },
            "frequency" to info?.frequency?.takeIf { it > 0 },
            "linkSpeed" to info?.linkSpeed?.takeIf { it > 0 },
            "standard" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                info?.wifiStandard?.takeIf { it > 0 }
            } else {
                null
            },
        )
    }

    private fun gateway(link: LinkProperties): String? = link.routes
        .filter { it.isDefaultRoute && it.gateway != null && !it.gateway!!.isAnyLocalAddress }
        .sortedBy { if (it.gateway is Inet4Address) 0 else 1 }
        .firstNotNullOfOrNull { it.gateway?.hostAddress }

    @Suppress("DEPRECATION")
    private fun cellular(link: LinkProperties?): Map<String, Any?>? {
        val phone = context.getSystemService(TelephonyManager::class.java) ?: return null
        if (!context.packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)) return null
        val sim = phone.simState == TelephonyManager.SIM_STATE_READY
        // Android 13 grants the basic phone state at install. Android 11 and
        // 12 would need the Phone permission, which Toolix does not ask for.
        val radio = runCatching {
            when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> phone.dataNetworkType
                Build.VERSION.SDK_INT < Build.VERSION_CODES.R -> phone.networkType
                else -> null
            }
        }.getOrNull()?.takeIf { it != TelephonyManager.NETWORK_TYPE_UNKNOWN }
        return mapOf(
            "sim" to sim,
            "carrier" to phone.networkOperatorName.takeIf { sim && it.isNotBlank() },
            "dataEnabled" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && sim) {
                runCatching { phone.isDataEnabled }.getOrNull()
            } else {
                null
            },
            "radio" to radio?.let { "android:$it" },
            "signal" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && sim) {
                runCatching { phone.signalStrength?.level }.getOrNull()
            } else {
                null
            },
            "roaming" to if (sim) runCatching { phone.isNetworkRoaming }.getOrNull() else null,
            "interface" to link?.interfaceName,
            "gateway" to link?.let { gateway(it) },
        )
    }

    // Wi-Fi name

    private fun hasPreciseLocation() =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun wifiName(ask: Boolean, result: MethodChannel.Result) {
        if (hasPreciseLocation()) return readName(result)
        if (!ask) return result.error("denied", null, null)
        if (asking != null) return result.error("busy", null, null)
        asking = result
        activity.requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            REQUEST,
        )
    }

    /** Forwarded from the activity. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        val result = asking ?: return true
        asking = null
        when {
            hasPreciseLocation() -> readName(result)
            context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED -> result.error("imprecise", null, null)
            // After a second refusal Android stops showing the dialog.
            !activity.shouldShowRequestPermissionRationale(
                Manifest.permission.ACCESS_FINE_LOCATION,
            ) -> result.error("blocked", null, null)
            else -> result.error("denied", null, null)
        }
        return true
    }

    @Suppress("DEPRECATION")
    private fun readName(result: MethodChannel.Result) {
        val location = context.getSystemService(LocationManager::class.java)
        val locationOn = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            location?.isLocationEnabled == true
        } else {
            location?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true ||
                location?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true
        }
        if (!locationOn) return result.error("locationOff", null, null)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            val wifi = context.getSystemService(WifiManager::class.java)
            return finishName(wifi?.connectionInfo, result)
        }
        readNameWithCallback(result)
    }

    /** Android 12 hides the name unless a callback asks for it. */
    @android.annotation.TargetApi(Build.VERSION_CODES.S)
    private fun readNameWithCallback(result: MethodChannel.Result) {
        var done = false
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .build()
        lateinit var callback: ConnectivityManager.NetworkCallback
        fun finish(info: WifiInfo?) {
            main.post {
                if (done) return@post
                done = true
                runCatching { connectivity.unregisterNetworkCallback(callback) }
                finishName(info, result)
            }
        }
        callback = object : ConnectivityManager.NetworkCallback(
            ConnectivityManager.NetworkCallback.FLAG_INCLUDE_LOCATION_INFO,
        ) {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                finish(caps.transportInfo as? WifiInfo)
            }
        }
        connectivity.registerNetworkCallback(request, callback)
        // Without Wi-Fi the callback never fires.
        main.postDelayed({ finish(null) }, 2000)
    }

    private fun finishName(info: WifiInfo?, result: MethodChannel.Result) {
        val name = info?.ssid
            ?.takeIf { it != WifiManager.UNKNOWN_SSID && it.isNotBlank() }
            ?.removeSurrounding("\"")
        if (name == null) result.error("unavailable", null, null) else result.success(name)
    }

    companion object {
        private const val REQUEST = 4217
    }
}
