package ir.salamlang.host

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioRouting
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import java.util.concurrent.atomic.AtomicReference

object Audio {
    private const val ROUTE_DEFAULT = 0
    private const val ROUTE_SPEAKER = 1
    private const val ROUTE_EARPIECE = 2
    private const val ROUTE_HEADSET = 3
    private const val ROUTE_BLUETOOTH = 4
    private const val FAILED = 4

    @JvmStatic external fun nativeCaptured(data: ShortArray, n: Int)

    @JvmStatic external fun nativePull(data: ShortArray, n: Int): Int

    @JvmStatic external fun nativeState(playback: Int, state: Int)

    @JvmStatic external fun nativeRoute()

    @JvmStatic external fun nativeInterrupted(on: Int)

    private val lock = Object()

    // Each stream thread runs until its number is no longer the current one,
    // so a thread that outlives the wait in stop never joins the next stream.
    @Volatile private var captureRun = 0

    @Volatile private var playRun = 0

    private var captureThread: Thread? = null
    private var playThread: Thread? = null
    private var voiceCapture = false
    private var voicePlay = false
    private var routeSet = ROUTE_DEFAULT

    private val playTrack = AtomicReference<AudioTrack?>(null)
    private var listening = false
    private var deviceCallback: Any? = null
    private var focusRequest: Any? = null

    @Volatile private var focusListener: AudioManager.OnAudioFocusChangeListener? = null

    private fun manager(): AudioManager? = Host.activity?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    private fun channelIn(channels: Int): Int =
        if (channels == 2) AudioFormat.CHANNEL_IN_STEREO else AudioFormat.CHANNEL_IN_MONO

    private fun channelOut(channels: Int): Int =
        if (channels == 2) AudioFormat.CHANNEL_OUT_STEREO else AudioFormat.CHANNEL_OUT_MONO

    private fun granted(): Boolean {
        val a = Host.activity ?: return false
        return Build.VERSION.SDK_INT < 23 ||
            a.checkSelfPermission("android.permission.RECORD_AUDIO") == android.content.pm.PackageManager.PERMISSION_GRANTED
    }

    @JvmStatic
    fun captureStart(rate: Int, channels: Int, voice: Int): Int {
        synchronized(lock) {
            stopCapture()
            if (Build.VERSION.SDK_INT < 21) return 0
            if (!granted()) return -1
            val am = manager() ?: return 0
            val format = AudioFormat.ENCODING_PCM_16BIT
            val min = AudioRecord.getMinBufferSize(rate, channelIn(channels), format)
            if (min <= 0) return 0
            val frame = rate / 100 * channels
            val source = if (voice != 0) MediaRecorder.AudioSource.VOICE_COMMUNICATION else MediaRecorder.AudioSource.MIC
            val rec = try {
                AudioRecord(source, rate, channelIn(channels), format, maxOf(min, frame * 2 * 4))
            } catch (e: Exception) {
                return 0
            }
            if (rec.state != AudioRecord.STATE_INITIALIZED) {
                rec.release()
                return 0
            }
            if (voice != 0) {
                val id = rec.audioSessionId
                try {
                    if (AcousticEchoCanceler.isAvailable()) AcousticEchoCanceler.create(id)?.enabled = true
                    if (NoiseSuppressor.isAvailable()) NoiseSuppressor.create(id)?.enabled = true
                    if (AutomaticGainControl.isAvailable()) AutomaticGainControl.create(id)?.enabled = true
                } catch (e: Exception) {
                }
            }
            try {
                rec.startRecording()
            } catch (e: Exception) {
                rec.release()
                return 0
            }
            if (rec.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                rec.release()
                return 0
            }
            voiceCapture = voice != 0
            updateMode(am)
            listen(am)
            reapplyRoute(am)
            // Without playback nobody holds a focus whose return would clear it.
            if (focusListener == null) nativeInterrupted(0)
            val run = captureRun
            val t = Thread({
                Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
                val buf = ShortArray(frame)
                while (captureRun == run) {
                    val n = rec.read(buf, 0, buf.size)
                    if (captureRun != run) break
                    if (n > 0) {
                        nativeCaptured(buf, n)
                    } else if (n < 0) {
                        nativeState(0, FAILED)
                        break
                    }
                }
                try {
                    rec.stop()
                } catch (e: Exception) {
                }
                rec.release()
            }, "salam-audio-in")
            captureThread = t
            t.start()
            return 1
        }
    }

