package ir.salamlang.host

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle

/* A sign-in page in a Custom Tab (or the browser), and the redirect back to the app's own scheme. */
object AuthSession {
    private const val CHANGED = 270
    private const val IDLE = 0
    private const val RUNNING = 1
    private const val DONE = 2
    private const val CANCELLED = 3
    private const val FAILED = 4
    private val blocked =
        setOf(
            "http", "https", "file", "content", "javascript", "data", "about", "intent", "blob", "ftp", "ws", "wss",
            "mailto", "tel", "sms", "android-app", "market",
        )

    private var state = IDLE
    private var result = ""
    private var error = ""
    private var callback: Uri? = null
    private var away = false

    @JvmStatic
    fun supported(): Boolean = Host.activity != null

    private fun same(
        a: Uri,
        b: Uri,
    ): Boolean =
        a.scheme?.lowercase() == b.scheme?.lowercase() &&
            (a.encodedAuthority ?: "").lowercase() == (b.encodedAuthority ?: "").lowercase() &&
            (a.encodedPath ?: "") == (b.encodedPath ?: "")

    private fun set(
        next: Int,
        why: String,
    ) {
        state = next
        error = why
        if (next != RUNNING) callback = null
        Host.nativeDevice(CHANGED)
    }

    @JvmStatic
    fun start(
        url: String,
        back: String,
        ephemeral: Boolean,
    ): Boolean {
        val a = Host.activity ?: return false
        val page = Uri.parse(url)
        if (page.scheme?.lowercase() != "https" || page.host.isNullOrEmpty()) return false
        val cb = Uri.parse(back)
        val scheme = cb.scheme?.lowercase() ?: return false
        if (scheme in blocked) return false
        val own = Intent(Intent.ACTION_VIEW, cb).addCategory(Intent.CATEGORY_BROWSABLE).setPackage(a.packageName)
        if (own.resolveActivity(a.packageManager) == null) return false
        val view = Intent(Intent.ACTION_VIEW, page)
        if (Build.VERSION.SDK_INT >= 18) {
            view.putExtras(Bundle().apply { putBinder("android.support.customtabs.extra.SESSION", null) })
        }
        if (ephemeral) view.putExtra("androidx.browser.customtabs.extra.ENABLE_EPHEMERAL_BROWSING", true)
        synchronized(this) {
            if (state == RUNNING) return false
            state = RUNNING
            result = ""
            error = ""
            callback = cb
            away = false
        }
        a.runOnUiThread {
            try {
                a.startActivity(view.addFlags(Intent.FLAG_ACTIVITY_NO_USER_ACTION))
            } catch (e: ActivityNotFoundException) {
                synchronized(this) { if (state == RUNNING) set(FAILED, "no browser can open the page") }
            } catch (e: SecurityException) {
                synchronized(this) { if (state == RUNNING) set(FAILED, "no browser can open the page") }
            }
        }
        return true
    }

    /* Called by SalamActivity with each link it gets. True when the link ends the sign-in. */
    @JvmStatic
    fun link(uri: Uri): Boolean {
        synchronized(this) {
            val cb = callback ?: return false
            if (state != RUNNING) return false
            if (!same(uri, cb)) {
                /* The app's own scheme with another host or path: end the sign-in, and keep the code away from OnOpenURL. */
                if (!uri.scheme.equals(cb.scheme, ignoreCase = true)) return false
                set(FAILED, "the redirect did not match the callback")
                return true
            }
            result = uri.toString()
            set(DONE, "")
            return true
        }
    }

    @JvmStatic
    fun paused() {
        synchronized(this) { if (state == RUNNING) away = true }
    }

    /* Back in the app with no redirect: the user closed the page. */
    @JvmStatic
    fun resumed() {
        synchronized(this) { if (state == RUNNING && away) set(CANCELLED, "") }
    }

    @JvmStatic
    fun status(): Int = synchronized(this) { state }

    @JvmStatic
    fun result(): String = synchronized(this) { if (state == DONE) result else "" }

    @JvmStatic
    fun error(): String = synchronized(this) { if (state == FAILED) error else "" }

    @JvmStatic
    fun cancel() {
        val a = Host.activity
        synchronized(this) {
            if (state != RUNNING) return
            set(CANCELLED, "")
        }
        a?.runOnUiThread {
            a.startActivity(Intent(a, a.javaClass).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP))
        }
    }
}
