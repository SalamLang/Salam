package ir.salamlang.host

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Base64
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL

// Shows what the app plays to the system and collects the commands that come back. It takes no audio focus and
// plays nothing. Everything runs on the main thread; the Salam side only posts to it.
object Session {
    private const val PLAY = 1
    private const val PAUSE = 2
    private const val STOP = 4
    private const val NEXT = 5
    private const val PREVIOUS = 6
    private const val SEEK = 7
    private const val AHEAD = 8
    private const val BACK = 9
    private const val PLAYING = 1
    private const val STOPPED = 0
    private const val QUEUE = 64
    private const val NOTE = 240
    private const val CHANNEL = "salam_media"
    private const val PICTURE_BYTES = 8 * 1024 * 1024
    private const val PICTURE_SIDE = 512

    @JvmStatic external fun nativeChanged()

    private val main = Handler(Looper.getMainLooper())
    private val queue = ArrayDeque<DoubleArray>()

    @Volatile
    var running = false
        private set

    private var session: MediaSession? = null
    private var service: PlayerService? = null
    private var lock: PowerManager.WakeLock? = null
    private var noisy: BroadcastReceiver? = null
    private var name = ""
    private var title = ""
    private var artist = ""
    private var album = ""
    private var artwork = ""
    private var picture: Bitmap? = null
    private var duration = 0.0
    private var state = STOPPED
    private var position = 0.0
    private var stamp = 0L
    private var rate = 1.0
    private var mask = 0

    private fun context(): Context? = Host.activity?.applicationContext

    private fun accepts(command: Int) = mask and (1 shl command) != 0

    @JvmStatic
    fun start(shown: String): Boolean {
        val c = context() ?: return false
        synchronized(queue) { queue.clear() }
        running = true
        main.post {
            if (!running) return@post
            name = shown
            if (session == null) open(c)
            refresh()
            Media.sessionChanged()
        }
        return true
    }

    @JvmStatic
    fun stop() {
        running = false
        synchronized(queue) { queue.clear() }
        main.post { if (!running) close() }
    }

    @JvmStatic
    fun alive(): Boolean = running

    @JvmStatic
    fun info(t: String, by: String, on: String, art: String, length: Double) {
        main.post {
            title = t
            artist = by
            album = on
            duration = length
            if (art != artwork) {
                artwork = art
                picture = null
                load(art)
            }
            refresh()
        }
    }

    @JvmStatic
    fun playback(s: Int, at: Double, speed: Double) {
        main.post {
            val same = s == state
            state = s
            position = at
            stamp = SystemClock.elapsedRealtime()
            rate = speed
            if (same) tellState() else refresh()
        }
    }

    @JvmStatic
    fun commands(m: Int, @Suppress("UNUSED_PARAMETER") skip: Double) {
        main.post {
            if (mask != m) {
                mask = m
                refresh()
            }
        }
    }

    @JvmStatic
    fun take(): DoubleArray? = synchronized(queue) { if (queue.isEmpty()) null else queue.removeFirst() }

    private fun give(command: Int, seconds: Double = 0.0) {
        if (!running) return
        synchronized(queue) {
            if (queue.size >= QUEUE) return
            queue.addLast(doubleArrayOf(command.toDouble(), seconds))
        }
        nativeChanged()
    }

    private fun open(c: Context) {
        val s = MediaSession(c, "salam")
        @Suppress("DEPRECATION")
        s.setFlags(MediaSession.FLAG_HANDLES_MEDIA_BUTTONS or MediaSession.FLAG_HANDLES_TRANSPORT_CONTROLS)
        s.setSessionActivity(tap(c))
        s.setCallback(
            object : MediaSession.Callback() {
                override fun onPlay() = give(PLAY)

                override fun onPause() = give(PAUSE)

                override fun onStop() = give(STOP)

                override fun onSkipToNext() = give(NEXT)

                override fun onSkipToPrevious() = give(PREVIOUS)

                override fun onSeekTo(pos: Long) = give(SEEK, pos / 1000.0)

                override fun onFastForward() = give(AHEAD)

                override fun onRewind() = give(BACK)
            },
            main,
        )
        session = s
    }

    private fun close() {
        val c = context()
        state = STOPPED
        title = ""
        artist = ""
        album = ""
        artwork = ""
        picture = null
        duration = 0.0
        position = 0.0
        awake(false)
        service?.let {
            quiet(it, true)
            it.stopSelf()
        }
        service = null
        c?.let { notifications(it).cancel(NOTE) }
        session?.release()
        session = null
        Media.sessionChanged()
    }

