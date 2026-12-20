package ir.salamlang.host

import android.Manifest
import android.app.DownloadManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.Executors

/* Downloads kept by the system DownloadManager, so they go on while the app is in the
 * background or closed. The system writes into the app's external folder; the file is
 * moved to its place inside the app's own folder the next time the app looks.
 * Uploads are JobScheduler jobs (TransferJob) that send the file themselves. */
object Transfer {
    private const val CHANGED = 260
    private const val PREFS = "salam.transfer"
    private const val FOLDER = "salam-transfer"
    private const val MAX_RECORDS = 100
    private const val JOBS = "salam.transfer.jobs"
    private const val CHANNEL = "salam.transfer"
    private const val TRIES = 5

    private const val QUEUED = 1
    private const val RUNNING = 2
    private const val PAUSED = 3
    private const val WAITING_FOR_NETWORK = 4
    private const val DONE = 5
    private const val FAILED = 6
    private const val CANCELLED = 7

    private val lock = Any()
    private var watching = false
    private var posting = false
    private val main by lazy { Handler(Looper.getMainLooper()) }
    private val worker by lazy { Executors.newSingleThreadExecutor() }
    private val moving = HashSet<String>()
    private val uploads by lazy { Executors.newCachedThreadPool() }
    private val sending = HashMap<String, HttpURLConnection>()
    private val stopped = HashSet<String>()

    @Volatile private var app: Context? = null

    /* True once the Salam program has called in, so this process has it running. A job may
     * run in a process that only has the service, and must not touch Host then. */
    @Volatile private var live = false

    private fun context(): Context? {
        val a = Host.activity?.applicationContext
        if (a != null) {
            app = a
            live = true
        }
        return a ?: app
    }

    private fun jobs(c: Context): JobScheduler? =
        if (Build.VERSION.SDK_INT >= 21) c.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler? else null

    private fun pending(
        js: JobScheduler?,
        job: Int,
    ): Boolean =
        when {
            js == null -> false
            Build.VERSION.SDK_INT >= 24 -> js.getPendingJob(job) != null
            else -> js.allPendingJobs.any { it.id == job }
        }

    private fun granted(
        c: Context,
        permission: String,
    ): Boolean = c.packageManager.checkPermission(permission, c.packageName) == PackageManager.PERMISSION_GRANTED

    private fun manager(c: Context): DownloadManager? = c.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager?

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun finished(state: Int): Boolean = state == DONE || state == FAILED || state == CANCELLED

    private fun clean(text: String): String = text.map { if (it < ' ' || it == '\u007f') ' ' else it }.joinToString("")

    /* The place of a download inside the app's own folder, or null when the path leaves it. */
    private fun target(
        c: Context,
        path: String,
    ): File? {
        if (path.isEmpty() || path.length > 512 || path.startsWith("/") || path.contains('\\')) return null
        if (path.split('/').any { it.isEmpty() || it == "." || it == ".." || it.length > 255 }) return null
        if (path.any { it < ' ' || it == '\u007f' }) return null
        val root = c.filesDir.canonicalFile
        val file = File(root, path).canonicalFile
        return if (file.path.startsWith(root.path + File.separator)) file else null
    }

    private fun temp(
        c: Context,
        id: String,
    ): File? = c.getExternalFilesDir(FOLDER)?.let { File(it, "$id.part") }

    private fun staging(file: File, id: String): File = File(file.parentFile, ".salam-$id.part")

    private fun load(
        c: Context,
        id: String,
    ): JSONObject? = prefs(c).getString(id, null)?.let { runCatching { JSONObject(it) }.getOrNull() }

    private fun save(
        c: Context,
        id: String,
        r: JSONObject,
    ) {
        prefs(c).edit().putString(id, r.toString()).apply()
    }

