package ir.salamlang.host

import android.app.Activity
import android.content.ComponentCallbacks2
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.SurfaceHolder
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager

class SalamActivity : Activity(), SurfaceHolder.Callback {
    private lateinit var view: SalamView
    private var density = 1f

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Host.activity = this
        getSystemService(android.content.Context.CLIPBOARD_SERVICE)
        if (savedInstanceState == null) {
            java.io.File(filesDir, ".salam_state").delete()
        }
        density = resources.displayMetrics.density
        applySavedBackground()
        if (Build.VERSION.SDK_INT >= 21) {
            window.statusBarColor = Color.TRANSPARENT
            window.navigationBarColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= 28) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = lp
        }
        view =SalamView(this)
        view.holder.addCallback(this)
        if (Build.VERSION.SDK_INT >= 21) {
            watchInsets()
        } else {
            Host.nativeInsets(0f, 0f, 0f, 0f, 0f)
            watchKeyboard()
        }
        setContentView(view)
        showLastCrash()
        applyBars(isDark(resources.configuration))
        Host.nativeScheme(if (isDark(resources.configuration)) 1 else 0)
    }

    private fun launchKey(): String = if (isDark(resources.configuration)) "bg_dark" else "bg_light"

    private fun applySavedBackground() {
        val prefs = getSharedPreferences("salam_launch", MODE_PRIVATE)
        if (prefs.contains(launchKey())) {
            window.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(prefs.getInt(launchKey(), Color.BLACK)))
        }
    }

    fun rememberPageBackground(argb: Int) {
        window.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(argb))
        getSharedPreferences("salam_launch", MODE_PRIVATE).edit().putInt(launchKey(), argb).apply()
    }

    private fun showLastCrash() {
        val f = java.io.File(filesDir, "crash.txt")
        if (!f.exists()) return
        val text = try { f.readText() } catch (e: Exception) { "" }
        f.renameTo(java.io.File(filesDir, "crash.last.txt"))
        if (text.isEmpty()) return
        android.app.AlertDialog.Builder(this)
            .setTitle("The app closed unexpectedly")
            .setMessage(if (text.length > 600) text.substring(0, 600) else text)
            .setPositiveButton(android.R.string.ok, null)
            .show()
    }

    private var lightTop = true
    private var lightBottom = true

    @Suppress("DEPRECATION")
    private fun applyBars(dark: Boolean) {
        lightTop = !dark
        lightBottom = !dark
        pushBars()
    }

    fun setBarContrast(top: Boolean, bottom: Boolean) {
        if (top == lightTop && bottom == lightBottom) return
        lightTop = top
        lightBottom = bottom
        pushBars()
    }

    @Volatile
    private var brightnessAsked = -1
    private var immersive = false
    private var barStyle = 0

    fun setScreen(what: Int, value: Int) {
        when (what) {
            0 -> {
                if (value != 0) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
            1 -> {
                requestedOrientation = when (value) {
                    1 -> android.content.pm.ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                    2 -> android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                    else -> android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
                }
            }
            2 -> {
                immersive = value != 0
                pushBars()
            }
            3 -> {
                barStyle = value
                pushBars()
            }
            5 -> {
                val lp = window.attributes
                lp.screenBrightness = if (value < 0) WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE else value / 100f
                window.attributes = lp
            }
        }
    }

    fun askBrightness(value: Int) {
        brightnessAsked = value
    }

    fun brightnessPercent(): Int {
        if (brightnessAsked >= 0) return brightnessAsked
        return try {
            val v = android.provider.Settings.System.getInt(contentResolver, android.provider.Settings.System.SCREEN_BRIGHTNESS)
            (v * 100 / 255)
        } catch (e: Exception) {
            -1
        }
    }

    @Suppress("DEPRECATION")
    private fun pushBars() {
        if (Build.VERSION.SDK_INT < 16) {
            if (immersive) {
                window.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN)
            }
            return
        }
        var flags =
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
        val top = if (barStyle == 1) false else if (barStyle == 2) true else lightTop
        val bottom = if (barStyle == 1) false else if (barStyle == 2) true else lightBottom
        if (top && Build.VERSION.SDK_INT >= 23) flags = flags or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
        if (bottom && Build.VERSION.SDK_INT >= 26) flags = flags or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
        if (immersive) {
            flags = flags or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_FULLSCREEN
            if (Build.VERSION.SDK_INT >= 19) flags = flags or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        }
        window.decorView.systemUiVisibility = flags
    }

    private fun isDark(c: Configuration): Boolean =
        (c.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

    private fun watchKeyboard() {
        val root = window.decorView
        root.viewTreeObserver.addOnGlobalLayoutListener {
            val visible = android.graphics.Rect()
            root.getWindowVisibleDisplayFrame(visible)
            val covered = maxOf(0, root.height - visible.bottom)
            val keyboard = if (covered > 100 * density) covered else 0
            Host.nativeInsets(0f, 0f, 0f, 0f, keyboard.toFloat())
        }
    }

    @android.annotation.TargetApi(21)
    private fun watchInsets() {
        view.setOnApplyWindowInsetsListener { _, insets ->
            sendInsets(insets)
            insets
        }
    }

    @android.annotation.TargetApi(21)
    @Suppress("DEPRECATION")
    private fun sendInsets(insets: WindowInsets) {
        var top: Int
        var right: Int
        var bottom: Int
        var left: Int
        var keyboard = 0
        if (Build.VERSION.SDK_INT >= 30) {
            val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            top = bars.top
            right = bars.right
            bottom = bars.bottom
            left = bars.left
            keyboard = insets.getInsets(WindowInsets.Type.ime()).bottom
        } else {
            top = insets.systemWindowInsetTop
            right = insets.systemWindowInsetRight
            left = insets.systemWindowInsetLeft
            bottom = insets.stableInsetBottom
            keyboard = maxOf(0, insets.systemWindowInsetBottom - insets.stableInsetBottom)
        }
        Host.nativeInsets(top.toFloat(), right.toFloat(), bottom.toFloat(), left.toFloat(), keyboard.toFloat())
    }

    override fun surfaceCreated(holder: SurfaceHolder) {}

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        Host.nativeSurface(holder.surface, width, height, density)
        Fonts.install(this)
        Assets.install(this)
        intent?.getStringExtra("salam-script")?.let { Host.nativeScript(it) }
        intent?.data?.let { Host.nativeUrl(0, it.toString()) }
        Host.nativeStart(filesDir.absolutePath, cacheDir.absolutePath)
        Launcher.onIntent(this, intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.data?.let { if (!AuthSession.link(it)) Host.nativeUrl(1, it.toString()) }
        Launcher.onIntent(this, intent)
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        Host.nativeSurface(null, 0, 0, density)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        applyDensity()
        applyBars(isDark(newConfig))
        Host.nativeScheme(if (isDark(newConfig)) 1 else 0)
    }

    private fun applyDensity() {
        val now = resources.displayMetrics.density
        if (now == density) return
        density = now
        val holder = view.holder
        if (holder.surface.isValid) {
            val frame = holder.surfaceFrame
            Host.nativeSurface(holder.surface, frame.width(), frame.height(), density)
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        (Host.gamepads && Gamepads.onKey(event)) || super.dispatchKeyEvent(event)

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean =
        (Host.gamepads && Gamepads.onMotion(event)) || super.dispatchGenericMotionEvent(event)

    private fun systemKey(code: Int): Boolean =
        code == KeyEvent.KEYCODE_VOLUME_UP || code == KeyEvent.KEYCODE_VOLUME_DOWN ||
            code == KeyEvent.KEYCODE_VOLUME_MUTE

    private fun keyMeta(event: KeyEvent): Int {
        val mode = resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK
        return if (mode == Configuration.UI_MODE_TYPE_TELEVISION) event.metaState or 0x40000000 else event.metaState
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
        if (systemKey(keyCode)) return super.onKeyDown(keyCode, event)
        Host.nativeKey(1, keyCode, keyMeta(event))
        val ch = event.unicodeChar
        if (ch > 0 && !event.isCtrlPressed) {
            Host.nativeText(String(Character.toChars(ch)))
        }
        return true
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        if (systemKey(keyCode)) return super.onKeyUp(keyCode, event)
        Host.nativeKey(0, keyCode, keyMeta(event))
        return true
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 4243) {
            Thread { Host.photoResult(resultCode, data) }.start()
        }
        Files.result(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        Host.permResult(requestCode)
        Files.permission(requestCode, grantResults)
        Speech.permission(requestCode, grantResults)
        Sensors.permission(requestCode, grantResults)
    }

    override fun onPause() {
        Host.resumed = false
        AuthSession.paused()
        super.onPause()
        if (Host.gamepads) Gamepads.release()
        Host.nativeLifecycle(0)
    }

    // A picker or chooser the app opens itself is not the user leaving (see Pip.leaving).
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        if (requestCode >= 0 || intent.action == Intent.ACTION_CHOOSER) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NO_USER_ACTION)
        }
        super.startActivityForResult(intent, requestCode, options)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        Pip.leaving(this)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        Pip.changed()
    }

    override fun onResume() {
        Host.resumed = true
        AuthSession.resumed()
        super.onResume()
        Host.nativeLifecycle(1)
    }

    // Stopped, not paused: a floating window is paused but still on screen.
    override fun onStop() {
        Web.paused()
        super.onStop()
    }

    override fun onStart() {
        super.onStart()
        Web.resumed()
    }

    override fun onDestroy() {
        Web.released(this)
        super.onDestroy()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        Host.nativeLifecycle(2)
    }

    @Suppress("DEPRECATION")
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW) {
            Host.nativeLifecycle(3)
        }
    }
}
