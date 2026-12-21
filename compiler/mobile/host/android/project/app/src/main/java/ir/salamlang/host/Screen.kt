package ir.salamlang.host

import android.view.WindowManager

object Screen {
    @JvmStatic
    fun protect(enabled: Boolean): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread {
            if (enabled) {
                a.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                a.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
        return true
    }
}
