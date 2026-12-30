package ir.salamlang.host

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager

object LocationWatch {
    @JvmStatic external fun nativeFix(gen: Int, values: DoubleArray)

    @JvmStatic external fun nativeFailed(gen: Int)

    @JvmStatic external fun nativeHeadingFailed(gen: Int)

    @JvmStatic external fun nativeHeading(gen: Int, magnetic: Double, trueNorth: Double, accuracy: Double, time: Double)

    private var watching = false
    private var background = false

    var wantsService = false
        private set
    var notice = ""
        private set
    private var watchGen = 0
    private var accuracy = 0
    private var minDistance = 0f
    private var minInterval = 0L
    private var last: Location? = null
    private var listener: LocationListener? = null

    private var heading = false
    private var headingGen = 0
    private var headingMin = 0.0
    private var headingLast = -1.0
    private var gravity: FloatArray? = null
    private var field: FloatArray? = null
    private var sensorListener: SensorEventListener? = null
    private var lifecycle: android.app.Application.ActivityLifecycleCallbacks? = null

    private fun providerCode(name: String?): Double =
        when (name) {
            LocationManager.GPS_PROVIDER -> 1.0
            LocationManager.NETWORK_PROVIDER -> 2.0
            "fused" -> 3.0
            LocationManager.PASSIVE_PROVIDER -> 4.0
            else -> 0.0
        }

    private fun allowed(a: Activity): Boolean =
        android.os.Build.VERSION.SDK_INT < 23 ||
            a.checkSelfPermission("android.permission.ACCESS_FINE_LOCATION") == android.content.pm.PackageManager.PERMISSION_GRANTED ||
            a.checkSelfPermission("android.permission.ACCESS_COARSE_LOCATION") == android.content.pm.PackageManager.PERMISSION_GRANTED

    private fun pick(a: Activity, lm: LocationManager): List<String> {
        val on = lm.getProviders(true)
        val out = ArrayList<String>()
        val fused = android.os.Build.VERSION.SDK_INT >= 31 && on.contains("fused")
        // With only approximate location granted, GPS throws a SecurityException.
        val gps = on.contains(LocationManager.GPS_PROVIDER) &&
            (android.os.Build.VERSION.SDK_INT < 23 || a.checkSelfPermission("android.permission.ACCESS_FINE_LOCATION") == android.content.pm.PackageManager.PERMISSION_GRANTED)
        when (accuracy) {
            0 -> {
                if (gps) out.add(LocationManager.GPS_PROVIDER)
                if (on.contains(LocationManager.NETWORK_PROVIDER)) out.add(LocationManager.NETWORK_PROVIDER)
                if (out.isEmpty() && fused) out.add("fused")
            }
            1 -> when {
                fused -> out.add("fused")
                on.contains(LocationManager.NETWORK_PROVIDER) -> out.add(LocationManager.NETWORK_PROVIDER)
                gps -> out.add(LocationManager.GPS_PROVIDER)
            }
            else -> when {
                on.contains(LocationManager.NETWORK_PROVIDER) -> out.add(LocationManager.NETWORK_PROVIDER)
                on.contains(LocationManager.PASSIVE_PROVIDER) -> out.add(LocationManager.PASSIVE_PROVIDER)
            }
        }
        return out
    }

    private fun better(l: Location): Boolean {
        val old = last ?: return true
        val age = l.time - old.time
        if (age > 10000) return true
        if (age < -10000) return false
        if (!l.hasAccuracy()) return !old.hasAccuracy()
        if (!old.hasAccuracy()) return true
        return l.accuracy <= old.accuracy || l.provider == old.provider
    }

    private fun deliver(gen: Int, l: Location) {
        if (gen != watchGen || !watching || !better(l)) return
        last = l
        val vertical = if (android.os.Build.VERSION.SDK_INT >= 26 && l.hasVerticalAccuracy()) l.verticalAccuracyMeters.toDouble() else -1.0
        nativeFix(
            watchGen,
            doubleArrayOf(
                l.latitude,
                l.longitude,
                if (l.hasAccuracy()) l.accuracy.toDouble() else 0.0,
                if (l.hasAltitude()) l.altitude else 0.0,
                if (l.hasAltitude()) vertical else -1.0,
                if (l.hasSpeed()) l.speed.toDouble() else -1.0,
                if (l.hasBearing()) l.bearing.toDouble() else -1.0,
                l.time.toDouble(),
                providerCode(l.provider)
            )
        )
    }

