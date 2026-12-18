package ir.salamlang.host

import android.app.Activity
import android.hardware.input.InputManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent

object Gamepads : InputManager.InputDeviceListener {
    @JvmStatic external fun nativeList(records: String)

    @JvmStatic external fun nativeValues(key: String, values: DoubleArray)

    @JvmStatic external fun nativeFlush()

    private const val STANDARD = 21
    private const val RAW_AXES_AT = 85
    private const val STRIDE = 117
    private const val RAW_AXES = 32

    private val KEYS = intArrayOf(
        KeyEvent.KEYCODE_BUTTON_A, KeyEvent.KEYCODE_BUTTON_B, KeyEvent.KEYCODE_BUTTON_C,
        KeyEvent.KEYCODE_BUTTON_X, KeyEvent.KEYCODE_BUTTON_Y, KeyEvent.KEYCODE_BUTTON_Z,
        KeyEvent.KEYCODE_BUTTON_L1, KeyEvent.KEYCODE_BUTTON_R1, KeyEvent.KEYCODE_BUTTON_L2,
        KeyEvent.KEYCODE_BUTTON_R2, KeyEvent.KEYCODE_BUTTON_THUMBL, KeyEvent.KEYCODE_BUTTON_THUMBR,
        KeyEvent.KEYCODE_BUTTON_START, KeyEvent.KEYCODE_BUTTON_SELECT, KeyEvent.KEYCODE_BUTTON_MODE,
        KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_DPAD_LEFT,
        KeyEvent.KEYCODE_DPAD_RIGHT, KeyEvent.KEYCODE_DPAD_CENTER,
    ) + IntArray(16) { KeyEvent.KEYCODE_BUTTON_1 + it }

    private val BUTTONS = intArrayOf(
        KeyEvent.KEYCODE_BUTTON_A, KeyEvent.KEYCODE_BUTTON_B, KeyEvent.KEYCODE_BUTTON_X,
        KeyEvent.KEYCODE_BUTTON_Y, KeyEvent.KEYCODE_BUTTON_L1, KeyEvent.KEYCODE_BUTTON_R1,
        KeyEvent.KEYCODE_BUTTON_L2, KeyEvent.KEYCODE_BUTTON_R2, KeyEvent.KEYCODE_BUTTON_SELECT,
        KeyEvent.KEYCODE_BUTTON_START, KeyEvent.KEYCODE_BUTTON_THUMBL, KeyEvent.KEYCODE_BUTTON_THUMBR,
        KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_DPAD_LEFT,
        KeyEvent.KEYCODE_DPAD_RIGHT, KeyEvent.KEYCODE_BUTTON_MODE,
    )

    private class Pad(val key: String, val device: InputDevice) {
        val values = DoubleArray(STRIDE)
        val axes = device.motionRanges
            .filter { it.isFromSource(InputDevice.SOURCE_JOYSTICK) }
            .map { it.axis }
            .distinct()
            .take(RAW_AXES)
        val keys = device.hasKeys(*KEYS).let { has -> KEYS.filterIndexed { i, _ -> has[i] } }
        val held = HashSet<Int>()
        val standard = keys.contains(KeyEvent.KEYCODE_BUTTON_A) && axes.contains(MotionEvent.AXIS_X)
    }

    private val main = Handler(Looper.getMainLooper())
    private val pads = LinkedHashMap<Int, Pad>()
    private var count = 0
    private var flushing = false

    @Volatile
    private var session = 0

    private var running: Boolean
        get() = Host.gamepads
        set(value) {
            Host.gamepads = value
        }

    private fun manager(a: Activity): InputManager? =
        a.getSystemService(android.content.Context.INPUT_SERVICE) as? InputManager

