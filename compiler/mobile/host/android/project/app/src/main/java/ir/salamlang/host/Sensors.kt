package ir.salamlang.host

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager

object Sensors : SensorEventListener {
    @JvmStatic external fun nativeReading(kind: Int, x: Double, y: Double, z: Double, w: Double, accuracy: Int, time: Double)

    @JvmStatic external fun nativeFlush()

    @JvmStatic external fun nativeStopped(kind: Int)

    private val types = intArrayOf(
        Sensor.TYPE_ACCELEROMETER,
        Sensor.TYPE_GYROSCOPE,
        Sensor.TYPE_MAGNETIC_FIELD,
        Sensor.TYPE_GRAVITY,
        Sensor.TYPE_LINEAR_ACCELERATION,
        Sensor.TYPE_ROTATION_VECTOR,
        Sensor.TYPE_PRESSURE,
        Sensor.TYPE_LIGHT,
        Sensor.TYPE_PROXIMITY,
        Sensor.TYPE_STEP_COUNTER,
    )
    private const val STEPS = 9
    private const val STEP_PERMISSION = "android.permission.ACTIVITY_RECOGNITION"
    private const val STEP_REQUEST = 7311

    private val rates = IntArray(types.size)
    private val registered = BooleanArray(types.size)
    private var stepBase = -1.0
    private var altitudeBase = Double.NaN
    private var paused = false
    private var watching = false
    private var flushing = false
    private var asking = false
    private val main = android.os.Handler(android.os.Looper.getMainLooper())

    private fun manager(a: Activity): SensorManager? = a.getSystemService(android.content.Context.SENSOR_SERVICE) as? SensorManager

    private fun stepsAllowed(a: Activity): Boolean =
        android.os.Build.VERSION.SDK_INT < 29 || a.checkSelfPermission(STEP_PERMISSION) == android.content.pm.PackageManager.PERMISSION_GRANTED

    private fun periodUs(a: Activity, hz: Int): Int {
        var rate = hz
        if (rate > 200 && android.os.Build.VERSION.SDK_INT >= 31 &&
            a.checkSelfPermission("android.permission.HIGH_SAMPLING_RATE_SENSORS") != android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            rate = 200
        }
        return 1000000 / rate.coerceIn(1, 1000)
    }

    @Synchronized
    private fun register(a: Activity, kind: Int): Boolean {
        if (registered[kind]) return true
        if (kind == STEPS && !stepsAllowed(a)) return false
        val sm = manager(a) ?: return false
        val sensor = sm.getDefaultSensor(types[kind]) ?: return false
        registered[kind] = try {
            sm.registerListener(this, sensor, periodUs(a, rates[kind]))
        } catch (e: Exception) {
            false
        }
        return registered[kind]
    }

    @Synchronized
    private fun unregister(a: Activity, kind: Int) {
        if (!registered[kind]) return
        registered[kind] = false
        val sm = manager(a) ?: return
        val sensor = sm.getDefaultSensor(types[kind]) ?: return
        sm.unregisterListener(this, sensor)
    }

    @Synchronized
    private fun pauseAll(a: Activity) {
        paused = true
        for (k in types.indices) unregister(a, k)
    }

    @Synchronized
    private fun resumeAll(a: Activity) {
        paused = false
        for (k in types.indices) {
            if (rates[k] > 0) register(a, k)
        }
    }

    private fun watch(a: Activity) {
        if (watching) return
        watching = true
        a.application.registerActivityLifecycleCallbacks(object : android.app.Application.ActivityLifecycleCallbacks {
            override fun onActivityPaused(activity: Activity) {
                pauseAll(activity)
            }

            override fun onActivityResumed(activity: Activity) {
                resumeAll(activity)
            }

            override fun onActivityCreated(activity: Activity, state: android.os.Bundle?) {
            }

            override fun onActivityStarted(activity: Activity) {
            }

            override fun onActivityStopped(activity: Activity) {
            }

            override fun onActivitySaveInstanceState(activity: Activity, state: android.os.Bundle) {
            }

            override fun onActivityDestroyed(activity: Activity) {
                asking = false
            }
        })
        paused = !Host.resumed
    }

    @JvmStatic
    fun available(kind: Int): Boolean {
        val a = Host.activity ?: return false
        if (kind < 0 || kind >= types.size) return false
        return manager(a)?.getDefaultSensor(types[kind]) != null
    }

    @JvmStatic
    @Synchronized
    fun start(kind: Int, hz: Int): Boolean {
        val a = Host.activity ?: return false
        if (!available(kind)) return false
        watch(a)
        unregister(a, kind)
        rates[kind] = hz.coerceIn(1, 1000)
        if (kind == STEPS) stepBase = -1.0
        if (kind == 6) altitudeBase = Double.NaN
        if (kind == STEPS && android.os.Build.VERSION.SDK_INT >= 29 && !stepsAllowed(a)) {
            if (!asking) {
                asking = true
                a.runOnUiThread { a.requestPermissions(arrayOf(STEP_PERMISSION), STEP_REQUEST) }
            }
            return true
        }
        if (paused) return true
        if (!register(a, kind)) {
            rates[kind] = 0
            return false
        }
        return true
    }

    @JvmStatic
    @Synchronized
    fun stop(kind: Int): Boolean {
        val a = Host.activity ?: return false
        if (kind < 0 || kind >= types.size) return false
        rates[kind] = 0
        unregister(a, kind)
        return true
    }

    @Synchronized
    fun permission(code: Int, grantResults: IntArray) {
        if (code != STEP_REQUEST) return
        asking = false
        if (rates[STEPS] == 0) return
        if (grantResults.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED) {
            val a = Host.activity ?: return
            if (!paused) register(a, STEPS)
            return
        }
        rates[STEPS] = 0
        nativeStopped(STEPS)
        nativeFlush()
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
    }

    override fun onSensorChanged(event: SensorEvent) {
        val kind = types.indexOf(event.sensor.type)
        if (kind < 0) return
        val v = event.values
        val t = event.timestamp / 1e9
        var x = v[0].toDouble()
        var y = if (v.size > 1) v[1].toDouble() else 0.0
        var z = if (v.size > 2) v[2].toDouble() else 0.0
        var w = 0.0
        when (kind) {
            5 -> w = if (v.size > 3) v[3].toDouble() else Math.sqrt(Math.max(0.0, 1.0 - x * x - y * y - z * z))
            6 -> {
                val alt = SensorManager.getAltitude(SensorManager.PRESSURE_STANDARD_ATMOSPHERE, v[0]).toDouble()
                if (altitudeBase.isNaN()) altitudeBase = alt
                y = alt - altitudeBase
                z = 0.0
            }
            7 -> {
                y = 0.0
                z = 0.0
            }
            8 -> {
                y = if (x < event.sensor.maximumRange) 1.0 else 0.0
                z = 0.0
            }
            STEPS -> {
                if (stepBase < 0) stepBase = x
                x -= stepBase
                y = 0.0
                z = 0.0
            }
        }
        nativeReading(kind, x, y, z, w, event.accuracy, t)
        if (!flushing) {
            flushing = true
            main.postDelayed({
                flushing = false
                nativeFlush()
            }, 16)
        }
    }
}
