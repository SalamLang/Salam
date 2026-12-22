package ir.salamlang.host

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/** Text to speech and dictation. Every field is guarded by the object lock; engine calls run on the main thread. */
object Speech {
    private class Job(val no: Int, val text: String, val language: String, val voice: String, val rate: Float, val pitch: Float, val volume: Float)

    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsDead = false
    private var job: Job? = null
    private var no = 0
    private var from = 0
    private var at = 0
    private var upTo = 0
    private var sayState = 0
    private var spoken = 0
    private var broken = 0
    private var recognizer: SpeechRecognizer? = null
    private var ear = 0
    private var earState = 0
    private val texts = StringBuilder()
    private const val ASK = 4244
    private var waiting: Pair<Int, String>? = null
    private var sent: String? = null

    private external fun nativeChanged(kind: Int)

    @JvmStatic
    @Synchronized
    fun info(what: Int): Int = when (what) {
        0 -> if (ttsDead || Build.VERSION.SDK_INT < 21) 0 else 1
        1 -> if (Host.activity?.let { SpeechRecognizer.isRecognitionAvailable(it) } == true) 1 else 0
        2 -> sayState
        3 -> spoken
        4 -> broken
        5 -> earState
        else -> 0
    }

    @Synchronized
    private fun ended(id: String?, ok: Boolean) {
        if (id != "$no:$from" || (sayState != 1 && sayState != 2)) return
        val j = job
        if (ok && j != null && upTo < j.text.length) {
            from = upTo
            at = upTo
            main.post { say() }
            return
        }
        job = null
        if (ok) {
            spoken++
            sayState = 0
        } else {
            broken++
            sayState = 4
        }
        nativeChanged(210)
    }

    @Synchronized
    private fun began(id: String?) {
        if (id == "$no:$from" && sayState == 1) {
            sayState = 2
            nativeChanged(210)
        }
    }

    @Synchronized
    private fun reached(id: String?, start: Int) {
        if (id == "$no:$from") at = from + start
    }

    private val progress = object : UtteranceProgressListener() {
        override fun onStart(id: String?) = began(id)

        override fun onDone(id: String?) = ended(id, true)

        @Deprecated("Deprecated in Java")
        override fun onError(id: String?) = ended(id, false)

        override fun onError(id: String?, code: Int) = ended(id, false)

        override fun onRangeStart(id: String?, start: Int, end: Int, frame: Int) = reached(id, start)
    }

    private fun open() {
        val context = Host.activity?.applicationContext ?: return
        if (tts != null) return
        tts = TextToSpeech(context) { status ->
            main.post {
                synchronized(this) {
                    ttsReady = status == TextToSpeech.SUCCESS
                    if (ttsReady) {
                        tts?.setOnUtteranceProgressListener(progress)
                    } else {
                        ttsDead = true
                        if (job != null && (sayState == 1 || sayState == 2 || sayState == 5)) {
                            job = null
                            broken++
                            sayState = 4
                            nativeChanged(210)
                        }
                    }
                    nativeChanged(211)
                }
                say()
            }
        }
    }

