package ir.salamlang.host

import android.annotation.TargetApi
import android.app.Activity
import android.graphics.Bitmap
import android.net.Uri
import android.net.http.SslError
import android.os.Build
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.MimeTypeMap
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import java.io.ByteArrayInputStream
import java.io.File
import java.util.concurrent.ConcurrentHashMap

/* The page's web view elements: one android.webkit.WebView each, laid over the Salam surface.
 * The page decides where it goes and how much of it shows. See docs/MOBILE.md. */
object Web {
    private const val CHANGED = 190
    private const val SCRIPTS = 1
    private const val STORAGE = 2
    private const val LOADING = 1
    private const val READY = 2
    private const val FAILED = 3
    private const val APP_FILES = "https://appassets.salam.invalid/"

    private class News {
        @Volatile var state = LOADING
        @Volatile var back = false
        @Volatile var focused = false
        @Volatile var loads = 0
    }

    private class Frame(val owner: Activity, val box: FrameLayout, val view: WebView, val news: News) {
        var asked = ""
        var broken = ""
        var placed = false
        var painted = false

        @Volatile var local = false
        var touched = 0L
    }

    private val frames = HashMap<Int, Frame>()
    private val news = ConcurrentHashMap<Int, News>()

    @Volatile
    private var focused = 0

    @JvmStatic
    fun hasFocus(): Boolean = focused > 0

    @JvmStatic
    fun info(number: Int): Int {
        val n = news[number] ?: return 0
        return n.state or (if (n.back) 4 else 0) or (if (n.focused) 8 else 0) or (n.loads shl 4)
    }

    @JvmStatic
    fun place(number: Int, url: String, flags: Int, box: DoubleArray, alpha: Int): Boolean {
        val a = Host.activity ?: return false
        news.getOrPut(number) { News() }
        a.runOnUiThread { apply(a, number, url, flags, box, alpha) }
        return true
    }

