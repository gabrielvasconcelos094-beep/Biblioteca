package br.app.biblioteca

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

/** O cronômetro aberto, como o app o descreveu por último. */
class OpenTimer(val book: Int, val title: String, val running: Boolean, val since: Long, val elapsed: Long) {
    /** Segundos lidos até [now] (milissegundos). */
    fun seconds(now: Long) = if (running) ((now - since) / 1000).coerceAtLeast(0) else elapsed

    /** "12:03" ou "1:02:03", parado em [seconds]. */
    fun clock(now: Long): String {
        val s = seconds(now)
        val (h, m, r) = Triple(s / 3600, s / 60 % 60, s % 60)
        return if (h > 0) "%d:%02d:%02d".format(h, m, r) else "%d:%02d".format(m, r)
    }

    fun json(): String = JSONObject()
        .put("book", book).put("title", title).put("running", running).put("since", since).put("elapsed", elapsed).toString()

    companion object {
        fun parse(raw: String?): OpenTimer? = runCatching {
            JSONObject(raw!!).let { OpenTimer(it.getInt("book"), it.getString("title"), it.getBoolean("running"), it.getLong("since"), it.getLong("elapsed")) }
        }.getOrNull()
    }
}

/**
 * O cronômetro fora do app. A notificação e o widget pausam e retomam sem abrir
 * nada, mesmo com o app fechado: cada toque é anotado com a hora, e o app, dono
 * dos dados, o aplica no instante em que aconteceu (já, se estiver aberto).
 */
object TimerControl {
    private const val PREFS = "timer"
    private const val STATE = "state"
    private const val TAPS = "taps"
    private const val CHANNEL = "timer"
    private const val NOTICE = 2
    const val PAUSE = "br.app.biblioteca.PAUSE"
    const val RESUME = "br.app.biblioteca.RESUME"

    /** Avisa o app aberto de que há toques a aplicar. */
    @Volatile
    var onTap: (() -> Unit)? = null

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun state(context: Context): OpenTimer? = OpenTimer.parse(prefs(context).getString(STATE, null))

    /** O que o app diz do cronômetro; nulo quando não há nenhum aberto. */
    @Synchronized
    fun set(context: Context, data: Map<String, Any?>?) {
        val t = data?.let {
            OpenTimer((it["book"] as Number).toInt(), it["title"] as String, it["running"] as Boolean, (it["since"] as Number).toLong(), (it["elapsed"] as Number).toLong())
        }
        prefs(context).edit().putString(STATE, t?.json()).apply()
        draw(context, t)
    }

    @Synchronized
    fun tap(context: Context, pause: Boolean) {
        val t = state(context) ?: return
        if (t.running != pause) return
        val now = System.currentTimeMillis()
        val next = OpenTimer(t.book, t.title, !pause, now - t.seconds(now) * 1000, t.seconds(now))
        val taps = JSONArray(prefs(context).getString(TAPS, "[]")).put(JSONObject().put("pause", pause).put("at", now))
        prefs(context).edit().putString(STATE, next.json()).putString(TAPS, taps.toString()).apply()
        draw(context, next)
        onTap?.invoke()
    }

    /** Os toques ainda não aplicados; só saem uma vez. */
    @Synchronized
    fun takeTaps(context: Context): List<Map<String, Any>> {
        val l = JSONArray(prefs(context).getString(TAPS, "[]"))
        if (l.length() > 0) prefs(context).edit().remove(TAPS).apply()
        return (0 until l.length()).map { l.getJSONObject(it) }.map { mapOf("pause" to it.getBoolean("pause"), "at" to it.getLong("at")) }
    }

    /** Pausar ou retomar, sem abrir o app. */
    fun toggle(context: Context, pause: Boolean): PendingIntent = PendingIntent.getBroadcast(
        context, 0, Intent(context, TimerReceiver::class.java).setAction(if (pause) PAUSE else RESUME),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun draw(context: Context, t: OpenTimer?) {
        ReadingWidget.refresh(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (t == null) return manager.cancel(NOTICE)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.timer_channel), NotificationManager.IMPORTANCE_LOW),
            )
        }
        val notice = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_book)
            .setContentTitle(t.title)
            .setContentText(
                if (t.running) context.getString(R.string.timer_running)
                else context.getString(R.string.timer_paused, t.clock(0)),
            )
            .setOngoing(t.running)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_STOPWATCH)
            // Com senha no app, o título já chega sem o nome do livro.
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setShowWhen(t.running)
            .setUsesChronometer(t.running)
            .setWhen(if (t.running) t.since else System.currentTimeMillis())
            .setContentIntent(MainActivity.open(context, "timer"))
            .addAction(0, context.getString(if (t.running) R.string.timer_pause else R.string.timer_resume), toggle(context, t.running))
            .addAction(0, context.getString(R.string.timer_end), MainActivity.open(context, "finish"))
            .build()
        manager.notify(NOTICE, notice)
    }
}

/** Os botões da notificação e do widget. */
class TimerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            TimerControl.PAUSE -> TimerControl.tap(context, true)
            TimerControl.RESUME -> TimerControl.tap(context, false)
        }
    }
}
