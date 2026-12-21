package ir.salamlang.host

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import java.io.File
import java.io.IOException

object Launcher {
    private const val SHARE = 230
    private const val SHORTCUT = 231
    private const val MAX_FILES = 20
    private const val MAX_BYTES = 100L * 1024 * 1024
    private const val TAKEN = "salam_taken"
    private const val LINK = "salam_shortcut"

    private val lock = Any()
    private var gen = 0
    private var shares = 0
    private var record = ""
    private var folder: File? = null
    private var swept = false
    private var opened = 0
    private var shortcut = ""

    private fun root(a: Activity): File = File(a.cacheDir, "shared")

    private fun live(g: Int): Boolean = synchronized(lock) { g == gen }

    /* The surface comes back with the same intent, and the recent apps list starts the app with the old one. */
    fun onIntent(a: Activity, intent: Intent?) {
        if (intent == null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        try {
            if (intent.getBooleanExtra(TAKEN, false)) return
            val link = intent.getStringExtra(LINK)
            if (link != null) {
                synchronized(lock) {
                    shortcut = plain(link, 1000)
                    opened++
                }
                Host.nativeDevice(SHORTCUT)
            } else if (intent.action == Intent.ACTION_SEND || intent.action == Intent.ACTION_SEND_MULTIPLE) {
                receive(a, intent)
            } else {
                return
            }
            intent.putExtra(TAKEN, true)
        } catch (e: RuntimeException) {
            /* extras of another app that cannot be read */
        }
    }

    private fun receive(a: Activity, intent: Intent) {
        val title = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT) ?: intent.getCharSequenceExtra(Intent.EXTRA_TITLE) ?: ""
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT) ?: ""
        val head = plain(title, 1000) + "\u001f" + plain(text, 100000) + "\u001f\u001f"
        val uris = streams(intent)
        if (title.isEmpty() && text.isEmpty() && uris.isEmpty()) return
        val g = synchronized(lock) { ++gen }
        Thread { finish(a, g, head, uris) }.start()
    }

    @Suppress("DEPRECATION")
    private fun streams(intent: Intent): List<Uri> {
        if (intent.action == Intent.ACTION_SEND) {
            return listOfNotNull(intent.getParcelableExtra<android.os.Parcelable>(Intent.EXTRA_STREAM) as? Uri)
        }
        return intent.getParcelableArrayListExtra<android.os.Parcelable>(Intent.EXTRA_STREAM)?.filterIsInstance<Uri>() ?: emptyList()
    }

    private fun finish(a: Activity, g: Int, head: String, uris: List<Uri>) {
        val top = root(a)
        synchronized(lock) {
            if (!swept) {
                swept = true
                top.deleteRecursively()
            }
        }
        val dir = File(top, System.currentTimeMillis().toString() + "_" + g)
        val list = ArrayList<String>()
        var skipped = 0
        var room = MAX_BYTES
        for (uri in uris) {
            if (!live(g)) break
            val out = File(dir, list.size.toString())
            try {
                if (list.size >= MAX_FILES) throw IOException("too many")
                if (!dir.isDirectory && !dir.mkdirs()) throw IOException("no cache")
                val one = copy(a, g, uri, out, room)
                room -= one.second
                list.add(one.first)
            } catch (e: Exception) {
                out.delete()
                skipped++
            }
        }
        val old: File?
        synchronized(lock) {
            if (g != gen) {
                dir.deleteRecursively()
                return
            }
            old = folder
            folder = dir
            record = (listOf(head + skipped) + list).joinToString("\u001e")
            shares++
        }
        old?.deleteRecursively()
        Host.nativeDevice(SHARE)
    }

    /* Another app names the file: never let it point back at this app's own files. */
    private fun foreign(a: Activity, uri: Uri): Boolean =
        uri.scheme == ContentResolver.SCHEME_CONTENT &&
            (uri.authority ?: "").substringAfterLast('@') != a.packageName + ".salamfiles"

    private fun copy(a: Activity, g: Int, uri: Uri, out: File, room: Long): Pair<String, Long> {
        if (!foreign(a, uri)) throw IOException("bad uri")
        val r = a.contentResolver
        val mime = plain(r.getType(uri) ?: "", 127)
        val name = plain(displayName(r, uri), 1000)
        val file = File(out.path + extension(mime))
        var total = 0L
        try {
            val input = r.openInputStream(uri) ?: throw IOException("no stream")
            input.use { i ->
                file.outputStream().use { o ->
                    val buffer = ByteArray(65536)
                    while (true) {
                        val n = i.read(buffer)
                        if (n < 0) break
                        total += n
                        if (total > room || !live(g)) throw IOException("too large")
                        o.write(buffer, 0, n)
                    }
                }
            }
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        return Pair(file.absolutePath + "\u001f" + name + "\u001f" + mime + "\u001f" + total, total)
    }

    private fun displayName(r: ContentResolver, uri: Uri): String {
        val c = r.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null) ?: return ""
        try {
            return if (c.moveToFirst()) c.getString(0) ?: "" else ""
        } finally {
            c.close()
        }
    }

    private fun extension(mime: String): String {
        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: ""
        return if (ext.length in 1..8 && ext.all { it in 'a'..'z' || it in '0'..'9' }) ".$ext" else ""
    }

    private fun plain(text: CharSequence, most: Int): String =
        text.subSequence(0, minOf(text.length, most)).toString().filter { it != '\u0000' && it != '\u001e' && it != '\u001f' }

    @JvmStatic
    fun count(what: Int): Int = synchronized(lock) { if (what == 0) shares else opened }

    @JvmStatic
    fun text(what: Int): String = synchronized(lock) { if (what == 0) record else shortcut }

    @JvmStatic
    fun clear() {
        val old =
            synchronized(lock) {
                val dir = folder
                folder = null
                record = ""
                dir
            }
        old?.deleteRecursively()
    }

    @JvmStatic
    fun hasShortcuts(): Boolean = Build.VERSION.SDK_INT >= 25

    /* One record per shortcut: link, label. An empty list takes all of them away. */
    @JvmStatic
    fun setShortcuts(list: String): Boolean {
        val a = Host.activity ?: return false
        return Build.VERSION.SDK_INT >= 25 && publish(a, list)
    }

    @android.annotation.TargetApi(25)
    private fun publish(a: Activity, list: String): Boolean {
        try {
            val manager = a.getSystemService(ShortcutManager::class.java) ?: return false
            val rows = list.split('\u001e').map { it.split('\u001f') }.filter { it.size == 2 && it[0].isNotEmpty() && it[1].isNotBlank() }
            val icon = a.applicationInfo.icon
            val all =
                rows.distinctBy { it[0] }.take(minOf(4, manager.maxShortcutCountPerActivity)).mapIndexed { i, row ->
                    val open = Intent(Intent.ACTION_VIEW).setClass(a, a.javaClass).putExtra(LINK, row[0])
                    val one = ShortcutInfo.Builder(a, row[0]).setShortLabel(row[1]).setRank(i).setIntent(open)
                    if (icon != 0) one.setIcon(Icon.createWithResource(a, icon))
                    one.build()
                }
            return manager.setDynamicShortcuts(all)
        } catch (e: RuntimeException) {
            return false
        }
    }
}
