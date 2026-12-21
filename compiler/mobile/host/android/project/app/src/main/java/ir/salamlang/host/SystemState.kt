package ir.salamlang.host

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build

object SystemState {
    private fun text(value: String): String = value.map { if (it.code < 32) ' ' else it }.joinToString("")

    private fun power(a: Activity): String {
        val i = a.applicationContext.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return "0,-1,0,0"
        val plugged = i.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1)
        val level = i.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = i.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        val present = i.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true)
        val percent = if (present && level >= 0 && scale > 0) level * 100 / scale else -1
        val source = if (plugged > 0) 1 else if (plugged == 0) 2 else 0
        val charging = i.getIntExtra(BatteryManager.EXTRA_STATUS, -1) == BatteryManager.BATTERY_STATUS_CHARGING
        var saver = false
        if (Build.VERSION.SDK_INT >= 21) {
            saver = (a.getSystemService(Context.POWER_SERVICE) as? android.os.PowerManager)?.isPowerSaveMode == true
        }
        return "$source,$percent,${if (charging) 1 else 0},${if (saver) 1 else 0}"
    }

    private fun heat(a: Activity): String {
        if (Build.VERSION.SDK_INT < 29) return "-1"
        val pm = a.getSystemService(Context.POWER_SERVICE) as? android.os.PowerManager ?: return "-1"
        return pm.currentThermalStatus.toString()
    }

    @Suppress("DEPRECATION")
    private fun displays(a: Activity): String {
        val all = if (Build.VERSION.SDK_INT >= 17) {
            (a.getSystemService(Context.DISPLAY_SERVICE) as? android.hardware.display.DisplayManager)?.displays
        } else {
            arrayOf(a.windowManager.defaultDisplay)
        } ?: return ""
        return all.joinToString("\u001e") { d ->
            val size = android.graphics.Point()
            if (Build.VERSION.SDK_INT >= 17) d.getRealSize(size) else d.getSize(size)
            val name = if (Build.VERSION.SDK_INT >= 17) text(d.name) else "screen"
            "${d.displayId}\u001f$name\u001f${size.x}\u001f${size.y}\u001f${if (d.displayId == 0) 1 else 0}"
        }
    }

    private fun locked(a: Activity): String {
        if (Build.VERSION.SDK_INT < 16) return "-1"
        val km = a.getSystemService(Context.KEYGUARD_SERVICE) as? android.app.KeyguardManager ?: return "-1"
        return if (km.isKeyguardLocked) "1" else "0"
    }

    private fun memory(a: Activity): String {
        val am = a.getSystemService(Context.ACTIVITY_SERVICE) as? android.app.ActivityManager ?: return "0"
        val info = android.app.ActivityManager.MemoryInfo()
        am.getMemoryInfo(info)
        return if (info.lowMemory) "3" else if (info.availMem / 2 < info.threshold) "2" else "1"
    }

    @Suppress("DEPRECATION")
    private fun network(a: Activity): String {
        val cm = a.getSystemService(Context.CONNECTIVITY_SERVICE) as? android.net.ConnectivityManager ?: return "-1"
        return if (cm.activeNetworkInfo?.isConnected == true) "1" else "0"
    }

    private fun locale(): String {
        val l = java.util.Locale.getDefault()
        return text(if (Build.VERSION.SDK_INT >= 21) l.toLanguageTag() else l.toString())
    }

    private fun line(out: StringBuilder, key: Char, value: () -> String) {
        try {
            val v = value()
            out.append(key).append('=').append(v).append('\n')
        } catch (e: Exception) {
            android.util.Log.w("salam", "system state $key: $e")
        }
    }

    @JvmStatic
    fun read(): String {
        val a = Host.activity ?: return ""
        val out = StringBuilder()
        line(out, 'p') { power(a) }
        line(out, 't') { heat(a) }
        line(out, 'd') { displays(a) }
        line(out, 'k') { locked(a) }
        line(out, 'm') { memory(a) }
        line(out, 'n') { network(a) }
        line(out, 'l') { locale() }
        line(out, 'z') { text(java.util.TimeZone.getDefault().id) }
        line(out, 'c') { (System.currentTimeMillis() - android.os.SystemClock.elapsedRealtime()).toString() }
        return out.toString()
    }
}