    @Synchronized
    private fun say() {
        val engine = tts ?: return
        val j = job ?: return
        if (!ttsReady || (sayState != 1 && sayState != 2)) return
        val key = "$no:$from"
        if (sent == key) return
        sent = key
        if (j.language.isNotEmpty()) engine.language = Locale.forLanguageTag(j.language) else engine.language = Locale.getDefault()
        if (j.voice.isNotEmpty()) engine.voices?.firstOrNull { it.name == j.voice }?.let { engine.voice = it }
        engine.setSpeechRate(j.rate)
        engine.setPitch(j.pitch.coerceAtLeast(0.1f))
        val how = Bundle()
        how.putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, j.volume)
        upTo = piece(j.text, from, TextToSpeech.getMaxSpeechInputLength() - 1)
        val rest = j.text.substring(from, upTo)
        if (engine.speak(rest, TextToSpeech.QUEUE_FLUSH, how, "$no:$from") != TextToSpeech.SUCCESS) ended("$no:$from", false)
    }

    /** The end of the next piece the engine takes: after a space when there is one, never inside a character. */
    private fun piece(text: String, start: Int, most: Int): Int {
        if (text.length - start <= most) return text.length
        val space = text.lastIndexOf(' ', start + most - 1)
        if (space > start) return space + 1
        return if (Character.isLowSurrogate(text[start + most])) start + most - 1 else start + most
    }

    @JvmStatic
    @Synchronized
    fun speak(text: String, language: String, voice: String, rate: Double, pitch: Double, volume: Double): Boolean {
        if (ttsDead || Build.VERSION.SDK_INT < 21 || Host.activity == null) return false
        no++
        from = 0
        at = 0
        job = Job(no, text, language, voice, rate.toFloat(), pitch.toFloat(), volume.toFloat())
        sayState = 1
        val mine = no
        main.post {
            open()
            synchronized(this) { if (mine == no) say() }
        }
        return true
    }

    private fun hush() = main.post { synchronized(this) { if (sayState != 1 && sayState != 2) tts?.stop() } }

    @JvmStatic
    @Synchronized
    fun control(op: Int): Boolean = when (op) {
        0 -> {
            val was = sayState
            no++
            job = null
            sayState = 0
            hush()
            was == 1 || was == 2 || was == 5
        }
        1 -> if (sayState == 1 || sayState == 2) {
            sayState = 5
            from = at
            sent = null
            hush()
            true
        } else {
            false
        }
        2 -> if (sayState == 5 && job != null && !ttsDead) {
            sayState = 1
            main.post { say() }
            true
        } else {
            false
        }
        3 -> if (earState == 1 || earState == 2) {
            if (waiting != null) {
                waiting = null
                ear++
                earState = 0
            } else {
                earState = 1
                val mine = ear
                main.post { if (mine == current()) recognizer?.stopListening() }
                main.postDelayed({ giveUp(mine) }, 6000)
            }
            true
        } else {
            false
        }
        4 -> {
            val was = earState
            ear++
            earState = 0
            waiting = null
            texts.setLength(0)
            main.post { close() }
            was == 1 || was == 2
        }
        else -> false
    }

    @Synchronized
    private fun current() = ear

    /** Ends a stopped session whose last text never came. */
    private fun giveUp(mine: Int) {
        synchronized(this) {
            if (mine != ear || earState != 1) return
            earTo(mine, 0)
            ear++
        }
        close()
    }

    private fun close() {
        val old = recognizer ?: return
        recognizer = null
        old.setRecognitionListener(null)
        old.cancel()
        old.destroy()
    }

    @Synchronized
    private fun earTo(mine: Int, state: Int) {
        if (mine != ear || earState == 3 || earState == 4) return
        earState = state
        nativeChanged(212)
    }

    @Synchronized
    private fun heard(mine: Int, found: Bundle?, final: Boolean) {
        val text = found?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim().orEmpty()
        if (mine != ear || text.isEmpty()) return
        texts.append(if (final) '1' else '0').append(text).append('\u001e')
        nativeChanged(213)
    }

    private class Ear(val mine: Int) : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) = earTo(mine, 2)

        override fun onBeginningOfSpeech() {}

        override fun onRmsChanged(level: Float) {}

        override fun onBufferReceived(buffer: ByteArray?) {}

        override fun onEndOfSpeech() {}

        override fun onEvent(kind: Int, params: Bundle?) {}

        override fun onPartialResults(found: Bundle?) = heard(mine, found, false)

        override fun onResults(found: Bundle?) {
            heard(mine, found, true)
            earTo(mine, 0)
            release(mine)
        }

        override fun onError(code: Int) {
            earTo(
                mine,
                when (code) {
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> 3
                    SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> 0
                    else -> 4
                },
            )
            release(mine)
        }
    }

    /** Destroys the recognizer of a session that ended, never a newer one. Runs on the main thread. */
    private fun release(mine: Int) {
        if (mine == current()) close()
    }

    @JvmStatic
    @Synchronized
    fun listen(language: String): Boolean {
        val activity = Host.activity ?: return false
        ear++
        texts.setLength(0)
        if (Build.VERSION.SDK_INT >= 23 && activity.checkSelfPermission("android.permission.RECORD_AUDIO") != PackageManager.PERMISSION_GRANTED) {
            earState = 1
            waiting = ear to language
            if (!Host.permRequest("microphone", ASK)) {
                waiting = null
                earState = 0
                return false
            }
            if (waiting != null && activity.checkSelfPermission("android.permission.RECORD_AUDIO") == PackageManager.PERMISSION_GRANTED) {
                waiting = null
                hear(ear, language)
            }
            return true
        }
        hear(ear, language)
        return true
    }

    /** The answer to the microphone question, from the activity. */
    @JvmStatic
    @Synchronized
    fun permission(code: Int, results: IntArray) {
        val (mine, language) = waiting ?: return
        if (code != ASK) return
        waiting = null
        if (mine != ear || earState != 1) return
        when (results.firstOrNull()) {
            PackageManager.PERMISSION_GRANTED -> hear(mine, language)
            null -> earTo(mine, 4)
            else -> earTo(mine, 3)
        }
    }

    private fun hear(mine: Int, language: String) {
        val activity = Host.activity ?: return earTo(mine, 4)
        earState = 1
        main.post {
            close()
            if (mine == current()) {
                val ask = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                ask.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                ask.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                ask.putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
                if (language.isNotEmpty()) ask.putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
                val r = SpeechRecognizer.createSpeechRecognizer(activity)
                recognizer = r
                r.setRecognitionListener(Ear(mine))
                r.startListening(ask)
            }
        }
    }

    @JvmStatic
    @Synchronized
    fun text(what: Int): String {
        if (what == 1) {
            val out = texts.toString()
            texts.setLength(0)
            return out
        }
        if (Build.VERSION.SDK_INT < 21) return ""
        if (tts == null) main.post { open() }
        if (!ttsReady) return ""
        val list = runCatching { tts?.voices }.getOrNull() ?: return ""
        return list.joinToString("") { it.name + "\u001f" + it.name + "\u001f" + it.locale.toLanguageTag() + "\u001e" }
    }
}