    private fun stopCapture() {
        captureRun++
        captureThread?.join(1000)
        captureThread = null
        voiceCapture = false
    }

    @JvmStatic
    fun captureStop() {
        synchronized(lock) {
            stopCapture()
            manager()?.let { updateMode(it) }
        }
    }

    @android.annotation.TargetApi(26)
    private fun quickTrack(attrs: AudioAttributes, fmt: AudioFormat, size: Int): AudioTrack =
        AudioTrack.Builder()
            .setAudioAttributes(attrs)
            .setAudioFormat(fmt)
            .setBufferSizeInBytes(size)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
            .build()

    @JvmStatic
    fun playStart(rate: Int, channels: Int, voice: Int): Int {
        synchronized(lock) {
            stopPlay()
            if (Build.VERSION.SDK_INT < 21) return 0
            val am = manager() ?: return 0
            val format = AudioFormat.ENCODING_PCM_16BIT
            val min = AudioTrack.getMinBufferSize(rate, channelOut(channels), format)
            if (min <= 0) return 0
            val frame = rate / 100 * channels
            // 1 is a call, 2 the short sounds of a game: quick, and together with the music of other apps.
            val quick = voice == 2
            val usage =
                when (voice) {
                    1 -> AudioAttributes.USAGE_VOICE_COMMUNICATION
                    2 -> AudioAttributes.USAGE_GAME
                    else -> AudioAttributes.USAGE_MEDIA
                }
            val content =
                when (voice) {
                    1 -> AudioAttributes.CONTENT_TYPE_SPEECH
                    2 -> AudioAttributes.CONTENT_TYPE_SONIFICATION
                    else -> AudioAttributes.CONTENT_TYPE_MUSIC
                }
            val attrs = AudioAttributes.Builder().setUsage(usage).setContentType(content).build()
            val fmt = AudioFormat.Builder()
                .setSampleRate(rate)
                .setEncoding(format)
                .setChannelMask(channelOut(channels))
                .build()
            val track = try {
                if (quick && Build.VERSION.SDK_INT >= 26) {
                    quickTrack(attrs, fmt, min)
                } else {
                    AudioTrack(attrs, fmt, maxOf(min, frame * 2 * 2), AudioTrack.MODE_STREAM, AudioManager.AUDIO_SESSION_ID_GENERATE)
                }
            } catch (e: Exception) {
                return 0
            }
            if (track.state != AudioTrack.STATE_INITIALIZED) {
                track.release()
                return 0
            }
            try {
                track.play()
            } catch (e: Exception) {
                track.release()
                return 0
            }
            voicePlay = voice == 1
            playTrack.set(track)
            updateMode(am)
            listen(am)
            if (!quick) requestFocus(am, attrs)
            reapplyRoute(am)
            if (Build.VERSION.SDK_INT >= 24) {
                track.addOnRoutingChangedListener(
                    AudioRouting.OnRoutingChangedListener { nativeRoute() },
                    Handler(Looper.getMainLooper()),
                )
            }
            val run = playRun
            val t = Thread({
                Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
                val buf = ShortArray(frame)
                while (playRun == run) {
                    nativePull(buf, buf.size)
                    val w = track.write(buf, 0, buf.size)
                    if (w < 0) {
                        if (playRun == run) nativeState(1, FAILED)
                        break
                    }
                }
                try {
                    track.stop()
                } catch (e: Exception) {
                }
                // A newer stream may have taken the place already.
                playTrack.compareAndSet(track, null)
                track.release()
            }, "salam-audio-out")
            playThread = t
            t.start()
            return 1
        }
    }

    private fun stopPlay() {
        playRun++
        playTrack.set(null)
        playThread?.join(1000)
        playThread = null
        voicePlay = false
    }

