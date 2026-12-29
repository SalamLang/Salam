package ir.salamlang.host

import android.content.Context
import android.net.wifi.WifiManager

/* Android drops multicast packets unless an app holds this lock. */
object Multicast {
    private var lock: WifiManager.MulticastLock? = null

    @JvmStatic
    @Synchronized
    fun hold(held: Boolean): Boolean {
        return try {
            val own = lock ?: create() ?: return false
            lock = own
            if (held) own.acquire() else if (own.isHeld) own.release()
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    private fun create(): WifiManager.MulticastLock? {
        val context = Host.activity?.applicationContext ?: return null
        val wifi = context.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return null
        return wifi.createMulticastLock("salam")
    }
}
