package br.app.biblioteca

import android.content.Context
import android.net.Uri
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.File

/**
 * Texto de uma foto, reconhecido no próprio aparelho: o modelo vai dentro do app
 * e nada sai para a internet. Chamar fora da thread principal.
 */
object PageText {
    fun read(context: Context, path: String): Map<String, Any> {
        // Já vira a imagem conforme a orientação gravada pela câmera.
        val image = InputImage.fromFilePath(context, Uri.fromFile(File(path)))
        val upright = image.rotationDegrees % 180 == 0
        val client = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        try {
            val found = Tasks.await(client.process(image))
            val words = ArrayList<String>()
            val boxes = ArrayList<Int>() // esquerda, topo, direita, base, linha, bloco
            var line = 0
            found.textBlocks.forEachIndexed { block, b ->
                for (l in b.lines) {
                    for (e in l.elements) {
                        val r = e.boundingBox ?: continue
                        words.add(e.text)
                        boxes.addAll(listOf(r.left, r.top, r.right, r.bottom, line, block))
                    }
                    line++
                }
            }
            return mapOf(
                "width" to if (upright) image.width else image.height,
                "height" to if (upright) image.height else image.width,
                "words" to words,
                "boxes" to boxes.toIntArray(),
            )
        } finally {
            client.close()
        }
    }
}