    @JvmStatic
    fun playStop() {
        synchronized(lock) {
            stopPlay()
            manager()?.let {
                abandonFocus(it)
                updateMode(it)
            }
        }
    }

    private fun updateMode(am: AudioManager) {
        try {
            am.mode = if (voiceCapture || voicePlay) AudioManager.MODE_IN_COMMUNICATION else AudioManager.MODE_NORMAL
        } catch (e: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun requestFocus(am: AudioManager, attrs: AudioAttributes) {
        if (focusListener != null) return
        val l = object : AudioManager.OnAudioFocusChangeListener {
            override fun onAudioFocusChange(change: Int) {
                synchronized(lock) {
                    if (focusListener !== this) return
                    when (change) {
                        AudioManager.AUDIOFOCUS_LOSS, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> nativeInterrupted(1)
                        AudioManager.AUDIOFOCUS_GAIN -> nativeInterrupted(0)
                    }
                }
            }
        }
        focusListener = l
        val got = if (Build.VERSION.SDK_INT >= 26) {
            val req = android.media.AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(l)
                .build()
            focusRequest = req
            am.requestAudioFocus(req)
        } else {
            val stream = if (voicePlay) AudioManager.STREAM_VOICE_CALL else AudioManager.STREAM_MUSIC
            am.requestAudioFocus(l, stream, AudioManager.AUDIOFOCUS_GAIN)
        }
        if (got == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) nativeInterrupted(0)
    }

    @Suppress("DEPRECATION")
    private fun abandonFocus(am: AudioManager) {
        val l = focusListener ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            (focusRequest as? android.media.AudioFocusRequest)?.let { am.abandonAudioFocusRequest(it) }
        } else {
            am.abandonAudioFocus(l)
        }
        focusListener = null
        focusRequest = null
        // The focus gain that would end an interruption never arrives now.
        nativeInterrupted(0)
    }

    private fun listen(am: AudioManager) {
        if (listening || Build.VERSION.SDK_INT < 23) return
        listening = true
        val cb = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>?) {
                synchronized(lock) {
                    val media = mediaTrack()
                    if (media != null && routeSet != ROUTE_DEFAULT) {
                        try {
                            routeMedia(am, media, routeSet)
                        } catch (e: Exception) {
                        }
                    }
                }
                nativeRoute()
            }

            override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>?) {
                nativeRoute()
            }
        }
        deviceCallback = cb
        am.registerAudioDeviceCallback(cb, null)
    }

    private fun typeRoute(type: Int): Int =
        when (type) {
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> ROUTE_SPEAKER
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> ROUTE_EARPIECE
            AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES, AudioDeviceInfo.TYPE_USB_HEADSET -> ROUTE_HEADSET
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_BLE_HEADSET, AudioDeviceInfo.TYPE_BLE_SPEAKER -> ROUTE_BLUETOOTH
            else -> ROUTE_DEFAULT
        }

    private fun wanted(route: Int): IntArray =
        when (route) {
            ROUTE_SPEAKER -> intArrayOf(AudioDeviceInfo.TYPE_BUILTIN_SPEAKER)
            ROUTE_EARPIECE -> intArrayOf(AudioDeviceInfo.TYPE_BUILTIN_EARPIECE)
            ROUTE_HEADSET -> intArrayOf(AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES, AudioDeviceInfo.TYPE_USB_HEADSET)
            ROUTE_BLUETOOTH -> intArrayOf(AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_BLE_HEADSET)
            else -> intArrayOf()
        }

    private fun wantedMedia(route: Int): IntArray =
        if (route == ROUTE_BLUETOOTH) {
            intArrayOf(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_BLE_HEADSET, AudioDeviceInfo.TYPE_BLE_SPEAKER)
        } else {
            wanted(route)
        }

    // The playing stream when it is media, which the communication device does
    // not move.
    private fun mediaTrack(): AudioTrack? = if (voicePlay || Build.VERSION.SDK_INT < 23) null else playTrack.get()

    private fun mediaOutput(am: AudioManager, route: Int): AudioDeviceInfo? {
        if (Build.VERSION.SDK_INT < 23) return null
        val types = wantedMedia(route)
        return am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull { types.contains(it.type) }
    }

    private fun routeMedia(am: AudioManager, track: AudioTrack, route: Int): Boolean {
        if (Build.VERSION.SDK_INT < 23) return false
        if (route == ROUTE_DEFAULT) return track.setPreferredDevice(null)
        val dev = mediaOutput(am, route) ?: return false
        return track.setPreferredDevice(dev)
    }

    @Suppress("DEPRECATION")
    private fun routeCommunication(am: AudioManager, route: Int): Boolean {
        if (Build.VERSION.SDK_INT >= 31) {
            if (route == ROUTE_DEFAULT) {
                am.clearCommunicationDevice()
                return true
            }
            val types = wanted(route)
            val dev = am.availableCommunicationDevices.firstOrNull { types.contains(it.type) } ?: return false
            return am.setCommunicationDevice(dev)
        }
        if (route != ROUTE_BLUETOOTH && am.isBluetoothScoOn) {
            am.isBluetoothScoOn = false
            am.stopBluetoothSco()
        }
        when (route) {
            ROUTE_SPEAKER -> am.isSpeakerphoneOn = true
            ROUTE_BLUETOOTH -> {
                if (!am.isBluetoothScoAvailableOffCall) return false
                am.isSpeakerphoneOn = false
                am.startBluetoothSco()
                am.isBluetoothScoOn = true
            }
            else -> am.isSpeakerphoneOn = false
        }
        return true
    }

    private fun reapplyRoute(am: AudioManager) {
        if (routeSet == ROUTE_DEFAULT) return
        try {
            val media = mediaTrack()
            if (media != null) {
                routeMedia(am, media, routeSet)
                routeCommunication(am, if (voiceCapture) routeSet else ROUTE_DEFAULT)
            } else if (voiceCapture || voicePlay) {
                routeCommunication(am, routeSet)
            }
        } catch (e: Exception) {
        }
    }

    @JvmStatic
    fun route(route: Int): Boolean {
        val am = manager() ?: return false
        return try {
            synchronized(lock) {
                val media = mediaTrack()
                if (media != null && voiceCapture) {
                    // The microphone moves even when media has no such output.
                    if (!routeCommunication(am, route)) return false
                    if (!routeMedia(am, media, route)) routeMedia(am, media, ROUTE_DEFAULT)
                } else if (media != null) {
                    if (!routeMedia(am, media, route)) return false
                    routeCommunication(am, ROUTE_DEFAULT)
                } else if (!routeCommunication(am, route)) {
                    // With nothing open the route is kept for the next stream.
                    if (voiceCapture || voicePlay || mediaOutput(am, route) == null) return false
                }
                routeSet = route
            }
            nativeRoute()
            true
        } catch (e: Exception) {
            false
        }
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun currentRoute(): Int {
        val am = manager() ?: return ROUTE_DEFAULT
        return try {
            val media = mediaTrack()
            if (media != null && Build.VERSION.SDK_INT >= 23) {
                val routed = media.routedDevice
                if (routed != null) return typeRoute(routed.type)
            }
            if (Build.VERSION.SDK_INT >= 31) {
                val dev = am.communicationDevice
                if (dev != null && (voiceCapture || voicePlay || routeSet != ROUTE_DEFAULT)) return typeRoute(dev.type)
            }
            if (am.isBluetoothScoOn) return ROUTE_BLUETOOTH
            if (am.isSpeakerphoneOn) return ROUTE_SPEAKER
            if (Build.VERSION.SDK_INT >= 23) {
                val outs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                if (outs.any { typeRoute(it.type) == ROUTE_HEADSET }) return ROUTE_HEADSET
                if (outs.any { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }) return ROUTE_BLUETOOTH
            } else if (am.isWiredHeadsetOn) {
                return ROUTE_HEADSET
            }
            if (am.mode == AudioManager.MODE_IN_COMMUNICATION) ROUTE_EARPIECE else ROUTE_SPEAKER
        } catch (e: Exception) {
            ROUTE_DEFAULT
        }
    }
}