    private fun isPad(source: Int): Boolean =
        (source and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD ||
            (source and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK

    private fun flushSoon() {
        if (flushing) return
        flushing = true
        main.postDelayed({
            flushing = false
            if (running) nativeFlush()
        }, 16)
    }

    private fun vibrator(device: InputDevice, weak: Boolean): Vibrator? {
        if (Build.VERSION.SDK_INT >= 31) {
            val vm = device.vibratorManager
            val ids = vm.vibratorIds
            if (ids.isEmpty() || (weak && ids.size < 2)) return null
            return vm.getVibrator(ids[if (weak) 1 else 0])
        }
        if (weak) return null
        @Suppress("DEPRECATION")
        val v = device.vibrator
        return if (v.hasVibrator()) v else null
    }

    private fun clean(s: String): String = s.filter { it >= ' ' }

    private fun tellList() {
        nativeList(
            pads.values.joinToString("\u001e") {
                listOf(
                    it.key,
                    clean(it.device.name ?: ""),
                    it.device.vendorId.toString(),
                    it.device.productId.toString(),
                    if (it.standard) "1" else "0",
                    if (vibrator(it.device, false) != null) "1" else "0",
                    it.keys.size.toString(),
                    it.axes.size.toString(),
                ).joinToString("\u001f")
            },
        )
        flushSoon()
    }

    private fun add(id: Int): Boolean {
        if (pads.containsKey(id)) return false
        val device = InputDevice.getDevice(id) ?: return false
        if (device.isVirtual || !isPad(device.sources)) return false
        val pad = Pad("and" + (++count), device)
        if (pad.keys.none { KeyEvent.isGamepadButton(it) } && pad.axes.isEmpty()) return false
        pads[id] = pad
        return true
    }

    private fun triggerAxis(pad: Pad, left: Boolean): Int {
        val first = if (left) MotionEvent.AXIS_LTRIGGER else MotionEvent.AXIS_RTRIGGER
        val second = if (left) MotionEvent.AXIS_BRAKE else MotionEvent.AXIS_GAS
        return if (pad.axes.contains(first)) first else if (pad.axes.contains(second)) second else -1
    }

    private fun press(pad: Pad) {
        val v = pad.values
        for (i in BUTTONS.indices) {
            val analog = (i == 6 || i == 7) && triggerAxis(pad, i == 6) >= 0
            val hat = i in 12..15 && pad.axes.contains(MotionEvent.AXIS_HAT_X)
            if (!analog && !hat) v[i] = if (pad.held.contains(BUTTONS[i])) 1.0 else 0.0
        }
        pad.keys.forEachIndexed { i, code -> v[STANDARD + i] = if (pad.held.contains(code)) 1.0 else 0.0 }
        nativeValues(pad.key, v)
        flushSoon()
    }

    private fun read(pad: Pad, event: MotionEvent, axis: Int, low: Double): Double {
        val r = pad.device.getMotionRange(axis, InputDevice.SOURCE_JOYSTICK) ?: return 0.0
        if (r.max <= r.min) return 0.0
        return low + (event.getAxisValue(axis) - r.min).toDouble() / (r.max - r.min) * (1.0 - low)
    }

    private fun move(pad: Pad, event: MotionEvent) {
        val v = pad.values
        val right = pad.axes.contains(MotionEvent.AXIS_Z) && pad.axes.contains(MotionEvent.AXIS_RZ)
        v[17] = read(pad, event, MotionEvent.AXIS_X, -1.0)
        v[18] = read(pad, event, MotionEvent.AXIS_Y, -1.0)
        v[19] = read(pad, event, if (right) MotionEvent.AXIS_Z else MotionEvent.AXIS_RX, -1.0)
        v[20] = read(pad, event, if (right) MotionEvent.AXIS_RZ else MotionEvent.AXIS_RY, -1.0)
        for (i in 6..7) {
            val axis = triggerAxis(pad, i == 6)
            if (axis >= 0) v[i] = read(pad, event, axis, 0.0)
        }
        if (pad.axes.contains(MotionEvent.AXIS_HAT_X)) {
            val x = event.getAxisValue(MotionEvent.AXIS_HAT_X)
            val y = event.getAxisValue(MotionEvent.AXIS_HAT_Y)
            v[12] = if (y < -0.5f) 1.0 else 0.0
            v[13] = if (y > 0.5f) 1.0 else 0.0
            v[14] = if (x < -0.5f) 1.0 else 0.0
            v[15] = if (x > 0.5f) 1.0 else 0.0
        }
        pad.axes.forEachIndexed { i, axis -> v[RAW_AXES_AT + i] = read(pad, event, axis, -1.0) }
        nativeValues(pad.key, v)
        flushSoon()
    }

    fun onKey(event: KeyEvent): Boolean {
        if (!running || !isPad(event.source) || !KEYS.contains(event.keyCode)) return false
        val pad = pads[event.deviceId] ?: return false
        val changed = when (event.action) {
            KeyEvent.ACTION_DOWN -> pad.held.add(event.keyCode)
            KeyEvent.ACTION_UP -> pad.held.remove(event.keyCode)
            else -> false
        }
        if (changed) press(pad)
        return true
    }

    fun onMotion(event: MotionEvent): Boolean {
        if (!running || !event.isFromSource(InputDevice.SOURCE_JOYSTICK)) return false
        if (event.actionMasked != MotionEvent.ACTION_MOVE) return false
        val pad = pads[event.deviceId] ?: return false
        move(pad, event)
        return true
    }

    fun release() {
        if (!running) return
        for (pad in pads.values) {
            pad.held.clear()
            pad.values.fill(0.0)
            nativeValues(pad.key, pad.values)
            quiet(pad.device)
        }
        flushSoon()
    }

    @JvmStatic
    @Synchronized
    fun start(): Boolean {
        if (Build.VERSION.SDK_INT < 19) return false
        val a = Host.activity ?: return false
        val im = manager(a) ?: return false
        val mine = ++session
        main.post {
            if (mine == session) {
                for (pad in pads.values) quiet(pad.device)
                pads.clear()
                im.unregisterInputDeviceListener(this)
                im.registerInputDeviceListener(this, main)
                running = true
                for (id in im.inputDeviceIds) add(id)
                tellList()
            }
        }
        return true
    }

    @JvmStatic
    @Synchronized
    fun stop(): Boolean {
        val mine = ++session
        running = false
        val im = Host.activity?.let { manager(it) }
        main.post {
            if (mine == session) {
                running = false
                im?.unregisterInputDeviceListener(this)
                for (pad in pads.values) quiet(pad.device)
                pads.clear()
            }
        }
        return true
    }

    private fun quiet(device: InputDevice) {
        vibrator(device, false)?.cancel()
        vibrator(device, true)?.cancel()
    }

    private fun shake(v: Vibrator?, level: Double, ms: Int) {
        if (v == null || level <= 0.0) return
        if (Build.VERSION.SDK_INT >= 26) {
            val amp = if (v.hasAmplitudeControl()) (level * 255).toInt().coerceIn(1, 255) else VibrationEffect.DEFAULT_AMPLITUDE
            v.vibrate(VibrationEffect.createOneShot(ms.toLong(), amp))
        } else {
            @Suppress("DEPRECATION")
            v.vibrate(ms.toLong())
        }
    }

    @JvmStatic
    fun rumble(key: String, strong: Double, weak: Double, ms: Int): Boolean {
        if (!running) return false
        main.post {
            val device = pads.values.firstOrNull { it.key == key }?.device
            if (device != null) {
                quiet(device)
                if (ms > 0) {
                    val second = vibrator(device, true)
                    shake(vibrator(device, false), if (second == null) maxOf(strong, weak) else strong, ms)
                    shake(second, weak, ms)
                }
            }
        }
        return true
    }

    override fun onInputDeviceAdded(id: Int) {
        if (running && add(id)) tellList()
    }

    override fun onInputDeviceRemoved(id: Int) {
        if (running && pads.remove(id) != null) tellList()
    }

    override fun onInputDeviceChanged(id: Int) {
        if (!running) return
        val was = pads.remove(id) != null
        if (add(id) || was) tellList()
    }
}