    @Suppress("MissingPermission")
    private fun resume(a: Activity): Boolean {
        val lm = a.getSystemService(android.content.Context.LOCATION_SERVICE) as? LocationManager ?: return false
        val names = pick(a, lm)
        if (names.isEmpty()) return false
        val gen = watchGen
        val l = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                deliver(gen, location)
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(name: String?, status: Int, extras: android.os.Bundle?) {
            }

            override fun onProviderEnabled(provider: String) {
            }

            override fun onProviderDisabled(provider: String) {
            }
        }
        try {
            for (name in names) {
                lm.requestLocationUpdates(name, minInterval, minDistance, l, android.os.Looper.getMainLooper())
            }
        } catch (e: Exception) {
            lm.removeUpdates(l)
            return false
        }
        listener = l
        return true
    }

    private fun pause(a: Activity) {
        val l = listener ?: return
        listener = null
        val lm = a.getSystemService(android.content.Context.LOCATION_SERVICE) as? LocationManager ?: return
        try {
            lm.removeUpdates(l)
        } catch (e: Exception) {
        }
    }

    private fun startService(a: Activity) {
        wantsService = true
        try {
            val i = android.content.Intent(a, LocationService::class.java)
            if (android.os.Build.VERSION.SDK_INT >= 26) a.startForegroundService(i) else a.startService(i)
        } catch (e: Exception) {
            wantsService = false
        }
    }

    private fun stopService() {
        wantsService = false
        LocationService.running?.stopSelf()
    }

    fun serviceFailed() {
        wantsService = false
        val a = Host.activity ?: return
        if (!Host.resumed) pause(a)
    }

    // The app was swiped away: nobody is left to follow for.
    fun leave() {
        watching = false
        wantsService = false
        Host.activity?.let { pause(it) }
    }

    private fun follow(a: Activity) {
        if (lifecycle != null) return
        val cb = object : android.app.Application.ActivityLifecycleCallbacks {
            override fun onActivityResumed(act: Activity) {
                if (act !== Host.activity) return
                if (watching && listener == null && (!allowed(act) || !resume(act))) {
                    watching = false
                    nativeFailed(watchGen)
                }
                if (watching && background) startService(act)
                if (heading && sensorListener == null && !sensorResume(act)) {
                    heading = false
                    nativeHeadingFailed(headingGen)
                }
            }

            override fun onActivityPaused(act: Activity) {
                if (act !== Host.activity) return
                if (!(watching && wantsService)) pause(act)
                sensorPause(act)
            }

            override fun onActivityCreated(act: Activity, state: android.os.Bundle?) {
            }

            override fun onActivityStarted(act: Activity) {
            }

            override fun onActivityStopped(act: Activity) {
            }

            override fun onActivitySaveInstanceState(act: Activity, state: android.os.Bundle) {
            }

            override fun onActivityDestroyed(act: Activity) {
                if (act !== Host.activity || !wantsService) return
                stopService()
                pause(act)
            }
        }
        a.application.registerActivityLifecycleCallbacks(cb)
        lifecycle = cb
    }

    // Runs a start on the UI thread. One that comes too late is not run, and one
    // that ends after the wait is undone, so the answer always matches the listeners.
    private fun startOnUi(a: Activity, begin: () -> Boolean, undo: () -> Unit): Boolean {
        val state = java.util.concurrent.atomic.AtomicInteger(0)
        val done = java.util.concurrent.CountDownLatch(1)
        a.runOnUiThread {
            try {
                if (state.get() == 0 && a === Host.activity) {
                    val ok = begin()
                    if (!state.compareAndSet(0, if (ok) 1 else 2) && ok) undo()
                }
            } finally {
                done.countDown()
            }
        }
        done.await(5, java.util.concurrent.TimeUnit.SECONDS)
        state.compareAndSet(0, 2)
        return state.get() == 1
    }

    @JvmStatic
    fun start(gen: Int, acc: Int, distance: Double, interval: Int): Boolean {
        val a = Host.activity ?: return false
        if (!allowed(a)) return false
        return startOnUi(a, {
            pause(a)
            watchGen = gen
            accuracy = acc
            minDistance = if (distance > 0) distance.toFloat() else 0f
            minInterval = if (interval > 0) interval.toLong() else 0L
            last = null
            follow(a)
            // While the activity is paused, onActivityResumed starts the updates.
            watching = !Host.resumed || resume(a)
            if (watching && background && Host.resumed) startService(a)
            watching
        }, {
            watching = false
            pause(a)
            stopService()
        })
    }

    @JvmStatic
    fun stop(): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread {
            watching = false
            pause(a)
            stopService()
        }
        return true
    }

    @JvmStatic
    fun background(on: Boolean, text: String): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread {
            background = on
            notice = text
            if (!on) {
                stopService()
                if (!Host.resumed) pause(a)
            } else if (watching && Host.resumed) {
                startService(a)
            }
        }
        return true
    }

    private fun sensors(a: Activity): SensorManager? = a.getSystemService(android.content.Context.SENSOR_SERVICE) as? SensorManager

    @JvmStatic
    fun headingAvailable(): Boolean {
        val a = Host.activity ?: return false
        val sm = sensors(a) ?: return false
        return sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null ||
            (sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null && sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null)
    }

    @Suppress("DEPRECATION")
    private fun azimuth(a: Activity, r: FloatArray): Double {
        val out = FloatArray(9)
        val rotation = a.windowManager.defaultDisplay.rotation
        val (x, y) = when (rotation) {
            android.view.Surface.ROTATION_90 -> Pair(SensorManager.AXIS_Y, SensorManager.AXIS_MINUS_X)
            android.view.Surface.ROTATION_180 -> Pair(SensorManager.AXIS_MINUS_X, SensorManager.AXIS_MINUS_Y)
            android.view.Surface.ROTATION_270 -> Pair(SensorManager.AXIS_MINUS_Y, SensorManager.AXIS_X)
            else -> Pair(SensorManager.AXIS_X, SensorManager.AXIS_Y)
        }
        SensorManager.remapCoordinateSystem(r, x, y, out)
        val o = FloatArray(3)
        SensorManager.getOrientation(out, o)
        val deg = Math.toDegrees(o[0].toDouble())
        return (deg + 360.0) % 360.0
    }

    private fun turn(a: Double, b: Double): Double {
        val d = Math.abs(a - b) % 360.0
        return if (d > 180.0) 360.0 - d else d
    }

    private fun report(gen: Int, magnetic: Double, accuracy: Double) {
        if (gen != headingGen || !heading) return
        if (headingLast >= 0 && turn(magnetic, headingLast) < headingMin) return
        headingLast = magnetic
        val now = System.currentTimeMillis()
        val l = last
        var trueNorth = -1.0
        if (l != null) {
            val g = android.hardware.GeomagneticField(l.latitude.toFloat(), l.longitude.toFloat(), l.altitude.toFloat(), now)
            trueNorth = (magnetic + g.declination + 360.0) % 360.0
        }
        nativeHeading(headingGen, magnetic, trueNorth, accuracy, now.toDouble())
    }

    private fun sensorResume(a: Activity): Boolean {
        val sm = sensors(a) ?: return false
        val rv = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val acc = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        val gen = headingGen
        val l = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                val r = FloatArray(9)
                when (e.sensor.type) {
                    Sensor.TYPE_ROTATION_VECTOR -> {
                        SensorManager.getRotationMatrixFromVector(r, e.values)
                        val est = if (e.values.size > 4 && e.values[4] >= 0f) Math.toDegrees(e.values[4].toDouble()) else -1.0
                        report(gen, azimuth(a, r), est)
                    }
                    Sensor.TYPE_ACCELEROMETER -> gravity = e.values.clone()
                    Sensor.TYPE_MAGNETIC_FIELD -> {
                        field = e.values.clone()
                        val g = gravity ?: return
                        val f = field ?: return
                        if (SensorManager.getRotationMatrix(r, null, g, f)) report(gen, azimuth(a, r), -1.0)
                    }
                }
            }

            override fun onAccuracyChanged(s: Sensor?, accuracy: Int) {
            }
        }
        val ok = if (rv != null) {
            sm.registerListener(l, rv, SensorManager.SENSOR_DELAY_UI)
        } else if (acc != null && mag != null) {
            sm.registerListener(l, acc, SensorManager.SENSOR_DELAY_UI) && sm.registerListener(l, mag, SensorManager.SENSOR_DELAY_UI)
        } else {
            false
        }
        if (!ok) {
            sm.unregisterListener(l)
            return false
        }
        sensorListener = l
        return true
    }

    private fun sensorPause(a: Activity) {
        val l = sensorListener ?: return
        sensorListener = null
        sensors(a)?.unregisterListener(l)
    }

    @JvmStatic
    fun headingStart(gen: Int, minDegrees: Double): Boolean {
        val a = Host.activity ?: return false
        if (!headingAvailable()) return false
        return startOnUi(a, {
            sensorPause(a)
            headingGen = gen
            headingMin = if (minDegrees > 0) minDegrees else 0.0
            headingLast = -1.0
            gravity = null
            field = null
            follow(a)
            heading = !Host.resumed || sensorResume(a)
            heading
        }, {
            heading = false
            sensorPause(a)
        })
    }

    @JvmStatic
    fun headingStop(): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread {
            heading = false
            sensorPause(a)
        }
        return true
    }
}
