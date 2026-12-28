package ir.salamlang.host

import android.app.Activity
import android.app.Application
import android.content.Context
import android.graphics.SurfaceTexture
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder

// Plays the page's video and audio elements. Everything runs on one thread; the Salam side only posts to it.
object Media {
    private const val PAUSE = 0
    private const val PLAY = 1
    private const val SEEKED = 2
    private const val ENDED = 3
    private const val ERROR = 4
    private const val TIME = 5
    private const val TICK_MS = 250L

    @JvmStatic external fun nativeLoaded(id: Int, duration: Double, width: Int, height: Int)

    @JvmStatic external fun nativeNews(id: Int, what: Int, time: Double)

    @JvmStatic external fun nativePicture(id: Int, pixels: ByteBuffer, width: Int, height: Int)

    private val handler: Handler by lazy {
        val t = HandlerThread("salam-media")
        t.start()
        Handler(t.looper)
    }
    private val players = HashMap<Int, Player>()
    private var background = false
    private var watching = false
    private var focused = false

    @JvmStatic
    fun open(id: Int, src: String, video: Boolean) {
        val a = Host.activity
        if (a != null) watch(a)
        handler.post {
            background = !Pip.inSight()
            val p = Player(id, video)
            players[id] = p
            p.open(a, src)
        }
    }

    @JvmStatic
    fun close(id: Int) {
        handler.post {
            players.remove(id)?.close()
            dropFocus()
        }
    }

    @JvmStatic
    fun play(id: Int, on: Boolean) {
        handler.post { players[id]?.play(on) }
    }

    @JvmStatic
    fun seek(id: Int, seconds: Double) {
        handler.post { players[id]?.seek(seconds) }
    }

    @JvmStatic
    fun set(id: Int, volume: Double, loop: Boolean) {
        handler.post { players[id]?.set(volume.toFloat(), loop) }
    }

    private fun audio(): AudioManager? = Host.activity?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    private val focusChange =
        AudioManager.OnAudioFocusChangeListener { change ->
            handler.post {
                if (change == AudioManager.AUDIOFOCUS_LOSS) focused = false
                for (p in players.values.toList()) {
                    when (change) {
                        AudioManager.AUDIOFOCUS_LOSS -> if (p.heard()) p.play(false)
                        AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> if (p.heard()) p.hold(true)
                        AudioManager.AUDIOFOCUS_GAIN -> p.hold(false)
                    }
                }
            }
        }

