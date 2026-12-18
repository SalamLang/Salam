package ir.salamlang.host

import android.app.Activity
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator

object Haptic {
    private fun vibrator(a: Activity): Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            (a.getSystemService(android.content.Context.VIBRATOR_MANAGER_SERVICE) as? android.os.VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            a.getSystemService(android.content.Context.VIBRATOR_SERVICE) as? Vibrator
        }

    private val primitives = intArrayOf(
        VibrationEffect.Composition.PRIMITIVE_CLICK,
        VibrationEffect.Composition.PRIMITIVE_TICK,
        VibrationEffect.Composition.PRIMITIVE_THUD
    )

    @Volatile
    private var looping = false
    private var lifecycle: android.app.Application.ActivityLifecycleCallbacks? = null

    // A looped pattern must not go on buzzing after the app leaves the screen.
    private fun follow(a: Activity) {
        if (lifecycle != null) return
        val cb = object : android.app.Application.ActivityLifecycleCallbacks {
            override fun onActivityPaused(activity: Activity) {
                if (looping) stop()
            }

            override fun onActivityCreated(activity: Activity, state: android.os.Bundle?) {
            }

            override fun onActivityStarted(activity: Activity) {
            }

            override fun onActivityResumed(activity: Activity) {
            }

            override fun onActivityStopped(activity: Activity) {
            }

            override fun onActivitySaveInstanceState(activity: Activity, state: android.os.Bundle) {
            }

            override fun onActivityDestroyed(activity: Activity) {
            }
        }
        a.application.registerActivityLifecycleCallbacks(cb)
        lifecycle = cb
    }

    private fun rich(v: Vibrator): Boolean = Build.VERSION.SDK_INT >= 30 && v.areAllPrimitivesSupported(*primitives)

    // 1: can vibrate, 2: amplitude control, 4: composition primitives
    @JvmStatic
    fun caps(): Int {
        val a = Host.activity ?: return 0
        val v = vibrator(a) ?: return 0
        if (!v.hasVibrator()) return 0
        var c = 1
        if (Build.VERSION.SDK_INT >= 26 && v.hasAmplitudeControl()) c = c or 2
        if (rich(v)) c = c or 4
        return c
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun play(values: DoubleArray, looped: Boolean): Boolean {
        val a = Host.activity ?: return false
        val v = vibrator(a) ?: return false
        if (!v.hasVibrator() || values.size < 3) return false
        val n = values.size / 3
        val times = ArrayList<Long>()
        val levels = ArrayList<Int>()
        for (i in 0 until n) {
            val ms = values[i * 3].toLong()
            if (ms <= 0) continue
            val level = Math.round(values[i * 3 + 1].coerceIn(0.0, 1.0) * 255).toInt()
            if (levels.isNotEmpty() && (levels[levels.size - 1] == level)) {
                times[times.size - 1] = times[times.size - 1] + ms
            } else {
                times.add(ms)
                levels.add(level)
            }
        }
        if (times.isEmpty() || levels.all { it == 0 }) return false
        if (looped && !Host.resumed) return false
        return try {
            v.cancel()
            looping = looped
            if (looped) follow(a)
            if (Build.VERSION.SDK_INT >= 26) {
                val amp = if (v.hasAmplitudeControl()) levels.toIntArray() else levels.map { if (it > 0) 255 else 0 }.toIntArray()
                v.vibrate(VibrationEffect.createWaveform(times.toLongArray(), amp, if (looped) 0 else -1))
            } else {
                val pattern = ArrayList<Long>()
                var on = false
                pattern.add(0L)
                for (i in times.indices) {
                    val now = levels[i] > 0
                    if (now == on) {
                        pattern[pattern.size - 1] = pattern[pattern.size - 1] + times[i]
                    } else {
                        pattern.add(times[i])
                        on = now
                    }
                }
                v.vibrate(pattern.toLongArray(), if (looped) 0 else -1)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    @JvmStatic
    fun stop(): Boolean {
        val a = Host.activity ?: return false
        val v = vibrator(a) ?: return false
        looping = false
        v.cancel()
        return v.hasVibrator()
    }

    private fun compose(v: Vibrator, kind: Int): VibrationEffect? {
        if (!rich(v)) return null
        val c = VibrationEffect.startComposition()
        when (kind) {
            0 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK)
            1 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK).addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1f, 80)
            2 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD)
            3 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.6f)
            4 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.6f).addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1f, 100)
            5 -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.7f).addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 1f, 120)
            else -> c.addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD).addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 1f, 80).addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 1f, 80)
        }
        return c.compose()
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun effect(kind: Int): Boolean {
        val a = Host.activity ?: return false
        val v = vibrator(a) ?: return false
        if (!v.hasVibrator()) return false
        return try {
            val composed = compose(v, kind)
            when {
                composed != null -> v.vibrate(composed)
                Build.VERSION.SDK_INT >= 29 && kind <= 3 -> v.vibrate(
                    VibrationEffect.createPredefined(
                        when (kind) {
                            0 -> VibrationEffect.EFFECT_CLICK
                            1 -> VibrationEffect.EFFECT_DOUBLE_CLICK
                            2 -> VibrationEffect.EFFECT_HEAVY_CLICK
                            else -> VibrationEffect.EFFECT_TICK
                        }
                    )
                )
                else -> {
                    val pattern = when (kind) {
                        0 -> longArrayOf(0, 15)
                        1 -> longArrayOf(0, 15, 80, 15)
                        2 -> longArrayOf(0, 40)
                        3 -> longArrayOf(0, 8)
                        4 -> longArrayOf(0, 15, 100, 25)
                        5 -> longArrayOf(0, 30, 120, 15)
                        else -> longArrayOf(0, 40, 80, 40, 80, 40)
                    }
                    if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createWaveform(pattern, -1)) else v.vibrate(pattern, -1)
                }
            }
            true
        } catch (e: Exception) {
            false
        }
    }
}
