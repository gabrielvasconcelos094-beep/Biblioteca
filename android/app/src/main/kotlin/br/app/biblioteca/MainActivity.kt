package br.app.biblioteca

import android.Manifest
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

// local_auth (biometria) exige FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var launch: MethodChannel? = null
    private val spelling by lazy { Spelling(this) }
    private var pending: String? = null

    /** Quem espera a resposta ao pedido de acesso aos arquivos (até o Android 9). */
    private var storage: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Recriada pelo Android depois de fechada na memória: o atalho ou o aviso
        // que a abriu da primeira vez já foi atendido e não pode se repetir.
        if (savedInstanceState != null) intent = Intent(Intent.ACTION_MAIN)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Atalho do ícone ou widget que abriu o app: o Flutter pergunta quando está pronto.
        pending = takeTarget(intent)
        launch = MethodChannel(messenger, "br.app.biblioteca/launch").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "initial") {
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }

        val device = MethodChannel(messenger, "br.app.biblioteca/device")
        // Pausa ou retomada na notificação ou no widget, com o app aberto.
        TimerControl.onTap = { main.post { device.invokeMethod("timerTap", null) } }
        device.setMethodCallHandler { call, result ->
            when (call.method) {
                "keepOn" -> {
                    if (call.arguments as? Boolean == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                "beep" -> {
                    beep()
                    result.success(null)
                }
                "hideInRecents" -> {
                    if (Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(call.arguments as? Boolean != true)
                    result.success(null)
                }
                "askStorage" -> {
                    if (Downloads.allowed(this)) {
                        result.success(true)
                    } else {
                        storage?.success(false)
                        storage = result
                        requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), STORAGE)
                    }
                }
                "copyToDownloads" -> {
                    val path = call.argument<String>("path")!!
                    val name = call.argument<String>("name")!!
                    background(result) { Downloads.copy(applicationContext, File(path), name) }
                }
                "pruneDownloads" -> {
                    val prefix = call.argument<String>("prefix")!!
                    val keep = call.argument<Int>("keep")!!
                    background(result) { Downloads.prune(applicationContext, prefix, keep) }
                }
                "openUrl" -> {
                    result.success(openUrl(call.arguments as String))
                }
                "printPdf" -> {
                    val path = call.argument<String>("path")!!
                    val name = call.argument<String>("name")!!
                    result.success(PdfPrint.start(this, File(path), name))
                }
                "readText" -> {
                    val path = call.arguments as String
                    background(result) { PageText.read(applicationContext, path) }
                }
                "spelling" -> spelling.check(call.argument<String>("language")!!, call.argument<String>("text")!!, result)
                "saveImage" -> {
                    val path = call.argument<String>("path")!!
                    val name = call.argument<String>("name")!!
                    background(result) { Downloads.saveImage(applicationContext, File(path), name) }
                }
                "widget" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = call.arguments as Map<String, Any?>
                    background(result) { ReadingWidget.save(applicationContext, data) }
                }
                "timer" -> {
                    val data = call.arguments<Map<String, Any?>>()
                    background(result) { TimerControl.set(applicationContext, data) }
                }
                "timerTaps" -> result.success(TimerControl.takeTaps(applicationContext))
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TimerControl.onTap = null
        spelling.close()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != STORAGE) return
        storage?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        storage = null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeTarget(intent)?.let { launch?.invokeMethod("open", it) }
    }

    /** Lê o destino uma vez só: girar a tela não pode repetir o atalho. */
    private fun takeTarget(intent: Intent?): String? {
        val t = intent?.getStringExtra(TARGET) ?: return null
        // Reaberto pela lista de recentes: a intenção antiga não vale mais.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        intent.removeExtra(TARGET)
        return t
    }

    /** Abre no navegador da pessoa; falso se o aparelho não tem nenhum. */
    private fun openUrl(url: String): Boolean = try {
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE))
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private fun beep() {
        try {
            // No canal das notificações: o modo silencioso cala o bipe.
            val tone = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 60)
            tone.startTone(ToneGenerator.TONE_PROP_BEEP, 90)
            main.postDelayed({ tone.release() }, 250)
        } catch (_: RuntimeException) {
            // sem recurso de áudio livre: a vibração e a moldura verde bastam
        }
    }

    private fun background(result: MethodChannel.Result, job: () -> Any?) {
        io.execute {
            val r = runCatching(job)
            main.post {
                r.fold({ result.success(if (it is Unit) null else it) }, { result.error("falhou", it.message, null) })
            }
        }
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }

    companion object {
        const val TARGET = "target"
        private const val STORAGE = 28

        /** Abre o app num destino ("timer", "book:12"), a partir da notificação ou do widget. */
        fun open(context: Context, target: String): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            // A ação diferente por destino é o que mantém os pedidos separados.
            Intent(context, MainActivity::class.java)
                .setAction("br.app.biblioteca.$target")
                .putExtra(TARGET, target)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
