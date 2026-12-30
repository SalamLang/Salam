package ir.salamlang.host

import android.app.Activity
import android.content.ContentResolver
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream

object Files {
    private const val EVENT = 170
    private const val PICK = 4300
    private const val SAVE = 4400
    private const val SLOTS = 64

    private const val IDLE = 0
    private const val WAITING = 1
    private const val READY = 2
    private const val CANCELLED = 3
    private const val DENIED = 4
    private const val FAILED = 5

    private const val WRITE = "android.permission.WRITE_EXTERNAL_STORAGE"

    private class Job(val gen: Int, val path: String, val name: String, val mime: String)

    private val lock = Any()
    private var pickGen = 0
    private var pickState = IDLE
    private var records = ""
    private var saveGen = 0
    private var saveState = IDLE
    private var job: Job? = null
    private var swept = false
    private var treeGen = -1
    private var folderGen = 0
    private var folderState = IDLE
    private var entryRecords = ""

    private fun pickLive(gen: Int): Boolean = synchronized(lock) { pickGen == gen && pickState == WAITING }

    private fun saveLive(gen: Int): Boolean = synchronized(lock) { saveGen == gen && saveState == WAITING }

    private fun finishPick(gen: Int, state: Int, list: String): Boolean {
        synchronized(lock) {
            if (pickGen != gen || pickState != WAITING) return false
            pickState = state
            records = list
        }
        Host.nativeDevice(EVENT)
        return true
    }

    private fun finishSave(gen: Int, state: Int) {
        synchronized(lock) {
            if (saveGen != gen || saveState != WAITING) return
            saveState = state
            job = null
        }
        Host.nativeDevice(EVENT)
    }

    private fun beginSave(path: String, name: String, mime: String): Job? =
        synchronized(lock) {
            if (saveState == WAITING) {
                null
            } else {
                saveState = WAITING
                saveGen++
                Job(saveGen, path, name, mime).also { job = it }
            }
        }

    private fun pickedDir(a: Activity): File = File(a.cacheDir, "picked")

    @JvmStatic
    fun pickState(): Int = synchronized(lock) { pickState }

    @JvmStatic
    fun saveState(): Int = synchronized(lock) { saveState }

    @JvmStatic
    fun picked(): String = synchronized(lock) { records }

    @JvmStatic
    fun open(types: String, multiple: Boolean, media: Boolean): Boolean {
        val a = Host.activity ?: return false
        val list = types.split(",").filter { it.isNotEmpty() }
        if (list.isEmpty()) return false
        val intent = if (media) mediaIntent(list, multiple) else documentIntent(list, multiple)
        val gen =
            synchronized(lock) {
                if (pickState == WAITING) return false
                pickState = WAITING
                records = ""
                if (!swept) {
                    swept = true
                    pickedDir(a).deleteRecursively()
                }
                ++pickGen
            }
        a.runOnUiThread {
            try {
                a.startActivityForResult(intent, PICK + gen % SLOTS)
            } catch (e: Exception) {
                finishPick(gen, FAILED, "")
            }
        }
        return true
    }

    private fun documentIntent(types: List<String>, multiple: Boolean): Intent {
        val intent = Intent(if (Build.VERSION.SDK_INT >= 19) Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_GET_CONTENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        return withTypes(intent, types, multiple)
    }

    private fun withTypes(intent: Intent, types: List<String>, multiple: Boolean): Intent {
        intent.type = if (types.size == 1) types[0] else "*/*"
        if (types.size > 1 && Build.VERSION.SDK_INT >= 19) intent.putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
        if (multiple && Build.VERSION.SDK_INT >= 18) intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        return intent
    }

    private fun mediaIntent(types: List<String>, multiple: Boolean): Intent {
        if (Build.VERSION.SDK_INT < 33) {
            val intent = Intent(Intent.ACTION_GET_CONTENT)
            intent.addCategory(Intent.CATEGORY_OPENABLE)
            return withTypes(intent, types, multiple)
        }
        val intent = Intent(MediaStore.ACTION_PICK_IMAGES)
        if (types.size == 1) intent.type = types[0]
        if (multiple) intent.putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, MediaStore.getPickImagesMaxLimit())
        return intent
    }

    fun result(code: Int, resultCode: Int, data: Intent?) {
        val ok = resultCode == Activity.RESULT_OK
        if (code in PICK until PICK + SLOTS) {
            val gen = synchronized(lock) { pickGen }
            if (gen % SLOTS != code - PICK || !pickLive(gen)) return
            if (synchronized(lock) { treeGen == gen }) {
                val tree = if (ok) data?.data else null
                if (tree == null) finishPick(gen, CANCELLED, "") else Thread { grant(gen, tree) }.start()
                return
            }
            val uris = if (ok) urisOf(data) else emptyList()
            if (uris.isEmpty()) {
                finishPick(gen, CANCELLED, "")
            } else {
                Thread { copyPicked(gen, uris) }.start()
            }
        } else if (code in SAVE until SAVE + SLOTS) {
            val j = jobFor(code) ?: return
            val uri = if (ok) data?.data else null
            if (uri == null) {
                finishSave(j.gen, CANCELLED)
            } else {
                Thread { copyOut(j, uri) }.start()
            }
        }
    }