    private fun tellState() {
        val s = session ?: return
        var can = 0L
        if (accepts(PLAY)) can = can or PlaybackState.ACTION_PLAY
        if (accepts(PAUSE)) can = can or PlaybackState.ACTION_PAUSE
        if (accepts(PLAY) || accepts(PAUSE)) can = can or PlaybackState.ACTION_PLAY_PAUSE
        if (accepts(STOP)) can = can or PlaybackState.ACTION_STOP
        if (accepts(NEXT)) can = can or PlaybackState.ACTION_SKIP_TO_NEXT
        if (accepts(PREVIOUS)) can = can or PlaybackState.ACTION_SKIP_TO_PREVIOUS
        if (accepts(SEEK)) can = can or PlaybackState.ACTION_SEEK_TO
        if (accepts(AHEAD)) can = can or PlaybackState.ACTION_FAST_FORWARD
        if (accepts(BACK)) can = can or PlaybackState.ACTION_REWIND
        val now =
            when (state) {
                PLAYING -> PlaybackState.STATE_PLAYING
                STOPPED -> PlaybackState.STATE_STOPPED
                else -> PlaybackState.STATE_PAUSED
            }
        val speed = if (state == PLAYING) rate.toFloat() else 0f
        s.setPlaybackState(PlaybackState.Builder().setActions(can).setState(now, (position * 1000).toLong(), speed, stamp).build())
        s.isActive = state != STOPPED
    }

    // Tells the session everything, then keeps the notification and the service in step with the state.
    private fun refresh() {
        val c = context() ?: return
        val s = session ?: return
        val m = MediaMetadata.Builder()
        m.putString(MediaMetadata.METADATA_KEY_TITLE, title)
        m.putString(MediaMetadata.METADATA_KEY_ARTIST, artist)
        m.putString(MediaMetadata.METADATA_KEY_ALBUM, album)
        m.putLong(MediaMetadata.METADATA_KEY_DURATION, if (duration > 0) (duration * 1000).toLong() else -1L)
        picture?.let { m.putBitmap(MediaMetadata.METADATA_KEY_ART, it) }
        s.setMetadata(m.build())
        tellState()
        awake(state == PLAYING)
        val up = service
        when {
            state == PLAYING && up == null -> raise(c)
            state == PLAYING -> front(up!!)
            state == STOPPED -> {
                up?.let {
                    quiet(it, true)
                    it.stopSelf()
                }
                service = null
                notifications(c).cancel(NOTE)
            }
            else -> {
                up?.let { quiet(it, false) }
                show(c)
            }
        }
    }

    private fun raise(c: Context) {
        val i = Intent(c, PlayerService::class.java)
        try {
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        } catch (e: IllegalStateException) {
            show(c)
        }
    }

    // Android wants the notification soon after every start of the service, also when playing has ended meanwhile.
    fun arrived(s: PlayerService, action: Int) {
        front(s)
        service = s
        if (session == null || !running) {
            quiet(s, true)
            s.stopSelf()
            service = null
        } else if (state != PLAYING) {
            quiet(s, state == STOPPED)
            if (state == STOPPED) {
                s.stopSelf()
                service = null
            }
        }
        if (action > 0) give(action)
    }

    fun gone(s: PlayerService) {
        if (service === s) service = null
    }

    // The user swiped the app away.
    fun leave() {
        if (!running) return
        running = false
        synchronized(queue) { queue.clear() }
        close()
        nativeChanged()
    }

