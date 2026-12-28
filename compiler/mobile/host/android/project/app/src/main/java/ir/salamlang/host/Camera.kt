package ir.salamlang.host

import android.app.Activity
import android.app.Application
import android.content.Context
import android.graphics.ImageFormat
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.ImageReader
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.util.Range
import java.nio.ByteBuffer

@android.annotation.TargetApi(21)
object Camera {
    private const val STARTING = 1
    private const val RUNNING = 2
    private const val DENIED = 3
    private const val FAILED = 4

    @JvmStatic external fun nativeFrame(
        y: ByteBuffer,
        u: ByteBuffer,
        v: ByteBuffer,
        yRow: Int,
        uvRow: Int,
        uvPixel: Int,
        width: Int,
        height: Int,
        rotation: Int,
        timestamp: Long,
    )

    @JvmStatic external fun nativeState(state: Int)

    private val lock = Object()

    // Held while a frame is copied, and to change `reader`.
    private val frameLock = Object()
    private var generation = 0
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var device: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var reader: ImageReader? = null
    private var request: CaptureRequest.Builder? = null
    private var wanted: IntArray? = null
    private var torchOn = false
    private var paused = false
    private var watching = false
    private var sensorDegrees = 0
    private var front = false

    private fun manager(): CameraManager? =
        Host.activity?.getSystemService(Context.CAMERA_SERVICE) as? CameraManager

    private fun facingOf(c: CameraCharacteristics): Int =
        when (c.get(CameraCharacteristics.LENS_FACING)) {
            CameraCharacteristics.LENS_FACING_FRONT -> 1
            CameraCharacteristics.LENS_FACING_BACK -> 0
            else -> 2
        }

