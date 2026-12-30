package ir.salamlang.host

import android.app.Activity
import android.content.Intent
import android.nfc.NdefMessage
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.nfc.tech.Ndef
import android.nfc.tech.NdefFormatable
import android.nfc.tech.NfcA
import android.nfc.tech.TagTechnology
import android.os.Build

@android.annotation.TargetApi(19)
object Nfc {
    private const val EVENT = 150

    private const val IDLE = 0
    private const val RUNNING = 1
    private const val FAILED = 5

    private const val WRITE_IDLE = 0
    private const val WRITE_WAITING = 1
    private const val WRITE_READY = 2
    private const val WRITE_READ_ONLY = 3
    private const val WRITE_TOO_SMALL = 4
    private const val WRITE_FAILED = 5

    private val lock = Any()
    private var generation = 0
    private var state = IDLE
    private var writeState = WRITE_IDLE
    private var message: NdefMessage? = null
    private var sequence = 0
    private var last = ""

    private var raw = false
    private var link: TagTechnology? = null
    private var busy = false
    private var answers = 0
    private var answer = ""

    // All talk with a raw tag happens here, one call at a time.
    private val worker by lazy { java.util.concurrent.Executors.newSingleThreadExecutor() }

    private fun adapter(): NfcAdapter? {
        val a = Host.activity ?: return null
        if (Build.VERSION.SDK_INT < 19) return null
        return try {
            NfcAdapter.getDefaultAdapter(a)
        } catch (e: Exception) {
            null
        }
    }

    @JvmStatic
    fun status(): Int {
        val n = adapter() ?: return 0
        return if (n.isEnabled) 2 else 1
    }

    @JvmStatic
    fun state(): Int = synchronized(lock) { state }

    @JvmStatic
    fun writeState(): Int = synchronized(lock) { writeState }

    @JvmStatic
    fun tag(): String = synchronized(lock) { last }

