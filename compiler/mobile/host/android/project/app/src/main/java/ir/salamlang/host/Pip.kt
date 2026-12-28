package ir.salamlang.host

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.os.Build
import android.util.Rational

object Pip {
    private const val CHANGED = 330
    private const val WIDEST = 2.39

    @Volatile
    private var onLeave: Rational? = null

    @JvmStatic
    fun run(op: Int, width: Int, height: Int): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        if (!a.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) return false
        when (op) {
            1 -> {
                val shape = shape(width, height)
                a.runOnUiThread { enter(a, shape) }
            }
            2 -> return floating(a)
            3 -> onLeave = shape(width, height)
            4 -> onLeave = null
        }
        return true
    }

    // A floating app is paused but still on screen.
    fun floating(a: Activity?): Boolean =
        a != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && a.isInPictureInPictureMode

    fun inSight(): Boolean = Host.resumed || floating(Host.activity)

    private fun shape(width: Int, height: Int): Rational {
        val ratio = width.toDouble() / height
        return when {
            ratio > WIDEST -> Rational(239, 100)
            ratio < 1 / WIDEST -> Rational(100, 239)
            else -> Rational(width, height)
        }
    }

    private fun enter(a: Activity, shape: Rational) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            a.enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(shape).build())
        } catch (e: IllegalStateException) {
            /* refused by the system, or the manifest does not allow it */
        } catch (e: IllegalArgumentException) {
            /* a shape this device does not take */
        }
    }

    fun leaving(a: Activity) {
        onLeave?.let { enter(a, it) }
    }

    fun changed() {
        Host.nativeDevice(CHANGED)
    }
}