    private fun sizesOf(c: CameraCharacteristics): Array<android.util.Size> =
        c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)?.getOutputSizes(ImageFormat.YUV_420_888) ?: emptyArray()

    private fun fpsOf(c: CameraCharacteristics): Array<Range<Int>> =
        c.get(CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES) ?: emptyArray()

    @JvmStatic
    fun supported(): Boolean {
        if (Build.VERSION.SDK_INT < 21) return false
        return try {
            (manager()?.cameraIdList?.size ?: 0) > 0
        } catch (e: Exception) {
            false
        }
    }

    @JvmStatic
    fun list(): String {
        if (Build.VERSION.SDK_INT < 21) return ""
        val m = manager() ?: return ""
        return try {
            m.cameraIdList.joinToString("\u001e") { id ->
                val c = m.getCameraCharacteristics(id)
                val fps = fpsOf(c)
                val low = fps.minOfOrNull { it.lower } ?: 0
                val high = fps.maxOfOrNull { it.upper } ?: 0
                id + "\u001f" + facingOf(c) + "\u001f" +
                    sizesOf(c).joinToString(",") { it.width.toString() + "x" + it.height } +
                    "\u001f" + low + "\u001f" + high
            }
        } catch (e: Exception) {
            ""
        }
    }

    private fun pick(m: CameraManager, facing: Int): String? {
        val ids = m.cameraIdList
        for (id in ids) {
            if (facingOf(m.getCameraCharacteristics(id)) == facing) return id
        }
        return ids.firstOrNull()
    }

    private fun bestSize(sizes: Array<android.util.Size>, w: Int, h: Int): android.util.Size? {
        if (sizes.isEmpty()) return null
        val big = if (w >= h) w else h
        val small = if (w >= h) h else w
        val fits = sizes.filter { it.width >= big && it.height >= small }
        if (fits.isNotEmpty()) return fits.minByOrNull { it.width.toLong() * it.height }
        return sizes.maxByOrNull { it.width.toLong() * it.height }
    }

    private fun bestFps(ranges: Array<Range<Int>>, fps: Int): Range<Int>? {
        if (ranges.isEmpty() || fps <= 0) return null
        val holding = ranges.filter { it.lower <= fps && it.upper >= fps }
        if (holding.isNotEmpty()) return holding.minByOrNull { (it.upper - fps) * 1000 + (it.upper - it.lower) }
        return ranges.minByOrNull { Math.abs(it.upper - fps) }
    }

    @JvmStatic
    fun open(facing: Int, width: Int, height: Int, fps: Int): Boolean {
        if (Build.VERSION.SDK_INT < 21) return false
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT >= 23 &&
            a.checkSelfPermission("android.permission.CAMERA") != android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            nativeState(DENIED)
            return false
        }
        synchronized(lock) {
            stopLocked()
            nativeState(STARTING)
            wanted = intArrayOf(facing, width, height, fps)
            torchOn = false
            watch(a)
            // Opened in the background: onActivityResumed starts it.
            paused = !Pip.inSight()
            return paused || startLocked()
        }
    }

    @JvmStatic
    fun close() {
        synchronized(lock) {
            wanted = null
            paused = false
            torchOn = false
            stopLocked()
        }
    }

    @JvmStatic
    fun torch(on: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < 21) return false
        synchronized(lock) {
            val b = request ?: return false
            val s = session ?: return false
            return try {
                b.set(CaptureRequest.FLASH_MODE, if (on) CaptureRequest.FLASH_MODE_TORCH else CaptureRequest.FLASH_MODE_OFF)
                s.setRepeatingRequest(b.build(), null, handler)
                torchOn = on
                true
            } catch (e: Exception) {
                false
            }
        }
    }

    private fun stopLocked() {
        generation++
        try {
            session?.close()
        } catch (e: Exception) {
        }
        try {
            device?.close()
        } catch (e: Exception) {
        }
        val r = reader
        val t = thread
        val h = handler
        session = null
        device = null
        synchronized(frameLock) { reader = null }
        request = null
        thread = null
        handler = null
        if (r != null) {
            // Close on the camera thread so no frame is being copied from its buffers.
            if (h == null || !h.post { r.close() }) r.close()
        }
        if (t != null) {
            t.quitSafely()
            if (Thread.currentThread() !== t) {
                try {
                    t.join(500)
                } catch (e: InterruptedException) {
                }
            }
        }
    }

    private fun fail(gen: Int, state: Int) {
        synchronized(lock) {
            if (gen == generation) giveUp(state)
        }
    }

    private fun giveUp(state: Int): Boolean {
        stopLocked()
        wanted = null
        nativeState(state)
        return false
    }

    private fun startLocked(): Boolean {
        val want = wanted ?: return false
        val m = manager() ?: return giveUp(FAILED)
        val gen = generation
        try {
            val id = pick(m, want[0]) ?: return giveUp(FAILED)
            val c = m.getCameraCharacteristics(id)
            val size = bestSize(sizesOf(c), want[1], want[2]) ?: return giveUp(FAILED)
            val range = bestFps(fpsOf(c), want[3])
            sensorDegrees = c.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 0
            front = facingOf(c) == 1
            val modes = c.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES) ?: IntArray(0)
            val t = HandlerThread("salam-camera")
            t.start()
            val h = Handler(t.looper)
            thread = t
            handler = h
            val r = ImageReader.newInstance(size.width, size.height, ImageFormat.YUV_420_888, 2)
            synchronized(frameLock) { reader = r }
            r.setOnImageAvailableListener({ ir -> synchronized(frameLock) { if (ir === reader) deliver(ir) } }, h)
            m.openCamera(
                id,
                object : CameraDevice.StateCallback() {
                    override fun onOpened(d: CameraDevice) {
                        synchronized(lock) {
                            if (gen != generation) {
                                d.close()
                                return
                            }
                            device = d
                        }
                        configure(gen, d, r, h, range, modes)
                    }

                    override fun onDisconnected(d: CameraDevice) {
                        fail(gen, FAILED)
                        d.close()
                    }

                    override fun onError(d: CameraDevice, error: Int) {
                        fail(gen, if (error == CameraDevice.StateCallback.ERROR_CAMERA_DISABLED) DENIED else FAILED)
                        d.close()
                    }
                },
                h,
            )
            return true
        } catch (e: SecurityException) {
            return giveUp(DENIED)
        } catch (e: Exception) {
            return giveUp(FAILED)
        }
    }

    @Suppress("DEPRECATION")
    private fun configure(gen: Int, d: CameraDevice, r: ImageReader, h: Handler, range: Range<Int>?, modes: IntArray) {
        try {
            d.createCaptureSession(
                listOf(r.surface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(s: CameraCaptureSession) {
                        synchronized(lock) {
                            if (gen != generation) {
                                s.close()
                                return
                            }
                            try {
                                val b = d.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
                                b.addTarget(r.surface)
                                if (range != null) b.set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, range)
                                if (modes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)) {
                                    b.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)
                                }
                                if (torchOn) b.set(CaptureRequest.FLASH_MODE, CaptureRequest.FLASH_MODE_TORCH)
                                s.setRepeatingRequest(b.build(), null, h)
                                session = s
                                request = b
                                nativeState(RUNNING)
                            } catch (e: Exception) {
                                h.post { fail(gen, FAILED) }
                            }
                        }
                    }

                    override fun onConfigureFailed(s: CameraCaptureSession) {
                        fail(gen, FAILED)
                    }
                },
                h,
            )
        } catch (e: Exception) {
            fail(gen, FAILED)
        }
    }

    @Suppress("DEPRECATION")
    private fun rotation(): Int {
        val a = Host.activity ?: return sensorDegrees
        val degrees =
            when (a.windowManager.defaultDisplay.rotation) {
                android.view.Surface.ROTATION_90 -> 90
                android.view.Surface.ROTATION_180 -> 180
                android.view.Surface.ROTATION_270 -> 270
                else -> 0
            }
        return if (front) (sensorDegrees + degrees) % 360 else (sensorDegrees - degrees + 360) % 360
    }

    private fun deliver(r: ImageReader) {
        val img =
            try {
                r.acquireLatestImage()
            } catch (e: Exception) {
                null
            } ?: return
        try {
            val p = img.planes
            if (p.size >= 3) {
                nativeFrame(
                    p[0].buffer,
                    p[1].buffer,
                    p[2].buffer,
                    p[0].rowStride,
                    p[1].rowStride,
                    p[1].pixelStride,
                    img.width,
                    img.height,
                    rotation(),
                    img.timestamp,
                )
            }
        } catch (e: Exception) {
        } finally {
            img.close()
        }
    }

    private fun watch(a: Activity) {
        if (watching) return
        watching = true
        a.application.registerActivityLifecycleCallbacks(
            object : Application.ActivityLifecycleCallbacks {
                override fun onActivityPaused(activity: Activity) {
                    if (!Pip.floating(activity)) suspendCamera()
                }

                override fun onActivityResumed(activity: Activity) = resumeCamera()

                override fun onActivityCreated(activity: Activity, state: Bundle?) {}

                override fun onActivityStarted(activity: Activity) {
                    if (Pip.floating(activity)) resumeCamera()
                }

                override fun onActivityStopped(activity: Activity) = suspendCamera()

                override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) {}

                override fun onActivityDestroyed(activity: Activity) {}
            },
        )
    }

    private fun suspendCamera() {
        synchronized(lock) {
            if (wanted == null || paused) return
            paused = true
            stopLocked()
            nativeState(STARTING)
        }
    }

    private fun resumeCamera() {
        synchronized(lock) {
            if (wanted == null || !paused) return
            paused = false
            startLocked()
        }
    }
}
