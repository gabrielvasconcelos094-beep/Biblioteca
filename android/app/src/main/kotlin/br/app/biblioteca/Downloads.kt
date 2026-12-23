package br.app.biblioteca

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File

/**
 * Cópias em Downloads/Biblioteca: ficam no aparelho mesmo que o app seja
 * desinstalado. Só no Android 10 ou mais novo, onde gravar ali não exige acesso
 * aos arquivos da pessoa.
 */
object Downloads {
    private const val FOLDER = "Biblioteca"

    fun copy(context: Context, file: File, name: String): Boolean = put(
        context, file, name, MediaStore.Downloads.EXTERNAL_CONTENT_URI, "application/zip", Environment.DIRECTORY_DOWNLOADS,
    )

    /** Imagem em Pictures/Biblioteca: aparece na galeria. */
    fun saveImage(context: Context, file: File, name: String): Boolean = put(
        context, file, name, MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "image/png", Environment.DIRECTORY_PICTURES,
    )

    private fun put(context: Context, file: File, name: String, where: Uri, mime: String, dir: String): Boolean {
        if (Build.VERSION.SDK_INT < 29) return false
        val r = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$dir/$FOLDER")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = r.insert(where, values) ?: return false
        return try {
            r.openOutputStream(uri)!!.use { out -> file.inputStream().use { it.copyTo(out) } }
            r.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
            true
        } catch (e: Exception) {
            r.delete(uri, null, null)
            throw e
        }
    }

    /** Mantém só as [keep] cópias mais novas entre as que ESTE app gravou. */
    fun prune(context: Context, prefix: String, keep: Int) {
        if (Build.VERSION.SDK_INT < 29) return
        val r = context.contentResolver
        val uri = MediaStore.Downloads.EXTERNAL_CONTENT_URI
        val ids = mutableListOf<Long>()
        r.query(
            uri,
            arrayOf(MediaStore.Downloads._ID),
            "${MediaStore.Downloads.OWNER_PACKAGE_NAME} = ? AND ${MediaStore.Downloads.DISPLAY_NAME} LIKE ? " +
                "AND ${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
            arrayOf(context.packageName, "$prefix%", "%/$FOLDER/%"),
            "${MediaStore.Downloads.DATE_ADDED} DESC, ${MediaStore.Downloads._ID} DESC",
        )?.use { c -> while (c.moveToNext()) ids.add(c.getLong(0)) }
        ids.drop(keep).forEach { r.delete(ContentUris.withAppendedId(uri, it), null, null) }
    }
}