    @JvmStatic
    fun close(number: Int): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread {
            frames.remove(number)?.let { destroy(it) }
            news.remove(number)
        }
        return true
    }

    @JvmStatic
    fun back(number: Int): Boolean {
        val a = Host.activity ?: return false
        a.runOnUiThread { frames[number]?.view?.let { if (it.canGoBack()) it.goBack() } }
        return true
    }

    fun paused() {
        for (f in frames.values) f.view.onPause()
    }

    fun resumed() {
        for (f in frames.values) f.view.onResume()
    }

    fun released(owner: Activity) {
        val gone = frames.filterValues { it.owner === owner }.keys.toList()
        for (number in gone) frames.remove(number)?.let { destroy(it) }
    }

    private fun changed() {
        Host.nativeDevice(CHANGED)
    }

    private fun destroy(f: Frame) {
        if (f.news.focused) {
            f.news.focused = false
            focused--
        }
        (f.box.parent as? ViewGroup)?.removeView(f.box)
        f.box.removeView(f.view)
        f.view.stopLoading()
        f.view.destroy()
    }

    private fun fail(number: Int, n: News) {
        if (n.state == FAILED) return
        n.state = FAILED
        frames[number]?.let { it.box.visibility = View.INVISIBLE }
        changed()
    }

    private fun apply(a: Activity, number: Int, url: String, flags: Int, at: DoubleArray, alpha: Int) {
        val n = news[number] ?: return
        var f = frames[number]
        if (f != null && f.owner !== a) {
            destroy(f)
            frames.remove(number)
            f = null
        }
        if (f == null) {
            f = try {
                create(a, number, n)
            } catch (e: Exception) {
                fail(number, n)
                return
            }
            frames[number] = f
        }
        settings(f.view.settings, flags)
        val w = at[2].toInt()
        val h = at[3].toInt()
        val cw = at[6].toInt()
        val ch = at[7].toInt()
        if (cw > 0 && ch > 0) f.box.layoutParams = at(cw, ch, at[4].toInt(), at[5].toInt())
        /* Sized even while off screen, so the page inside is laid out at its real width. */
        if (w > 0 && h > 0) f.view.layoutParams = at(w, h, at[0].toInt() - at[4].toInt(), at[1].toInt() - at[5].toInt())
        f.placed = cw > 0 && ch > 0
        if (Build.VERSION.SDK_INT >= 11) f.box.alpha = alpha / 100f
        if (f.asked != url) {
            f.asked = url
            load(f, number, url)
        }
        show(f)
    }

    private fun at(w: Int, h: Int, x: Int, y: Int): FrameLayout.LayoutParams {
        val p = FrameLayout.LayoutParams(w, h, Gravity.TOP or Gravity.LEFT)
        p.leftMargin = x
        p.topMargin = y
        return p
    }

    private fun show(f: Frame) {
        val want = if (f.placed && f.painted && f.news.state != FAILED) View.VISIBLE else View.INVISIBLE
        if (f.box.visibility != want) f.box.visibility = want
        if (want != View.VISIBLE && f.view.hasFocus()) f.view.clearFocus()
    }

    private fun assetPath(url: String): String? = when {
        url.startsWith("asset:") -> url.substring(6)
        url.startsWith("//") || Uri.parse(url).scheme != null -> null
        else -> url
    }

    private fun assetFile(owner: Activity, path: String): File? {
        val root = File(owner.filesDir, "assets").canonicalFile
        val file = File(root, path).canonicalFile
        return if (file.path.startsWith(root.path + File.separator) && file.isFile) file else null
    }

    private fun load(f: Frame, number: Int, url: String) {
        f.news.state = LOADING
        f.broken = ""
        val path = assetPath(url)
        if (path != null) {
            val address = Uri.parse(APP_FILES + path.trimStart('/'))
            if (assetFile(f.owner, address.path.orEmpty().trimStart('/')) == null) {
                fail(number, f.news)
                return
            }
            f.local = true
            f.view.loadUrl(address.toString())
            return
        }
        val scheme = Uri.parse(url).scheme?.lowercase()
        if (scheme == "http" || scheme == "https" || url.startsWith("data:text/html") || url == "about:blank") {
            f.local = false
            f.view.loadUrl(url)
        } else {
            fail(number, f.news)
        }
    }

    @Suppress("DEPRECATION")
    private fun settings(s: WebSettings, flags: Int) {
        s.javaScriptEnabled = flags and SCRIPTS != 0
        s.domStorageEnabled = flags and STORAGE != 0
    }

    @Suppress("DEPRECATION")
    private fun harden(view: WebView) {
        val s = view.settings
        s.allowFileAccess = false
        if (Build.VERSION.SDK_INT >= 11) s.allowContentAccess = false
        if (Build.VERSION.SDK_INT >= 16) {
            s.allowFileAccessFromFileURLs = false
            s.allowUniversalAccessFromFileURLs = false
        }
        s.setGeolocationEnabled(false)
        s.setSupportMultipleWindows(false)
        s.javaScriptCanOpenWindowsAutomatically = false
        s.savePassword = false
        if (Build.VERSION.SDK_INT >= 21) {
            s.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            CookieManager.getInstance().setAcceptThirdPartyCookies(view, false)
        }
        if (Build.VERSION.SDK_INT in 11..16) {
            view.removeJavascriptInterface("searchBoxJavaBridge_")
            view.removeJavascriptInterface("accessibility")
            view.removeJavascriptInterface("accessibilityTraversal")
        }
    }

    private fun create(a: Activity, number: Int, n: News): Frame {
        val view = WebView(a)
        val box = FrameLayout(a)
        val f = Frame(a, box, view, n)
        harden(view)
        view.webViewClient = client(f, number)
        view.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(v: WebView, percent: Int) {
                if (percent >= 80 && !f.painted) {
                    f.painted = true
                    show(f)
                }
            }
        }
        view.setOnTouchListener { _, e ->
            if (e.actionMasked == MotionEvent.ACTION_DOWN) f.touched = SystemClock.uptimeMillis()
            false
        }
        view.setOnFocusChangeListener { _, has ->
            if (n.focused != has) {
                n.focused = has
                focused += if (has) 1 else -1
                changed()
            }
        }
        box.addView(view)
        box.visibility = View.INVISIBLE
        a.addContentView(box, at(1, 1, 0, 0))
        return f
    }

    /* Web and inline pages stay in the view. Mail, phone, message and map links open their own
     * app, only after a touch. Everything else, intent: and file: included, is dropped. */
    private fun leaves(f: Frame, url: String, main: Boolean): Boolean {
        return when (Uri.parse(url).scheme?.lowercase()) {
            "http", "https" -> {
                when {
                    /* A page from the web may not go to an app file. */
                    url.startsWith(APP_FILES) -> !f.local
                    /* A frame inside an app page does not change whose page it is. */
                    else -> {
                        if (main) f.local = false
                        false
                    }
                }
            }
            "about", "data", "blob" -> false
            "mailto", "tel", "sms", "geo" -> {
                if (SystemClock.uptimeMillis() - f.touched < 3000) Host.openUrl(url)
                true
            }
            else -> true
        }
    }

    private fun answer(owner: Activity, url: Uri): WebResourceResponse {
        val path = url.path.orEmpty().trimStart('/')
        val file = assetFile(owner, path)
        val type = MimeTypeMap.getSingleton().getMimeTypeFromExtension(path.substringAfterLast('.', "").lowercase())
            ?: if (path.endsWith(".mjs")) "text/javascript" else "application/octet-stream"
        val body = file?.inputStream() ?: ByteArrayInputStream(ByteArray(0))
        return WebResourceResponse(type, "utf-8", body)
    }

    @Suppress("DEPRECATION", "OVERRIDE_DEPRECATION")
    private fun client(f: Frame, number: Int): WebViewClient = object : WebViewClient() {
        /* Only reached before API 24, which does not say which frame is moving. */
        override fun shouldOverrideUrlLoading(v: WebView, url: String): Boolean = leaves(f, url, true)

        @TargetApi(24)
        override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest): Boolean =
            leaves(f, request.url.toString(), request.isForMainFrame)

        override fun shouldInterceptRequest(v: WebView, url: String): WebResourceResponse? {
            if (!url.startsWith(APP_FILES)) return null
            /* App files answer only the app's own pages, never a page from the web. */
            if (!f.local) return WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))
            return answer(f.owner, Uri.parse(url))
        }

        override fun onPageStarted(v: WebView, url: String, icon: Bitmap?) {
            /* Some versions report the start of their own error page after the error. */
            if (url == f.broken) return
            f.broken = ""
            f.local = url.startsWith(APP_FILES)
            f.news.state = if (f.news.loads > 0) READY else LOADING
            changed()
        }

        override fun onPageFinished(v: WebView, url: String) {
            if (f.news.state == FAILED) return
            f.news.state = READY
            f.news.loads++
            f.news.back = v.canGoBack()
            f.painted = true
            show(f)
            changed()
        }

        override fun doUpdateVisitedHistory(v: WebView, url: String, reload: Boolean) {
            if (f.news.back != v.canGoBack()) {
                f.news.back = v.canGoBack()
                changed()
            }
        }

        override fun onReceivedError(v: WebView, code: Int, description: String?, url: String) {
            if (Build.VERSION.SDK_INT < 23) broke(url)
        }

        @TargetApi(23)
        override fun onReceivedError(v: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (request.isForMainFrame) broke(request.url.toString())
        }

        override fun onReceivedSslError(v: WebView, handler: SslErrorHandler, error: SslError) {
            handler.cancel()
            if (error.url == f.asked || error.url == v.url) broke(error.url)
        }

        private fun broke(url: String) {
            f.broken = url
            fail(number, f.news)
        }

        @TargetApi(26)
        override fun onRenderProcessGone(v: WebView, detail: RenderProcessGoneDetail): Boolean {
            fail(number, f.news)
            frames.remove(number)?.let { destroy(it) }
            return true
        }
    }
}