    @JvmStatic
    fun folderState(): Int = synchronized(lock) { folderState }

    @JvmStatic
    fun entries(): String = synchronized(lock) { entryRecords }

    /* Asks the user for a folder. The grant is kept, so the folder can be used again later. */
    @JvmStatic
    fun folder(): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21) return false
        val gen =
            synchronized(lock) {
                if (pickState == WAITING) return false
                pickState = WAITING
                records = ""
                treeGen = ++pickGen
                pickGen
            }
        a.runOnUiThread {
            try {
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                intent.addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                )
                a.startActivityForResult(intent, PICK + gen % SLOTS)
            } catch (e: Exception) {
                finishPick(gen, FAILED, "")
            }
        }
        return true
    }

    @android.annotation.TargetApi(21)
    private fun grant(gen: Int, tree: Uri) {
        val a = Host.activity
        try {
            if (a == null || !foreign(a, tree)) throw IOException("bad uri")
            val r = a.contentResolver
            try {
                r.takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            } catch (e: SecurityException) {
                r.takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val name = plain(displayName(r, folder))
            finishPick(gen, READY, folder.toString() + "\u001f" + name + "\u001finode/directory\u001f0")
        } catch (e: Exception) {
            finishPick(gen, FAILED, "")
        }
    }

    /* Runs one folder request off the UI thread and keeps its answer unless it was cancelled. */
    private fun folderJob(work: (Activity) -> String): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21) return false
        val gen =
            synchronized(lock) {
                if (folderState == WAITING) return false
                folderState = WAITING
                entryRecords = ""
                ++folderGen
            }
        Thread {
            var state = READY
            var list = ""
            try {
                list = work(a)
            } catch (e: Exception) {
                state = FAILED
            }
            val live =
                synchronized(lock) {
                    val live = folderGen == gen && folderState == WAITING
                    if (live) {
                        folderState = state
                        entryRecords = list
                    }
                    live
                }
            if (live) Host.nativeDevice(EVENT)
        }.start()
        return true
    }

    private fun document(a: Activity, text: String): Uri {
        val uri = Uri.parse(text)
        if (uri.scheme != ContentResolver.SCHEME_CONTENT || !foreign(a, uri)) throw IOException("bad uri")
        return uri
    }

    @JvmStatic
    fun list(folder: String): Boolean =
        folderJob { a ->
            val dir = document(a, folder)
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(dir, DocumentsContract.getDocumentId(dir))
            val columns =
                arrayOf(
                    DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                    DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                    DocumentsContract.Document.COLUMN_MIME_TYPE,
                    DocumentsContract.Document.COLUMN_SIZE,
                )
            val cursor = a.contentResolver.query(children, columns, null, null, null) ?: throw IOException("no list")
            val found = ArrayList<Pair<String, String>>()
            cursor.use { c ->
                while (c.moveToNext()) {
                    val child = DocumentsContract.buildDocumentUriUsingTree(dir, c.getString(0))
                    val name = plain(c.getString(1) ?: "")
                    val type = c.getString(2) ?: ""
                    val isDir = type == DocumentsContract.Document.MIME_TYPE_DIR
                    val mime = if (isDir) "inode/directory" else plain(type)
                    val size = if (isDir || c.isNull(3)) 0L else c.getLong(3)
                    found.add(name to (child.toString() + "\u001f" + name + "\u001f" + mime + "\u001f" + size))
                }
            }
            found.sortedBy { it.first }.joinToString("\u001e") { it.second }
        }

    @JvmStatic
    fun read(entry: String): Boolean =
        folderJob { a ->
            val uri = document(a, entry)
            val dir = File(pickedDir(a), "read_" + System.currentTimeMillis())
            if (!dir.mkdirs()) throw IOException("no cache")
            val r = a.contentResolver
            val mime = plain(r.getType(uri) ?: "")
            if (mime == DocumentsContract.Document.MIME_TYPE_DIR) throw IOException("a folder")
            val name = plain(displayName(r, uri))
            val out = File(dir, "0" + extension(mime, name))
            val input = r.openInputStream(uri) ?: throw IOException("no stream")
            val size = input.use { i -> out.outputStream().use { o -> copy(i, o) { true } } }
            out.absolutePath + "\u001f" + name + "\u001f" + mime + "\u001f" + size
        }

    @JvmStatic
    fun saveInto(folder: String, path: String, name: String, mime: String): Boolean =
        folderJob { a ->
            val dir = document(a, folder)
            val from = File(path)
            if (!from.isFile) throw IOException("no file")
            val r = a.contentResolver
            val made = DocumentsContract.createDocument(r, dir, mime, name) ?: throw IOException("no entry")
            try {
                val output = r.openOutputStream(made) ?: throw IOException("no stream")
                val size = output.use { o -> from.inputStream().use { i -> copy(i, o) { true } } }
                made.toString() + "\u001f" + plain(displayName(r, made)) + "\u001f" + mime + "\u001f" + size
            } catch (e: Exception) {
                DocumentsContract.deleteDocument(r, made)
                throw e
            }
        }

    @JvmStatic
    fun folderCancel() {
        synchronized(lock) {
            folderGen++
            folderState = IDLE
            entryRecords = ""
        }
    }

    fun permission(code: Int, results: IntArray) {
        if (code !in SAVE until SAVE + SLOTS) return
        val j = jobFor(code) ?: return
        if (results.isNotEmpty() && results[0] == android.content.pm.PackageManager.PERMISSION_GRANTED) {
            Thread { store(j) }.start()
        } else {
            finishSave(j.gen, DENIED)
        }
    }

    private fun jobFor(code: Int): Job? =
        synchronized(lock) { job?.takeIf { it.gen % SLOTS == code - SAVE && it.gen == saveGen && saveState == WAITING } }

    private fun urisOf(data: Intent?): List<Uri> {
        val out = ArrayList<Uri>()
        val clip = if (Build.VERSION.SDK_INT >= 16) data?.clipData else null
        if (clip != null) {
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let { out.add(it) }
        }
        if (out.isEmpty()) data?.data?.let { out.add(it) }
        return out
    }

    /* Another app answers the picker: never let it point back at this app's own files. */
    private fun foreign(a: Activity, uri: Uri): Boolean =
        uri.scheme == ContentResolver.SCHEME_CONTENT &&
            (uri.authority ?: "").substringAfterLast('@') != a.packageName + ".salamfiles"

    private fun copy(input: InputStream, output: OutputStream, live: () -> Boolean): Long {
        val buffer = ByteArray(65536)
        var total = 0L
        while (true) {
            if (!live()) throw IOException("cancelled")
            val n = input.read(buffer)
            if (n < 0) return total
            output.write(buffer, 0, n)
            total += n
        }
    }

    private fun copyPicked(gen: Int, uris: List<Uri>) {
        val a = Host.activity
        if (a == null) {
            finishPick(gen, FAILED, "")
            return
        }
        val dir = File(pickedDir(a), System.currentTimeMillis().toString() + "_" + gen)
        try {
            if (!dir.mkdirs()) throw IOException("no cache")
            val list = uris.mapIndexed { i, uri -> copyOne(a, gen, uri, dir, i) }.joinToString("\u001e")
            if (!finishPick(gen, READY, list)) dir.deleteRecursively()
        } catch (e: Exception) {
            dir.deleteRecursively()
            finishPick(gen, FAILED, "")
        }
    }

    private fun copyOne(a: Activity, gen: Int, uri: Uri, dir: File, index: Int): String {
        if (!foreign(a, uri)) throw IOException("bad uri")
        val r = a.contentResolver
        val mime = plain(r.getType(uri) ?: "")
        val name = plain(displayName(r, uri))
        val out = File(dir, index.toString() + extension(mime, name))
        val input = r.openInputStream(uri) ?: throw IOException("no stream")
        val size = input.use { i -> out.outputStream().use { o -> copy(i, o) { pickLive(gen) } } }
        return out.absolutePath + "\u001f" + name + "\u001f" + mime + "\u001f" + size
    }

    private fun plain(text: String): String = text.filter { it >= ' ' && it != '\u007f' }.takeLast(1000)

    private fun displayName(r: ContentResolver, uri: Uri): String {
        try {
            val c = r.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null) ?: return ""
            try {
                return if (c.moveToFirst()) c.getString(0) ?: "" else ""
            } finally {
                c.close()
            }
        } catch (e: Exception) {
            return ""
        }
    }

    private fun extension(mime: String, name: String): String {
        val known = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: name.substringAfterLast('.', "")
        val ext = known.lowercase(java.util.Locale.ROOT)
        return if (ext.length in 1..8 && ext.all { it in 'a'..'z' || it in '0'..'9' }) ".$ext" else ""
    }

    @JvmStatic
    fun save(path: String, name: String, mime: String): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 19 || !File(path).canRead()) return false
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = mime
        intent.putExtra(Intent.EXTRA_TITLE, name)
        val j = beginSave(path, name, mime) ?: return false
        a.runOnUiThread {
            try {
                a.startActivityForResult(intent, SAVE + j.gen % SLOTS)
            } catch (e: Exception) {
                finishSave(j.gen, FAILED)
            }
        }
        return true
    }

    private fun copyOut(j: Job, uri: Uri) {
        val a = Host.activity
        try {
            if (a == null || !foreign(a, uri)) throw IOException("bad uri")
            val r = a.contentResolver
            val output =
                try {
                    r.openOutputStream(uri, "wt")
                } catch (e: Exception) {
                    r.openOutputStream(uri, "w")
                } ?: throw IOException("no stream")
            output.use { o -> File(j.path).inputStream().use { i -> copy(i, o) { saveLive(j.gen) } } }
            finishSave(j.gen, READY)
        } catch (e: Exception) {
            finishSave(j.gen, FAILED)
        }
    }

    @JvmStatic
    fun gallery(path: String, name: String, mime: String): Boolean {
        val a = Host.activity ?: return false
        if (!File(path).canRead()) return false
        val j = beginSave(path, name, mime) ?: return false
        val sdk = Build.VERSION.SDK_INT
        if (sdk in 23..28 && a.checkSelfPermission(WRITE) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            a.runOnUiThread {
                try {
                    a.requestPermissions(arrayOf(WRITE), SAVE + j.gen % SLOTS)
                } catch (e: Exception) {
                    finishSave(j.gen, FAILED)
                }
            }
        } else {
            Thread { store(j) }.start()
        }
        return true
    }

    private fun store(j: Job) {
        val a = Host.activity
        try {
            if (a == null) throw IOException("no activity")
            if (Build.VERSION.SDK_INT >= 29) storeMedia(a, j) else storeLegacy(a, j)
            finishSave(j.gen, READY)
        } catch (e: Exception) {
            finishSave(j.gen, FAILED)
        }
    }

    @android.annotation.TargetApi(29)
    private fun storeMedia(a: Activity, j: Job) {
        val video = j.mime.startsWith("video/")
        val r = a.contentResolver
        val table =
            if (video) {
                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            } else {
                MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            }
        val values = ContentValues()
        values.put(MediaStore.MediaColumns.DISPLAY_NAME, j.name)
        values.put(MediaStore.MediaColumns.MIME_TYPE, j.mime)
        values.put(MediaStore.MediaColumns.RELATIVE_PATH, if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES)
        values.put(MediaStore.MediaColumns.IS_PENDING, 1)
        val uri = r.insert(table, values) ?: throw IOException("no entry")
        try {
            val output = r.openOutputStream(uri) ?: throw IOException("no stream")
            output.use { o -> File(j.path).inputStream().use { i -> copy(i, o) { saveLive(j.gen) } } }
            val done = ContentValues()
            done.put(MediaStore.MediaColumns.IS_PENDING, 0)
            r.update(uri, done, null, null)
        } catch (e: Exception) {
            r.delete(uri, null, null)
            throw e
        }
    }

    @Suppress("DEPRECATION")
    private fun storeLegacy(a: Activity, j: Job) {
        val video = j.mime.startsWith("video/")
        val dir = Environment.getExternalStoragePublicDirectory(if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES)
        dir.mkdirs()
        val out = freeName(dir, File(j.name).name)
        try {
            out.outputStream().use { o -> File(j.path).inputStream().use { i -> copy(i, o) { saveLive(j.gen) } } }
        } catch (e: Exception) {
            out.delete()
            throw e
        }
        android.media.MediaScannerConnection.scanFile(a, arrayOf(out.absolutePath), arrayOf(j.mime), null)
    }

    private fun freeName(dir: File, name: String): File {
        val dot = name.lastIndexOf('.')
        val stem = if (dot > 0) name.substring(0, dot) else name
        val ext = if (dot > 0) name.substring(dot) else ""
        var n = 0
        while (true) {
            val f = File(dir, if (n == 0) name else "$stem ($n)$ext")
            if (f.createNewFile()) return f
            n++
        }
    }

    @JvmStatic
    fun cancel() {
        val a = Host.activity
        var pick = -1
        var save = -1
        synchronized(lock) {
            if (pickState == WAITING) {
                pick = PICK + pickGen % SLOTS
                pickState = IDLE
                pickGen++
            }
            if (saveState == WAITING) {
                save = SAVE + saveGen % SLOTS
                saveState = IDLE
                saveGen++
                job = null
            }
        }
        a?.runOnUiThread {
            if (pick >= 0) a.finishActivity(pick)
            if (save >= 0) a.finishActivity(save)
        }
    }

    @JvmStatic
    fun clear() {
        val a = Host.activity ?: return
        synchronized(lock) {
            if (pickState == WAITING) return
            pickState = IDLE
            records = ""
            pickedDir(a).deleteRecursively()
        }
    }
}