    @JvmStatic
    fun settings(): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 16) return false
        return try {
            a.startActivity(Intent(android.provider.Settings.ACTION_NFC_SETTINGS))
            true
        } catch (e: Exception) {
            false
        }
    }

    /* The system turns reader mode off while the activity is paused and on again when it resumes. */
    @JvmStatic
    fun start(): Boolean = begin(false)

    @JvmStatic
    fun startRaw(): Boolean = begin(true)

    private fun begin(rawTags: Boolean): Boolean {
        val a = Host.activity ?: return false
        val n = adapter() ?: return false
        if (!n.isEnabled) return false
        val gen =
            synchronized(lock) {
                state = RUNNING
                writeState = WRITE_IDLE
                message = null
                raw = rawTags
                busy = false
                ++generation
            }
        val flags =
            NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_B or
                NfcAdapter.FLAG_READER_NFC_F or NfcAdapter.FLAG_READER_NFC_V or
                if (rawTags) NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK else 0
        a.runOnUiThread {
            if (!live(gen)) return@runOnUiThread
            try {
                n.enableReaderMode(a, { t -> found(gen, t) }, flags, null)
            } catch (e: Exception) {
                synchronized(lock) {
                    if (generation == gen) {
                        state = FAILED
                        if (writeState == WRITE_WAITING) writeState = WRITE_FAILED
                    }
                }
                Host.nativeDevice(EVENT)
            }
        }
        return true
    }

    @JvmStatic
    fun stop(): Boolean {
        val a = Host.activity
        val gen =
            synchronized(lock) {
                state = IDLE
                message = null
                if (writeState == WRITE_WAITING) writeState = WRITE_IDLE
                raw = false
                busy = false
                ++generation
            }
        worker.execute { unlink(true) }
        val n = adapter()
        if (a != null && n != null) {
            a.runOnUiThread {
                if (synchronized(lock) { generation == gen }) disable(a, n)
            }
        }
        return true
    }

    private fun disable(a: Activity, n: NfcAdapter) {
        try {
            n.disableReaderMode(a)
        } catch (e: Exception) {
            return
        }
    }

    @JvmStatic
    fun write(hex: String): Boolean {
        val m =
            try {
                NdefMessage(bytes(hex))
            } catch (e: Exception) {
                return false
            }
        synchronized(lock) {
            if (state != RUNNING) return false
            message = m
            writeState = WRITE_WAITING
        }
        return true
    }

    @JvmStatic
    fun response(): String = synchronized(lock) { answer }

    @JvmStatic
    fun transceive(hex: String): Boolean {
        val data =
            try {
                bytes(hex)
            } catch (e: Exception) {
                return false
            }
        val gen =
            synchronized(lock) {
                if (state != RUNNING || !raw || link == null || busy) return false
                busy = true
                generation
            }
        worker.execute {
            val reply =
                try {
                    when (val t = synchronized(lock) { link }) {
                        is IsoDep -> t.transceive(data)
                        is NfcA -> t.transceive(data)
                        else -> null
                    }
                } catch (e: Exception) {
                    null
                }
            synchronized(lock) {
                if (generation != gen) return@execute
                busy = false
                answers++
                answer = answers.toString() + "\u001f" + (if (reply != null) "1" else "0") + "\u001f" + (if (reply != null) hex(reply) else "")
            }
            Host.nativeDevice(EVENT)
        }
        return true
    }

    private fun unlink(ignore: Boolean) {
        val old =
            synchronized(lock) {
                val t = link
                link = null
                t
            } ?: return
        try {
            old.close()
        } catch (e: Exception) {
        }
        if (ignore) release(old.tag)
    }

    // Keeps the tag connected so that transceive can reach it.
    private fun open(gen: Int, tag: Tag) {
        unlink(false)
        if (!live(gen)) return
        val t: TagTechnology? = IsoDep.get(tag) ?: NfcA.get(tag)
        if (t != null) {
            try {
                t.connect()
                if (t is IsoDep) t.timeout = 5000
            } catch (e: Exception) {
                return
            }
        }
        val text =
            try {
                describe(tag, null)
            } catch (e: Exception) {
                return
            }
        synchronized(lock) {
            if (generation == gen && state == RUNNING) {
                link = t
                sequence++
                last = sequence.toString() + "\u001f" + text
            }
        }
        if (live(gen)) Host.nativeDevice(EVENT)
    }

    private fun live(gen: Int): Boolean = synchronized(lock) { generation == gen && state == RUNNING }

    private fun bytes(hex: String): ByteArray = ByteArray(hex.length / 2) { hex.substring(it * 2, it * 2 + 2).toInt(16).toByte() }

    private fun hex(data: ByteArray): String {
        val out = StringBuilder(data.size * 2)
        for (b in data) {
            val v = b.toInt() and 255
            out.append("0123456789abcdef"[v shr 4]).append("0123456789abcdef"[v and 15])
        }
        return out.toString()
    }

    private fun found(gen: Int, tag: Tag) {
        if (synchronized(lock) { raw && generation == gen }) {
            worker.execute { open(gen, tag) }
            return
        }
        val m = synchronized(lock) { if (generation == gen && state == RUNNING) message else return }
        val written = if (m != null) put(tag, m) else WRITE_IDLE
        val text =
            try {
                describe(tag, if (written == WRITE_READY) m else null)
            } catch (e: Exception) {
                null
            }
        release(tag)
        synchronized(lock) {
            if (generation != gen || state != RUNNING) return
            if (m != null && message === m) {
                message = null
                writeState = written
            }
            if (text != null) {
                sequence++
                last = sequence.toString() + "\u001f" + text
            }
        }
        Host.nativeDevice(EVENT)
    }

    /* The tag is still in the field: without this the system opens it in another app once reader mode ends. */
    private fun release(tag: Tag) {
        if (Build.VERSION.SDK_INT < 24) return
        try {
            adapter()?.ignore(tag, 1000, null, null)
        } catch (e: Exception) {
            return
        }
    }

    private fun describe(tag: Tag, written: NdefMessage?): String {
        val ndef = Ndef.get(tag)
        val blank = NdefFormatable.get(tag) != null
        val m = written ?: ndef?.cachedNdefMessage
        return listOf(
            hex(tag.id ?: ByteArray(0)),
            if (ndef?.isWritable ?: blank) "1" else "0",
            (ndef?.maxSize ?: 0).toString(),
            tag.techList.joinToString(",") { it.substringAfterLast('.') },
            if (m != null) hex(m.toByteArray()) else "",
        ).joinToString("\u001f")
    }

    private fun put(tag: Tag, m: NdefMessage): Int {
        val ndef = Ndef.get(tag)
        try {
            if (ndef == null) {
                val f = NdefFormatable.get(tag) ?: return WRITE_FAILED
                f.use {
                    it.connect()
                    it.format(m)
                }
                return WRITE_READY
            }
            if (!ndef.isWritable) return WRITE_READ_ONLY
            if (m.toByteArray().size > ndef.maxSize) return WRITE_TOO_SMALL
            ndef.use {
                it.connect()
                it.writeNdefMessage(m)
            }
            return WRITE_READY
        } catch (e: Exception) {
            return WRITE_FAILED
        }
    }
}
