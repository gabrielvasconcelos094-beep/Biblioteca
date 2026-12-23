package br.app.biblioteca

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate

/**
 * Widget "Lendo agora": a capa, a página e um toque para começar a contar. O app
 * grava os dados quando mudam; aqui só se desenha.
 */
class ReadingWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context, manager, ids)

    companion object {
        private const val PREFS = "widget"
        private const val KEY = "reading"

        fun save(context: Context, data: Map<String, Any?>) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, JSONObject(data).toString()).apply()
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, ReadingWidget::class.java))
            if (ids.isNotEmpty()) draw(context, m, ids)
        }

        private fun draw(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            val d = runCatching { JSONObject(raw ?: "{}") }.getOrDefault(JSONObject())
            val views = RemoteViews(context.packageName, R.layout.widget_reading)
            val id = d.optInt("id", 0)
            views.setInt(R.id.widget_back, "setColorFilter", d.optLong("ink", 0xFF006566).toInt())
            if (id == 0) {
                views.setTextViewText(R.id.widget_title, context.getString(R.string.widget_empty))
                views.setTextViewText(R.id.widget_page, context.getString(R.string.widget_empty_hint))
                views.setViewVisibility(R.id.widget_cover, View.GONE)
                views.setViewVisibility(R.id.widget_bar, View.GONE)
                views.setViewVisibility(R.id.widget_read, View.GONE)
                views.setViewVisibility(R.id.widget_today, View.GONE)
                views.setOnClickPendingIntent(R.id.widget_root, open(context, "home", 0))
            } else {
                views.setTextViewText(R.id.widget_title, d.optString("title"))
                views.setTextViewText(R.id.widget_page, d.optString("page"))
                val percent = d.optInt("percent", -1)
                views.setViewVisibility(R.id.widget_bar, if (percent < 0) View.GONE else View.VISIBLE)
                views.setProgressBar(R.id.widget_bar, 100, percent.coerceAtLeast(0), false)
                val cover = d.optString("cover").takeIf { it.isNotEmpty() }?.let(::thumbnail)
                views.setViewVisibility(R.id.widget_cover, if (cover == null) View.GONE else View.VISIBLE)
                if (cover != null) views.setImageViewBitmap(R.id.widget_cover, cover)
                // "Hoje" só vale para o dia em que foi gravado.
                val today = if (d.optString("day") == LocalDate.now().toString()) d.optString("today") else ""
                views.setViewVisibility(R.id.widget_today, if (today.isEmpty()) View.GONE else View.VISIBLE)
                views.setTextViewText(R.id.widget_today, today)
                views.setViewVisibility(R.id.widget_read, View.VISIBLE)
                views.setOnClickPendingIntent(R.id.widget_root, open(context, "book:$id", 1))
                views.setOnClickPendingIntent(R.id.widget_read, open(context, "read:$id", 2))
            }
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun open(context: Context, target: String, code: Int): PendingIntent {
            val i = Intent(context, MainActivity::class.java)
                .setAction("br.app.biblioteca.$target")
                .putExtra(MainActivity.TARGET, target)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(context, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /** Miniatura: o widget tem limite de memória para imagens. */
        private fun thumbnail(path: String): Bitmap? {
            val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, size)
            if (size.outHeight <= 0) return null
            var sample = 1
            while (size.outHeight / (sample * 2) >= 260) sample *= 2
            return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
        }
    }
}