    private fun front(s: PlayerService) {
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                s.startForeground(NOTE, note(s), android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                s.startForeground(NOTE, note(s))
            }
        } catch (e: IllegalStateException) {
            show(s)
        }
    }

    @Suppress("DEPRECATION")
    private fun quiet(s: Service, remove: Boolean) {
        if (Build.VERSION.SDK_INT >= 24) {
            s.stopForeground(if (remove) Service.STOP_FOREGROUND_REMOVE else Service.STOP_FOREGROUND_DETACH)
        } else {
            s.stopForeground(remove)
        }
    }

    private fun notifications(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun show(c: Context) {
        try {
            notifications(c).notify(NOTE, note(c))
        } catch (e: SecurityException) {
        }
    }

    private fun fixed(): Int =
        PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0

    private fun tap(c: Context): PendingIntent {
        val i = Intent(c, SalamActivity::class.java)
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(c, NOTE, i, fixed())
    }

    private fun press(c: Context, command: Int): PendingIntent {
        val i = Intent(c, PlayerService::class.java).putExtra("command", command)
        return PendingIntent.getService(c, NOTE + command, i, fixed())
    }

    @Suppress("DEPRECATION")
    private fun note(c: Context): Notification {
        val label = c.applicationInfo.loadLabel(c.packageManager).toString()
        val b =
            if (Build.VERSION.SDK_INT >= 26) {
                notifications(c).createNotificationChannel(NotificationChannel(CHANNEL, label, NotificationManager.IMPORTANCE_LOW))
                Notification.Builder(c, CHANNEL)
            } else {
                Notification.Builder(c)
            }
        var count = 0
        val small = ArrayList<Int>()
        fun button(command: Int, icon: Int, text: String) {
            if (!accepts(command)) return
            b.addAction(Notification.Action.Builder(icon, text, press(c, command)).build())
            small.add(count++)
        }
        button(PREVIOUS, android.R.drawable.ic_media_previous, "Previous")
        button(BACK, android.R.drawable.ic_media_rew, "Back")
        if (state == PLAYING) {
            button(PAUSE, android.R.drawable.ic_media_pause, "Pause")
        } else {
            button(PLAY, android.R.drawable.ic_media_play, "Play")
        }
        button(AHEAD, android.R.drawable.ic_media_ff, "Forward")
        button(NEXT, android.R.drawable.ic_media_next, "Next")
        val style = Notification.MediaStyle().setShowActionsInCompactView(*small.take(3).toIntArray())
        session?.let { style.setMediaSession(it.sessionToken) }
        b.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(title.ifEmpty { name.ifEmpty { label } })
            .setContentText(artist)
            .setSubText(name)
            .setLargeIcon(picture)
            .setContentIntent(tap(c))
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setShowWhen(false)
            .setOngoing(state == PLAYING)
            .setStyle(style)
        if (accepts(STOP)) b.setDeleteIntent(press(c, STOP))
        return b.build()
    }

    // While playing: keeps the processor awake, and pauses when the headphones are unplugged.
    private fun awake(on: Boolean) {
        val c = context() ?: return
        if (!on) {
            lock?.release()
            lock = null
            noisy?.let { c.unregisterReceiver(it) }
            noisy = null
            return
        }
        if (lock == null) {
            val l = (c.getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "salam:media")
            l.setReferenceCounted(false)
            l.acquire()
            lock = l
        }
        if (noisy == null) {
            val r =
                object : BroadcastReceiver() {
                    override fun onReceive(context: Context, intent: Intent) = give(PAUSE)
                }
            c.registerReceiver(r, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
            noisy = r
        }
    }

    private fun load(address: String) {
        if (address.isEmpty()) return
        Thread {
            val got =
                try {
                    read(address)?.let { decode(it) }
                } catch (e: Exception) {
                    null
                } catch (e: OutOfMemoryError) {
                    null
                }
            main.post {
                if (got != null && session != null && artwork == address) {
                    picture = got
                    refresh()
                }
            }
        }.start()
    }

    private fun read(address: String): ByteArray? {
        if (address.startsWith("/")) return File(address).inputStream().use { limited(it) }
        if (address.startsWith("file://")) {
            val path = android.net.Uri.parse(address).path ?: return null
            return File(path).inputStream().use { limited(it) }
        }
        if (address.startsWith("data:image/")) {
            val comma = address.indexOf(";base64,")
            return if (comma < 0) null else Base64.decode(address.substring(comma + 8), Base64.DEFAULT)
        }
        if (!address.startsWith("https://") && !address.startsWith("http://")) return null
        val link = URL(address).openConnection() as HttpURLConnection
        link.connectTimeout = 10000
        link.readTimeout = 10000
        return try {
            link.inputStream.use { limited(it) }
        } finally {
            link.disconnect()
        }
    }

    private fun limited(from: InputStream): ByteArray? {
        val out = ByteArrayOutputStream()
        val part = ByteArray(16384)
        while (true) {
            val n = from.read(part)
            if (n < 0) return out.toByteArray()
            if (out.size() + n > PICTURE_BYTES) return null
            out.write(part, 0, n)
        }
    }

    private fun decode(bytes: ByteArray): Bitmap? {
        val o = BitmapFactory.Options()
        o.inJustDecodeBounds = true
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, o)
        if (o.outWidth <= 0 || o.outHeight <= 0) return null
        var step = 1
        while (maxOf(o.outWidth, o.outHeight) / step > PICTURE_SIDE * 2) step *= 2
        o.inJustDecodeBounds = false
        o.inSampleSize = step
        val b = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, o) ?: return null
        val side = maxOf(b.width, b.height)
        if (side <= PICTURE_SIDE) return b
        val w = (b.width * PICTURE_SIDE / side).coerceAtLeast(1)
        val h = (b.height * PICTURE_SIDE / side).coerceAtLeast(1)
        return Bitmap.createScaledBitmap(b, w, h, true)
    }
}

class PlayerService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Session.arrived(this, intent?.getIntExtra("command", 0) ?: 0)
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) = Session.leave()

    override fun onDestroy() {
        Session.gone(this)
        super.onDestroy()
    }
}
