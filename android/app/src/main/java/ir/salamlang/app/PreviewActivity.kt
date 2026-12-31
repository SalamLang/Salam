package ir.salamlang.app

import android.annotation.SuppressLint
import android.app.AlertDialog
import android.content.Intent
import android.content.res.ColorStateList
import android.net.Uri
import android.os.Bundle
import android.view.ViewGroup
import android.webkit.ConsoleMessage
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File

class PreviewActivity : BaseActivity() {
    private lateinit var root: LinearLayout
    private lateinit var title: TextView
    private lateinit var messagesButton: ImageButton
    private var web: WebView? = null
    private var html = ""
    private val messages = ArrayList<String>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val f = File(intent.getStringExtra(EditorActivity.EXTRA_PATH) ?: "")
        html =
            try {
                f.readText()
            } catch (_: Exception) {
                ""
            }
        root =
            LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setBackgroundColor(palette.background)
            }
        val bar = topBar()
        bar.addView(iconButton(R.drawable.ic_back, R.string.back) { finish() })
        title = label(getString(R.string.preview_page), 16f, palette.text, true).apply { setSingleLine(true) }
        bar.addView(weight(title))
        messagesButton = iconButton(R.drawable.ic_terminal, R.string.page_messages) { showMessages() }
        bar.addView(messagesButton)
        bar.addView(iconButton(R.drawable.ic_refresh, R.string.reload) { load() })
        root.addView(bar)
        setContentView(root)
        load()
    }

    // A fresh view starts the page over, with its first state.
    @SuppressLint("SetJavaScriptEnabled")
    private fun load() {
        closeWeb()
        messages.clear()
        messagesButton.imageTintList = ColorStateList.valueOf(palette.text)
        val view =
            WebView(this).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.allowFileAccess = false
                settings.allowContentAccess = false
                webViewClient = Client()
                webChromeClient = Chrome()
                loadDataWithBaseURL(BASE, html, "text/html", "utf-8", null)
            }
        web = view
        root.addView(view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
    }

    private fun closeWeb() {
        web?.let {
            root.removeView(it)
            it.destroy()
        }
        web = null
    }

    private fun showMessages() {
        val text = if (messages.isEmpty()) getString(R.string.no_messages) else messages.joinToString("\n")
        AlertDialog
            .Builder(this)
            .setTitle(R.string.page_messages)
            .setMessage(text)
            .setPositiveButton(R.string.ok, null)
            .show()
    }

    private inner class Client : WebViewClient() {
        @Deprecated("the newer overload needs Android 7 and calls this one")
        override fun shouldOverrideUrlLoading(
            view: WebView?,
            url: String?,
        ): Boolean {
            val uri = Uri.parse(url ?: return true)
            if (uri.scheme in OUTSIDE && !url.startsWith(BASE)) {
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, uri))
                } catch (_: Exception) {
                }
            }
            return true
        }

        override fun onRenderProcessGone(
            view: WebView?,
            detail: RenderProcessGoneDetail?,
        ): Boolean {
            closeWeb()
            finish()
            return true
        }
    }

    private inner class Chrome : WebChromeClient() {
        override fun onReceivedTitle(
            view: WebView?,
            text: String?,
        ) {
            if (!text.isNullOrBlank() && !text.startsWith("http") && !text.startsWith("data:")) {
                title.text = text
            }
        }

        override fun onConsoleMessage(message: ConsoleMessage): Boolean {
            if (messages.size < MESSAGE_LIMIT) {
                messages.add(message.message())
            }
            if (message.messageLevel() == ConsoleMessage.MessageLevel.ERROR) {
                messagesButton.imageTintList = ColorStateList.valueOf(palette.error)
            }
            return true
        }
    }

    override fun onDestroy() {
        closeWeb()
        super.onDestroy()
    }

    companion object {
        private const val BASE = "https://preview.salamlang.ir/"
        private const val MESSAGE_LIMIT = 200
        private val OUTSIDE = setOf("http", "https", "mailto", "tel")
    }
}
