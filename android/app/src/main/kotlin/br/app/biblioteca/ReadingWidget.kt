package br.app.biblioteca

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate

/**
 * Widget "Lendo agora": a capa, a página e um toque para marcar o progresso. O app
 * grava os dados quando mudam; aqui só se desenha.
 */
class ReadingWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context, manager, ids)

    /** Mudou de tamanho: a capa entra ou sai. */
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        draw(context, manager, intArrayOf(id))

    companion object {
        private const val PREFS = "widget"
        private const val KEY = "reading"

        fun save(context: Context, data: Map<String, Any?>) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, JSONObject(data).toString()).apply()
            refresh(context)
        }

        fun refresh(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, ReadingWidget::class.java))
            if (ids.isNotEmpty()) draw(context, m, ids)
        }

        private fun draw(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            val d = runCatching { JSONObject(raw ?: "{}") }.getOrDefault(JSONObject())
            val views = RemoteViews(context.packageName, R.layout.widget_reading)
            fun show(id: Int, on: Boolean) = views.setViewVisibility(id, if (on) View.VISIBLE else View.GONE)
            val id = d.optInt("id", 0)
            views.setInt(R.id.widget_back, "setColorFilter", d.optLong("ink", 0xFF451A38).toInt())
            if (id == 0) {
                views.setTextViewText(R.id.widget_title, context.getString(R.string.widget_empty))
                views.setTextViewText(R.id.widget_page, context.getString(R.string.widget_empty_hint))
                show(R.id.widget_page, true)
                for (v in intArrayOf(R.id.widget_cover, R.id.widget_bar, R.id.widget_buttons)) show(v, false)
                views.setOnClickPendingIntent(R.id.widget_root, MainActivity.open(context, "home"))
                return ids.forEach { manager.updateAppWidget(it, views) }
            }

            views.setTextViewText(R.id.widget_title, d.optString("title"))
            views.setTextViewText(R.id.widget_page, d.optString("page"))
            show(R.id.widget_page, true)
            val percent = d.optInt("percent", -1)
            show(R.id.widget_bar, percent >= 0)
            views.setProgressBar(R.id.widget_bar, 100, percent.coerceAtLeast(0), false)
            val cover = d.optString("cover").takeIf { it.isNotEmpty() }?.let(::thumbnail)
            show(R.id.widget_cover, cover != null)
            if (cover != null) views.setImageViewBitmap(R.id.widget_cover, cover)

            show(R.id.widget_buttons, true)
            views.setOnClickPendingIntent(R.id.widget_read, MainActivity.open(context, "page:$id"))
            // "Hoje" só vale para o dia em que foi gravado.
            val today = if (d.optString("day") == LocalDate.now().toString()) d.optString("today") else ""
            show(R.id.widget_today, today.isNotEmpty())
            views.setTextViewText(R.id.widget_today, today)
            views.setOnClickPendingIntent(R.id.widget_root, MainActivity.open(context, "book:$id"))
            for (i in ids) {
                // Estreito, o texto e os botões valem mais que a capa.
                val width = manager.getAppWidgetOptions(i).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                show(R.id.widget_cover, cover != null && (width == 0 || width >= 240))
                manager.updateAppWidget(i, views)
            }
        }

        /** Miniatura de cantos arredondados: o widget tem limite de memória para imagens. */
        private fun thumbnail(path: String): Bitmap? {
            val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, size)
            if (size.outHeight <= 0) return null
            var sample = 1
            while (size.outHeight / (sample * 2) >= 400) sample *= 2
            val raw = BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample }) ?: return null
            val out = Bitmap.createBitmap(raw.width, raw.height, Bitmap.Config.ARGB_8888)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = BitmapShader(raw, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP) }
            val r = raw.width * .045f
            Canvas(out).drawRoundRect(0f, 0f, raw.width.toFloat(), raw.height.toFloat(), r, r, paint)
            return out
        }
    }
}