    private fun watch(c: Context) {
        if (watching) return
        watching = true
        val uri = Uri.parse("content://downloads/my_downloads")
        val observer =
            object : ContentObserver(main) {
                override fun onChange(selfChange: Boolean) {
                    post()
                }
            }
        runCatching { c.contentResolver.registerContentObserver(uri, true, observer) }
    }

    /* At most one event every quarter of a second, the app then reads the new numbers. */
    private fun post() {
        if (!live) return
        synchronized(lock) {
            if (posting) return
            posting = true
        }
        main.postDelayed({
            synchronized(lock) { posting = false }
            Host.nativeDevice(CHANGED)
        }, 250)
    }

    private fun failReason(reason: Int): String =
        when (reason) {
            DownloadManager.ERROR_CANNOT_RESUME -> "the download could not resume"
            DownloadManager.ERROR_DEVICE_NOT_FOUND -> "no storage to write to"
            DownloadManager.ERROR_FILE_ALREADY_EXISTS -> "the file already exists"
            DownloadManager.ERROR_FILE_ERROR -> "the file could not be written"
            DownloadManager.ERROR_HTTP_DATA_ERROR -> "the connection broke"
            DownloadManager.ERROR_INSUFFICIENT_SPACE -> "not enough space"
            DownloadManager.ERROR_TOO_MANY_REDIRECTS -> "too many redirects"
            DownloadManager.ERROR_UNHANDLED_HTTP_CODE -> "the server answered with an unexpected code"
            in 400..599 -> "the server answered $reason"
            else -> "the download failed ($reason)"
        }

    /* Copies the finished file next to its place. The two folders are on different file systems,
     * so this can take a while and runs on the worker. */
    private fun stage(
        from: File,
        to: File,
        id: String,
    ): Boolean {
        val parent = to.parentFile ?: return false
        if (!parent.isDirectory && !parent.mkdirs()) return false
        val part = staging(to, id)
        part.delete()
        if (from.renameTo(part)) return true
        return try {
            from.inputStream().use { input -> part.outputStream().use { input.copyTo(it) } }
            true
        } catch (e: Exception) {
            part.delete()
            false
        }
    }

    /* Puts the file in place unless the download was cancelled or forgotten while it was copied. */
    private fun finish(
        c: Context,
        id: String,
        dm: Long,
    ) {
        val r0 = synchronized(lock) { load(c, id) } ?: return
        val file = target(c, r0.optString("path"))
        val from = temp(c, id)
        val staged = file != null && from != null && stage(from, file, id)
        synchronized(lock) {
            moving.remove(id)
            val r = load(c, id)
            if (r == null || r.optInt("state") == CANCELLED || file == null) {
                if (file != null) staging(file, id).delete()
            } else if (staged && staging(file, id).renameTo(file)) {
                r.put("state", DONE)
                r.put("done", file.length())
                r.put("total", file.length())
                r.put("error", "")
                save(c, id, r)
            } else {
                staging(file, id).delete()
                r.put("state", FAILED)
                r.put("error", "the file could not be moved into place")
                save(c, id, r)
            }
            from?.delete()
            manager(c)?.remove(dm)
        }
        post()
    }

