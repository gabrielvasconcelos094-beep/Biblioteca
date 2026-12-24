package br.app.biblioteca

import android.Manifest
import android.annotation.TargetApi
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File

/**
 * Cópias e listas em Downloads/Biblioteca: ficam no aparelho mesmo que o app seja
 * desinstalado. Do Android 10 em diante, gravar ali é livre; até o 9, depende da
 * permissão de arquivos, pedida só quando a pessoa toca para guardar.
 */
object Downloads {
    private const val FOLDER = "Biblioteca"

    fun allowed(context: Context): Boolean = Build.VERSION.SDK_INT >= 29 ||
        context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED

    fun copy(context: Context, file: File, name: String): Boolean {
        val mime = when (name.substringAfterLast('.')) {
            "csv" -> "text/csv"
            "txt" -> "text/plain"
            "pdf" -> "application/pdf"
            else -> "application/zip"
        }
        if (Build.VERSION.SDK_INT >= 29) {
            return put(context, file, name, MediaStore.Downloads.EXTERNAL_CONTENT_URI, mime, Environment.DIRECTORY_DOWNLOADS)
        }
        val backup = mime == "application/zip"
        // A planilha de antes pode ter sido editada: a nova ganha outro nome.
        val to = write(context, file, if (backup) name else unused(name), mime, Environment.DIRECTORY_DOWNLOADS) ?: return false
        if (backup) mine(context, own(context) + to.path)
        return true
    }

    /** "livros.csv", ou "livros (1).csv" se já existe um (do Android 10 em diante o sistema faz isso). */
    @Suppress("DEPRECATION")
    private fun unused(name: String): String {
        val folder = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), FOLDER)
        val base = name.substringBeforeLast('.')
        val end = name.substringAfterLast('.')
        return generateSequence(0) { it + 1 }.map { if (it == 0) name else "$base ($it).$end" }.first { !File(folder, it).exists() }
    }

    /** Imagem em Pictures/Biblioteca: aparece na galeria. */
    fun saveImage(context: Context, file: File, name: String): Boolean =
        if (Build.VERSION.SDK_INT >= 29) {
            put(context, file, name, MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "image/png", Environment.DIRECTORY_PICTURES)
        } else {
            write(context, file, name, "image/png", Environment.DIRECTORY_PICTURES) != null
        }

    /** Até o Android 9: grava o arquivo direto na pasta e avisa a galeria. */
    @Suppress("DEPRECATION")
    private fun write(context: Context, file: File, name: String, mime: String, dir: String): File? {
        if (!allowed(context)) return null
        val folder = File(Environment.getExternalStoragePublicDirectory(dir), FOLDER)
        folder.mkdirs()
        val to = File(folder, name)
        try {
            file.copyTo(to, overwrite = true)
        } catch (e: Exception) {
            to.delete() // sem espaço: não deixa meia cópia
            throw e
        }
        MediaScannerConnection.scanFile(context, arrayOf(to.path), arrayOf(mime), null)
        return to
    }

    /** Até o Android 9 o sistema não diz de quem é cada arquivo: o app anota os seus. */
    private fun prefs(context: Context) = context.getSharedPreferences("downloads", Context.MODE_PRIVATE)
    private fun own(context: Context): Set<String> = prefs(context).getStringSet("files", emptySet())!!
    private fun mine(context: Context, paths: Set<String>) = prefs(context).edit().putStringSet("files", paths).apply()

    @TargetApi(29)
    private fun put(context: Context, file: File, name: String, where: Uri, mime: String, dir: String): Boolean {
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

    /** Mantém só as [keep] cópias de segurança (.zip) mais novas entre as que ESTE app gravou. */
    fun prune(context: Context, prefix: String, keep: Int) {
        if (Build.VERSION.SDK_INT < 29) {
            if (!allowed(context)) return
            val there = own(context).map(::File).filter { it.exists() }
            val old = there.filter { it.name.startsWith(prefix) && it.name.endsWith(".zip") }.sortedByDescending { it.lastModified() }.drop(keep)
            old.forEach { it.delete() }
            mine(context, (there - old.toSet()).map { it.path }.toSet())
            return
        }
        val r = context.contentResolver
        val uri = MediaStore.Downloads.EXTERNAL_CONTENT_URI
        val ids = mutableListOf<Long>()
        r.query(
            uri,
            arrayOf(MediaStore.Downloads._ID),
            "${MediaStore.Downloads.OWNER_PACKAGE_NAME} = ? AND ${MediaStore.Downloads.DISPLAY_NAME} LIKE ? " +
                "AND ${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
            arrayOf(context.packageName, "$prefix%.zip", "%/$FOLDER/%"),
            "${MediaStore.Downloads.DATE_ADDED} DESC, ${MediaStore.Downloads._ID} DESC",
        )?.use { c -> while (c.moveToNext()) ids.add(c.getLong(0)) }
        ids.drop(keep).forEach { r.delete(ContentUris.withAppendedId(uri, it), null, null) }
    }
}
