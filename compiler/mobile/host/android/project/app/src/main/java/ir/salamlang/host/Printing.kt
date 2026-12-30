package ir.salamlang.host

import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.RectF
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintJob
import android.print.PrintManager
import android.print.pdf.PrintedPdfDocument
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread

// The system print window for a PDF file or a picture. The file is copied before show returns, so the app may
// delete its own right away.
object Printing {
    private const val PICTURE_SIDE = 4096

    @JvmStatic
    fun supported(): Boolean {
        val activity = Host.activity ?: return false
        return activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PRINTING) &&
            activity.getSystemService(Context.PRINT_SERVICE) != null
    }

    @JvmStatic
    fun show(path: String, title: String, paper: String, landscape: Boolean, grayscale: Boolean): Boolean {
        val activity = Host.activity ?: return false
        val source = File(path)
        val dir = File(activity.cacheDir, "salam_print")
        val copy: File
        val pdf: Boolean
        try {
            dir.mkdirs()
            val old = System.currentTimeMillis() - 24L * 60 * 60 * 1000
            dir.listFiles()?.filter { it.lastModified() < old }?.forEach { it.delete() }
            copy = File.createTempFile("job", ".bin", dir)
            source.copyTo(copy, overwrite = true)
            pdf = isPdf(copy)
        } catch (e: Exception) {
            return false
        }
        if (!pdf && !isPicture(copy)) {
            copy.delete()
            return false
        }
        val name = title.ifEmpty { source.name }
        val state = AtomicInteger(0)
        val done = CountDownLatch(1)
        activity.runOnUiThread {
            try {
                val manager = activity.getSystemService(Context.PRINT_SERVICE) as? PrintManager
                if (manager != null && state.compareAndSet(0, 1)) {
                    val adapter = if (pdf) Pages(copy, name) else Picture(activity, copy, name)
                    val job: PrintJob? = manager.print(name, adapter, attributes(paper, landscape, grayscale))
                    if (job != null) state.set(2)
                }
            } catch (e: Exception) {
            } finally {
                if (state.get() != 2) copy.delete()
                done.countDown()
            }
        }
        done.await(5, TimeUnit.SECONDS)
        state.compareAndSet(0, 3)
        return state.get() == 2
    }

    private fun isPdf(file: File): Boolean =
        file.inputStream().use { input ->
            val head = ByteArray(5)
            input.read(head) == 5 && String(head, Charsets.US_ASCII) == "%PDF-"
        }

    private fun isPicture(file: File): Boolean {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        return bounds.outWidth > 0 && bounds.outHeight > 0
    }

    private fun attributes(paper: String, landscape: Boolean, grayscale: Boolean): PrintAttributes {
        val builder = PrintAttributes.Builder()
        val size =
            when (paper.lowercase()) {
                "a3", "iso_a3_297x420mm" -> PrintAttributes.MediaSize.ISO_A3
                "a4", "iso_a4_210x297mm" -> PrintAttributes.MediaSize.ISO_A4
                "a5", "iso_a5_148x210mm" -> PrintAttributes.MediaSize.ISO_A5
                "letter", "na_letter_8.5x11in" -> PrintAttributes.MediaSize.NA_LETTER
                "legal", "na_legal_8.5x14in" -> PrintAttributes.MediaSize.NA_LEGAL
                else -> null
            }
        val base = size ?: PrintAttributes.MediaSize.ISO_A4
        if (size != null || landscape) {
            builder.setMediaSize(if (landscape) base.asLandscape() else base.asPortrait())
        }
        if (grayscale) builder.setColorMode(PrintAttributes.COLOR_MODE_MONOCHROME)
        return builder.build()
    }

    private fun info(name: String, pages: Int, type: Int): PrintDocumentInfo =
        PrintDocumentInfo.Builder(name).setContentType(type).setPageCount(pages).build()

    private class Pages(private val file: File, private val name: String) : PrintDocumentAdapter() {
        override fun onLayout(
            old: PrintAttributes?,
            new: PrintAttributes,
            signal: CancellationSignal,
            callback: LayoutResultCallback,
            extras: Bundle?,
        ) {
            if (signal.isCanceled) {
                callback.onLayoutCancelled()
                return
            }
            val unknown = PrintDocumentInfo.PAGE_COUNT_UNKNOWN
            callback.onLayoutFinished(info(name, unknown, PrintDocumentInfo.CONTENT_TYPE_DOCUMENT), old != new)
        }

        override fun onWrite(
            pages: Array<out PageRange>,
            destination: ParcelFileDescriptor,
            signal: CancellationSignal,
            callback: WriteResultCallback,
        ) {
            thread {
                try {
                    file.inputStream().use { input ->
                        FileOutputStream(destination.fileDescriptor).use { input.copyTo(it) }
                    }
                    if (signal.isCanceled) callback.onWriteCancelled()
                    else callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
                } catch (e: Exception) {
                    callback.onWriteFailed(e.message)
                }
            }
        }

        override fun onFinish() {
            file.delete()
        }
    }

    private class Picture(private val context: Context, private val file: File, private val name: String) :
        PrintDocumentAdapter() {
        private var chosen: PrintAttributes? = null

        override fun onLayout(
            old: PrintAttributes?,
            new: PrintAttributes,
            signal: CancellationSignal,
            callback: LayoutResultCallback,
            extras: Bundle?,
        ) {
            if (signal.isCanceled) {
                callback.onLayoutCancelled()
                return
            }
            chosen = new
            callback.onLayoutFinished(info(name, 1, PrintDocumentInfo.CONTENT_TYPE_PHOTO), old != new)
        }

        override fun onWrite(
            pages: Array<out PageRange>,
            destination: ParcelFileDescriptor,
            signal: CancellationSignal,
            callback: WriteResultCallback,
        ) {
            val attributes = chosen ?: return callback.onWriteFailed(null)
            thread {
                val document = PrintedPdfDocument(context, attributes)
                try {
                    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                    BitmapFactory.decodeFile(file.path, bounds)
                    var sample = 1
                    while (maxOf(bounds.outWidth, bounds.outHeight) / sample > PICTURE_SIDE) sample *= 2
                    val bitmap: Bitmap =
                        BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })
                            ?: throw IllegalStateException("not a picture")
                    val page = document.startPage(0)
                    val room = RectF(page.info.contentRect)
                    val scale = minOf(room.width() / bitmap.width, room.height() / bitmap.height)
                    val width = bitmap.width * scale
                    val height = bitmap.height * scale
                    val left = (room.width() - width) / 2
                    page.canvas.drawBitmap(bitmap, null, RectF(left, 0f, left + width, height), null)
                    document.finishPage(page)
                    FileOutputStream(destination.fileDescriptor).use { document.writeTo(it) }
                    bitmap.recycle()
                    if (signal.isCanceled) callback.onWriteCancelled()
                    else callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
                } catch (e: Exception) {
                    callback.onWriteFailed(e.message)
                } finally {
                    document.close()
                }
            }
        }

        override fun onFinish() {
            file.delete()
        }
    }
}
