package br.app.biblioteca

import android.app.Activity
import android.content.Context
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

/** Entrega um PDF pronto à tela de impressão do Android. */
object PdfPrint {
    fun start(activity: Activity, file: File, name: String): Boolean {
        val service = activity.getSystemService(Context.PRINT_SERVICE) as? PrintManager ?: return false
        val a4 = PrintAttributes.Builder()
            .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
            .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
            .build()
        service.print(name, Ready(file, name), a4)
        return true
    }

    private class Ready(private val file: File, private val name: String) : PrintDocumentAdapter() {
        override fun onLayout(
            old: PrintAttributes?,
            new: PrintAttributes,
            cancel: CancellationSignal,
            done: LayoutResultCallback,
            extras: Bundle?,
        ) {
            if (cancel.isCanceled) return done.onLayoutCancelled()
            val info = PrintDocumentInfo.Builder("$name.pdf").setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build()
            done.onLayoutFinished(info, old != new)
        }

        override fun onWrite(pages: Array<out PageRange>, to: ParcelFileDescriptor, cancel: CancellationSignal, done: WriteResultCallback) {
            try {
                file.inputStream().use { from -> FileOutputStream(to.fileDescriptor).use { from.copyTo(it) } }
                done.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
            } catch (e: IOException) {
                done.onWriteFailed(e.message)
            }
        }
    }
}