    /* Reads the system's state of one download into its record, and finishes it when it is done. */
    private fun refresh(
        c: Context,
        id: String,
        r: JSONObject,
    ): JSONObject {
        val state = r.optInt("state", FAILED)
        if (finished(state)) return r
        if (r.optBoolean("up")) {
            if (!sending.containsKey(id) && !pending(jobs(c), r.optInt("job"))) {
                r.put("state", FAILED)
                r.put("error", "the system dropped the upload")
                save(c, id, r)
            }
            return r
        }
        val m = manager(c) ?: return r
        val dm = r.optLong("dm", -1)
        var status = -1
        var reason = 0
        try {
            m.query(DownloadManager.Query().setFilterById(dm))?.use {
                if (it.moveToFirst()) {
                    status = it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                    reason = it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON))
                    r.put("done", it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)))
                    r.put("total", it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)))
                }
            }
        } catch (e: Exception) {
            return r
        }
        val next =
            when (status) {
                DownloadManager.STATUS_PENDING -> QUEUED
                DownloadManager.STATUS_RUNNING -> RUNNING
                DownloadManager.STATUS_PAUSED ->
                    if (reason == DownloadManager.PAUSED_UNKNOWN) PAUSED else WAITING_FOR_NETWORK
                DownloadManager.STATUS_SUCCESSFUL -> DONE
                DownloadManager.STATUS_FAILED -> FAILED
                else -> -1
            }
        when (next) {
            DONE -> {
                r.put("state", RUNNING)
                if (moving.add(id)) {
                    val app = c.applicationContext
                    worker.execute { finish(app, id, dm) }
                }
            }
            FAILED -> {
                r.put("state", FAILED)
                r.put("error", failReason(reason))
                m.remove(dm)
            }
            -1 -> {
                r.put("state", FAILED)
                r.put("error", "the system removed the download")
            }
            else -> r.put("state", next)
        }
        if (r.optInt("state") != state) save(c, id, r)
        return r
    }

    private fun line(
        id: String,
        r: JSONObject,
    ): String =
        listOf(
            id,
            clean(r.optString("url")),
            clean(r.optString("path")),
            r.optInt("state", FAILED).toString(),
            r.optLong("done", 0).toString(),
            r.optLong("total", -1).toString(),
            clean(r.optString("error")),
            if (r.optBoolean("up")) "1" else "0",
        ).joinToString("\u001f")

    @JvmStatic
    fun supported(): Boolean = context()?.let { manager(it) != null } ?: false

    @JvmStatic
    fun canPause(): Boolean = false

    @JvmStatic
    fun download(
        url: String,
        path: String,
        headers: String,
        title: String,
        wifi: Boolean,
        charging: Boolean,
    ): String {
        val c = context() ?: return ""
        val m = manager(c) ?: return ""
        val uri = runCatching { Uri.parse(url) }.getOrNull() ?: return ""
        val scheme = uri.scheme?.lowercase() ?: return ""
        if ((scheme != "http" && scheme != "https") || uri.host.isNullOrEmpty()) return ""
        val file = target(c, path) ?: return ""
        synchronized(lock) {
            if (!room(c, path)) return ""
            val id = UUID.randomUUID().toString()
            val part = temp(c, id) ?: return ""
            part.delete()
            val name = title.ifEmpty { file.name }
            return try {
                val q =
                    DownloadManager.Request(uri)
                        .setDestinationUri(Uri.fromFile(part))
                        .setTitle(name)
                        .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
                for (h in headers.split('\n')) {
                    val at = h.indexOf(':')
                    if (at > 0) q.addRequestHeader(h.substring(0, at), h.substring(at + 1).trim())
                }
                if (wifi) {
                    q.setAllowedOverMetered(false)
                    q.setAllowedOverRoaming(false)
                }
                if (charging && Build.VERSION.SDK_INT >= 24) q.setRequiresCharging(true)
                val dm = m.enqueue(q)
                val r =
                    JSONObject()
                        .put("url", url)
                        .put("path", path)
                        .put("dm", dm)
                        .put("state", QUEUED)
                        .put("done", 0L)
                        .put("total", -1L)
                        .put("error", "")
                save(c, id, r)
                watch(c)
                post()
                id
            } catch (e: Exception) {
                ""
            }
        }
    }

    /* Call with lock held. False when there are too many records or another unfinished transfer uses the path. */
    private fun room(
        c: Context,
        path: String,
    ): Boolean {
        val all = prefs(c).all
        if (all.size >= MAX_RECORDS) return false
        for ((key, value) in all) {
            val r = runCatching { JSONObject(value as String) }.getOrNull() ?: continue
            if (r.optString("path") == path && !finished(refresh(c, key, r).optInt("state"))) return false
        }
        return true
    }

    private fun nextJob(c: Context): Int {
        val p = c.getSharedPreferences(JOBS, Context.MODE_PRIVATE)
        val n = p.getInt("next", 0x5a1a0000)
        p.edit().putInt("next", if (n >= 0x5a1affff) 0x5a1a0000 else n + 1).apply()
        return n
    }

    private fun schedule(
        c: Context,
        id: String,
        r: JSONObject,
    ): Boolean {
        val js = jobs(c) ?: return false
        val b =
            JobInfo.Builder(r.optInt("job"), ComponentName(c, TransferJob::class.java))
                .setRequiredNetworkType(if (r.optBoolean("wifi")) JobInfo.NETWORK_TYPE_UNMETERED else JobInfo.NETWORK_TYPE_ANY)
                .setRequiresCharging(r.optBoolean("charging"))
                .setBackoffCriteria(30_000, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .setExtras(PersistableBundle().apply { putString("id", id) })
        if (granted(c, Manifest.permission.RECEIVE_BOOT_COMPLETED)) b.setPersisted(true)
        if (Build.VERSION.SDK_INT >= 28) b.setEstimatedNetworkBytes(0, r.optLong("total", -1))
        if (Build.VERSION.SDK_INT >= 34 && granted(c, Manifest.permission.RUN_USER_INITIATED_JOBS)) {
            b.setUserInitiated(true).setPriority(JobInfo.PRIORITY_MAX)
            if (put(js, b)) return true
            b.setUserInitiated(false).setPriority(JobInfo.PRIORITY_DEFAULT)
        }
        return put(js, b)
    }

    private fun put(
        js: JobScheduler,
        b: JobInfo.Builder,
    ): Boolean =
        try {
            js.schedule(b.build()) == JobScheduler.RESULT_SUCCESS
        } catch (e: Exception) {
            false
        }

    private fun cleartext(host: String): Boolean =
        when {
            Build.VERSION.SDK_INT >= 24 -> android.security.NetworkSecurityPolicy.getInstance().isCleartextTrafficPermitted(host)
            Build.VERSION.SDK_INT >= 23 -> android.security.NetworkSecurityPolicy.getInstance().isCleartextTrafficPermitted
            else -> true
        }

    /* Sends the file at path, inside the app's own folder, as the body of a PUT or POST. */
    @JvmStatic
    fun upload(
        path: String,
        url: String,
        headers: String,
        title: String,
        method: String,
        wifi: Boolean,
        charging: Boolean,
    ): String {
        val c = context() ?: return ""
        val uri = runCatching { Uri.parse(url) }.getOrNull() ?: return ""
        val scheme = uri.scheme?.lowercase() ?: return ""
        val host = uri.host
        if ((scheme != "http" && scheme != "https") || host.isNullOrEmpty()) return ""
        if (scheme == "http" && !cleartext(host)) return ""
        if (method != "PUT" && method != "POST") return ""
        val file = target(c, path) ?: return ""
        if (!file.isFile) return ""
        val id =
            synchronized(lock) {
                if (!room(c, path)) return ""
                val id = UUID.randomUUID().toString()
                val r =
                    JSONObject()
                        .put("url", url)
                        .put("path", path)
                        .put("up", true)
                        .put("job", nextJob(c))
                        .put("method", method)
                        .put("headers", headers)
                        .put("title", title.ifEmpty { file.name })
                        .put("wifi", wifi)
                        .put("charging", charging)
                        .put("state", QUEUED)
                        .put("done", 0L)
                        .put("total", file.length())
                        .put("error", "")
                        .put("tries", 0)
                save(c, id, r)
                if (!schedule(c, id, r)) {
                    prefs(c).edit().remove(id).apply()
                    return ""
                }
                id
            }
        post()
        return id
    }

    private fun notify(
        s: JobService,
        p: JobParameters,
        r: JSONObject,
    ) {
        if (Build.VERSION.SDK_INT < 34 || !p.isUserInitiatedJob) return
        val nm = s.getSystemService(NotificationManager::class.java) ?: return
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Transfers", NotificationManager.IMPORTANCE_LOW))
        val total = r.optLong("total", 0)
        val done = r.optLong("done", 0)
        val percent = if (total > 0) (done * 100 / total).toInt() else 0
        val n =
            Notification.Builder(s, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_upload)
                .setContentTitle(r.optString("title"))
                .setOngoing(true)
                .setProgress(100, percent, total <= 0)
                .build()
        runCatching { s.setNotification(p, r.optInt("job"), n, JobService.JOB_END_NOTIFICATION_POLICY_REMOVE) }
    }

    /* Ends an upload unless it was cancelled or forgotten meanwhile. */
    private fun end(
        c: Context,
        id: String,
        state: Int,
        error: String,
    ) {
        synchronized(lock) {
            val r = load(c, id) ?: return
            if (finished(r.optInt("state"))) return
            r.put("state", state)
            r.put("error", error)
            r.remove("headers")
            if (state == DONE) r.put("done", r.optLong("total"))
            save(c, id, r)
        }
        post()
    }

    @JvmStatic
    fun startJob(
        s: JobService,
        p: JobParameters,
    ): Boolean {
        val c = s.applicationContext
        if (app == null) app = c
        val id = p.extras.getString("id") ?: return false
        val r =
            synchronized(lock) {
                val r = load(c, id) ?: return false
                if (finished(r.optInt("state"))) return false
                stopped.remove(id)
                r.put("state", RUNNING)
                r.put("done", 0L)
                save(c, id, r)
                r
            }
        notify(s, p, r)
        post()
        uploads.execute { send(s, p, id) }
        return true
    }

    @JvmStatic
    fun stopJob(p: JobParameters): Boolean {
        val id = p.extras.getString("id") ?: return false
        val c = app
        synchronized(lock) {
            stopped.add(id)
            sending[id]?.disconnect()
            val r = if (c != null) load(c, id) else null
            if (c != null && r != null && !finished(r.optInt("state"))) {
                r.put("state", WAITING_FOR_NETWORK)
                save(c, id, r)
            }
        }
        post()
        return true
    }

    private fun send(
        s: JobService,
        p: JobParameters,
        id: String,
    ) {
        val c = s.applicationContext
        val r = synchronized(lock) { load(c, id) }
        val file = if (r != null) target(c, r.optString("path")) else null
        if (r == null || file == null || !file.isFile) {
            end(c, id, FAILED, "the file to upload is not there")
            s.jobFinished(p, false)
            return
        }
        var conn: HttpURLConnection? = null
        try {
            conn = URL(r.optString("url")).openConnection() as HttpURLConnection
            synchronized(lock) {
                if (stopped.contains(id) || load(c, id)?.optInt("state") != RUNNING) throw IOException("stopped")
                sending[id] = conn
            }
            conn.requestMethod = r.optString("method", "PUT")
            conn.doOutput = true
            conn.instanceFollowRedirects = false
            conn.connectTimeout = 30_000
            conn.readTimeout = 60_000
            val size = file.length()
            conn.setFixedLengthStreamingMode(size)
            var typed = false
            for (h in r.optString("headers").split('\n')) {
                val at = h.indexOf(':')
                if (at <= 0) continue
                val name = h.substring(0, at)
                if (name.equals("Content-Length", true)) continue
                if (name.equals("Content-Type", true)) typed = true
                conn.setRequestProperty(name, h.substring(at + 1).trim())
            }
            if (!typed) conn.setRequestProperty("Content-Type", "application/octet-stream")
            var sent = 0L
            var shown = 0L
            conn.outputStream.use { out ->
                file.inputStream().use { input ->
                    val buf = ByteArray(65536)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        sent += n
                        val now = SystemClock.elapsedRealtime()
                        if (now - shown >= 500) {
                            shown = now
                            val cur =
                                synchronized(lock) {
                                    val cur = load(c, id)
                                    if (cur == null || cur.optInt("state") != RUNNING) throw IOException("stopped")
                                    cur.put("done", sent)
                                    save(c, id, cur)
                                    cur
                                }
                            notify(s, p, cur)
                            post()
                        }
                    }
                }
            }
            val code = conn.responseCode
            runCatching { (if (code >= 400) conn.errorStream else conn.inputStream)?.use { it.skip(1L shl 20) } }
            if (code in 200..299) end(c, id, DONE, "") else end(c, id, FAILED, "the server answered $code")
            s.jobFinished(p, false)
        } catch (e: Exception) {
            var retry = false
            synchronized(lock) {
                val was = stopped.remove(id)
                val cur = load(c, id)
                if (!was && cur != null && cur.optInt("state") == RUNNING) {
                    val tries = cur.optInt("tries") + 1
                    cur.put("tries", tries)
                    if (tries < TRIES) {
                        cur.put("state", WAITING_FOR_NETWORK)
                        cur.put("error", "")
                        retry = true
                    } else {
                        cur.put("state", FAILED)
                        cur.put("error", clean("the upload failed: " + (e.message ?: e.javaClass.simpleName)))
                        cur.remove("headers")
                    }
                    save(c, id, cur)
                }
            }
            post()
            s.jobFinished(p, retry)
        } finally {
            synchronized(lock) { sending.remove(id) }
            conn?.disconnect()
        }
    }

    @JvmStatic
    fun pause(id: String): Boolean = false

    @JvmStatic
    fun resume(id: String): Boolean = false

    /* Call with lock held. */
    private fun stopUpload(
        c: Context,
        r: JSONObject,
        id: String,
    ) {
        if (!r.optBoolean("up")) return
        jobs(c)?.cancel(r.optInt("job"))
        sending[id]?.disconnect()
    }

    /* Stops the transfer and removes what was written so far. */
    @JvmStatic
    fun cancel(id: String): Boolean {
        val c = context() ?: return false
        synchronized(lock) {
            val r = load(c, id) ?: return false
            if (finished(refresh(c, id, r).optInt("state"))) return false
            stopUpload(c, r, id)
            manager(c)?.remove(r.optLong("dm", -1))
            if (!r.optBoolean("up")) {
                temp(c, id)?.delete()
                target(c, r.optString("path"))?.let { staging(it, id).delete() }
            }
            r.remove("headers")
            r.put("state", CANCELLED)
            r.put("error", "")
            save(c, id, r)
        }
        post()
        return true
    }

    /* Drops the record. An unfinished download is stopped and its partial file removed; a finished file stays. */
    @JvmStatic
    fun forget(id: String): Boolean {
        val c = context() ?: return false
        synchronized(lock) {
            val r = load(c, id) ?: return false
            if (!finished(refresh(c, id, r).optInt("state"))) {
                stopUpload(c, r, id)
                manager(c)?.remove(r.optLong("dm", -1))
            }
            if (!r.optBoolean("up")) {
                temp(c, id)?.delete()
                target(c, r.optString("path"))?.let { staging(it, id).delete() }
            }
            prefs(c).edit().remove(id).apply()
        }
        post()
        return true
    }

    @JvmStatic
    fun get(id: String): String {
        val c = context() ?: return ""
        synchronized(lock) {
            watch(c)
            val r = load(c, id) ?: return ""
            return line(id, refresh(c, id, r))
        }
    }

    @JvmStatic
    fun list(): String {
        val c = context() ?: return ""
        synchronized(lock) {
            watch(c)
            val out = ArrayList<String>()
            for ((key, value) in prefs(c).all) {
                val r = runCatching { JSONObject(value as String) }.getOrNull() ?: continue
                out.add(line(key, refresh(c, key, r)))
            }
            return out.joinToString("\u001e")
        }
    }
}