    @Suppress("DEPRECATION")
    private fun takeFocus() {
        if (!focused) {
            val r = audio()?.requestAudioFocus(focusChange, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
            focused = r == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    @Suppress("DEPRECATION")
    private fun dropFocus() {
        if (focused && players.values.none { it.heard() }) {
            focused = false
            audio()?.abandonAudioFocus(focusChange)
        }
    }

    private fun watch(a: Activity) {
        synchronized(this) {
            if (watching) return
            watching = true
        }
        a.application.registerActivityLifecycleCallbacks(
            object : Application.ActivityLifecycleCallbacks {
                override fun onActivityPaused(activity: Activity) {
                    if (!Pip.floating(activity)) away(true)
                }

                override fun onActivityResumed(activity: Activity) = away(false)

                override fun onActivityCreated(activity: Activity, state: Bundle?) {}

                override fun onActivityStarted(activity: Activity) {
                    if (Pip.floating(activity)) away(false)
                }

                override fun onActivityStopped(activity: Activity) = away(true)

                override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) {}

                override fun onActivityDestroyed(activity: Activity) {}
            },
        )
    }

    private fun away(on: Boolean) {
        handler.post {
            background = on
            for (p in players.values) p.apply()
        }
    }

    // A running session of device.mediasession lets the players go on in the background.
    fun sessionChanged() {
        handler.post { for (p in players.values) p.apply() }
    }

    private class Player(val id: Int, val video: Boolean) {
        private val mp = MediaPlayer()
        private var pictures: Pictures? = null
        private var ready = false
        private var broken = false
        private var wanted = false
        private var held = false
        private var volume = 1f
        private var start = -1
        private val tick =
            object : Runnable {
                override fun run() {
                    nativeNews(id, TIME, time())
                    handler.postDelayed(this, TICK_MS)
                }
            }

        fun heard() = wanted && volume > 0f && !broken

        fun open(a: Activity?, src: String) {
            try {
                mp.setOnPreparedListener {
                    ready = true
                    loaded()
                    if (start >= 0) mp.seekTo(start)
                    apply()
                }
                mp.setOnVideoSizeChangedListener { _, _, _ -> if (ready) loaded() }
                mp.setOnCompletionListener {
                    if (!mp.isLooping) {
                        wanted = false
                        handler.removeCallbacks(tick)
                        nativeNews(id, ENDED, time())
                        dropFocus()
                    }
                }
                mp.setOnSeekCompleteListener { nativeNews(id, SEEKED, time()) }
                mp.setOnErrorListener { _, _, _ ->
                    fail()
                    true
                }
                if (video) {
                    val v = Pictures(id)
                    pictures = v
                    mp.setSurface(v.surface)
                }
                if (src.startsWith("/")) {
                    mp.setDataSource(src)
                } else {
                    mp.setDataSource(a ?: throw IllegalStateException(), Uri.parse(src))
                }
                mp.prepareAsync()
            } catch (e: Exception) {
                fail()
            }
        }

        private fun loaded() {
            val w = mp.videoWidth
            val h = mp.videoHeight
            pictures?.size(w, h)
            nativeLoaded(id, if (mp.duration > 0) mp.duration / 1000.0 else 0.0, w, h)
        }

        private fun time(): Double =
            try {
                if (ready) mp.currentPosition / 1000.0 else 0.0
            } catch (e: IllegalStateException) {
                0.0
            }

        private fun fail() {
            if (broken) return
            broken = true
            wanted = false
            handler.removeCallbacks(tick)
            nativeNews(id, ERROR, -1.0)
            dropFocus()
        }

        fun play(on: Boolean) {
            if (broken || wanted == on) return
            wanted = on
            held = false
            nativeNews(id, if (on) PLAY else PAUSE, time())
            apply()
        }

        fun hold(on: Boolean) {
            held = on
            apply()
        }

        fun seek(seconds: Double) {
            val ms = (seconds * 1000).toInt().coerceAtLeast(0)
            if (broken) return
            if (ready) {
                if (android.os.Build.VERSION.SDK_INT >= 26) mp.seekTo(ms.toLong(), MediaPlayer.SEEK_CLOSEST) else mp.seekTo(ms)
            } else {
                start = ms
            }
        }

        fun set(v: Float, loop: Boolean) {
            if (broken) return
            volume = v
            mp.setVolume(v, v)
            mp.isLooping = loop
            if (heard()) takeFocus() else dropFocus()
        }

        // Plays only while the page wants it, the app is in front or has a session, and no other app holds the sound.
        fun apply() {
            if (!ready || broken) return
            handler.removeCallbacks(tick)
            try {
                if (wanted && !held && (!background || Session.running)) {
                    if (volume > 0f) takeFocus()
                    mp.start()
                    handler.postDelayed(tick, TICK_MS)
                } else if (mp.isPlaying) {
                    mp.pause()
                }
            } catch (e: IllegalStateException) {
                fail()
            }
            if (!wanted) dropFocus()
        }

        fun close() {
            wanted = false
            broken = true
            handler.removeCallbacks(tick)
            mp.release()
            pictures?.close()
        }
    }

    // Draws every decoded picture into a small offscreen surface and reads it back as RGBA rows, top row first.
    private class Pictures(val id: Int) {
        private val display: EGLDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        private val config: EGLConfig
        private val context: EGLContext
        private var target: EGLSurface
        private val program: Int
        private val texture: Int
        private val source: SurfaceTexture
        val surface: Surface
        private val matrix = FloatArray(16)
        private val corners = floats(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)
        private val spots = floats(0f, 1f, 1f, 1f, 0f, 0f, 1f, 0f)
        private var pixels: ByteBuffer? = null
        private var width = 0
        private var height = 0
        private var filled = false

        init {
            val version = IntArray(2)
            check(EGL14.eglInitialize(display, version, 0, version, 1))
            val configs = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            val want =
                intArrayOf(
                    EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_ALPHA_SIZE, 8,
                    EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT, EGL14.EGL_SURFACE_TYPE, EGL14.EGL_PBUFFER_BIT, EGL14.EGL_NONE,
                )
            check(EGL14.eglChooseConfig(display, want, 0, configs, 0, 1, count, 0) && count[0] > 0)
            config = configs[0]!!
            context =
                EGL14.eglCreateContext(
                    display, config, EGL14.EGL_NO_CONTEXT, intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE), 0,
                )
            target = room(1, 1)
            current()
            program = GLES20.glCreateProgram()
            shader(
                GLES20.GL_VERTEX_SHADER,
                "attribute vec4 p; attribute vec4 t; uniform mat4 m; varying vec2 v; void main() { gl_Position = p; v = (m * t).xy; }",
            )
            shader(
                GLES20.GL_FRAGMENT_SHADER,
                "#extension GL_OES_EGL_image_external : require\nprecision mediump float; varying vec2 v; " +
                    "uniform samplerExternalOES s; void main() { gl_FragColor = vec4(texture2D(s, v).rgb, 1.0); }",
            )
            GLES20.glBindAttribLocation(program, 0, "p")
            GLES20.glBindAttribLocation(program, 1, "t")
            GLES20.glLinkProgram(program)
            val linked = IntArray(1)
            GLES20.glGetProgramiv(program, GLES20.GL_LINK_STATUS, linked, 0)
            check(linked[0] != 0)
            val names = IntArray(1)
            GLES20.glGenTextures(1, names, 0)
            texture = names[0]
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture)
            for (n in intArrayOf(GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_TEXTURE_MAG_FILTER)) {
                GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, n, GLES20.GL_LINEAR)
            }
            for (n in intArrayOf(GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_TEXTURE_WRAP_T)) {
                GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, n, GLES20.GL_CLAMP_TO_EDGE)
            }
            source = SurfaceTexture(texture)
            source.setOnFrameAvailableListener({ picture() }, handler)
            surface = Surface(source)
        }

        private fun floats(vararg v: Float) =
            ByteBuffer.allocateDirect(v.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
                put(v)
                position(0)
            }

        private fun room(w: Int, h: Int): EGLSurface =
            EGL14.eglCreatePbufferSurface(display, config, intArrayOf(EGL14.EGL_WIDTH, w, EGL14.EGL_HEIGHT, h, EGL14.EGL_NONE), 0)

        private fun current() = check(EGL14.eglMakeCurrent(display, target, target, context))

        private fun shader(kind: Int, code: String) {
            val s = GLES20.glCreateShader(kind)
            GLES20.glShaderSource(s, code)
            GLES20.glCompileShader(s)
            GLES20.glAttachShader(program, s)
            GLES20.glDeleteShader(s)
        }

        // Larger videos are read back at 1280 on the long side: a phone page shows no more than that.
        fun size(w: Int, h: Int) {
            if (w <= 0 || h <= 0) return
            val k = minOf(1.0, 1280.0 / maxOf(w, h))
            val nw = maxOf(1, (w * k).toInt())
            val nh = maxOf(1, (h * k).toInt())
            if (nw == width && nh == height) return
            val old = target
            target = room(nw, nh)
            current()
            EGL14.eglDestroySurface(display, old)
            pixels = ByteBuffer.allocateDirect(nw * nh * 4).order(ByteOrder.nativeOrder())
            width = nw
            height = nh
            if (filled) draw()
        }

        private fun picture() {
            try {
                current()
                source.updateTexImage()
                source.getTransformMatrix(matrix)
                filled = true
                draw()
            } catch (e: RuntimeException) {
            }
        }

        private fun draw() {
            val out = pixels ?: return
            GLES20.glViewport(0, 0, width, height)
            GLES20.glUseProgram(program)
            GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture)
            GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "m"), 1, false, matrix, 0)
            GLES20.glVertexAttribPointer(0, 2, GLES20.GL_FLOAT, false, 0, corners)
            GLES20.glVertexAttribPointer(1, 2, GLES20.GL_FLOAT, false, 0, spots)
            GLES20.glEnableVertexAttribArray(0)
            GLES20.glEnableVertexAttribArray(1)
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
            out.position(0)
            GLES20.glReadPixels(0, 0, width, height, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, out)
            nativePicture(id, out, width, height)
        }

        fun close() {
            source.setOnFrameAvailableListener(null)
            surface.release()
            source.release()
            EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            EGL14.eglDestroySurface(display, target)
            EGL14.eglDestroyContext(display, context)
        }
    }
}
