package br.app.biblioteca

import android.content.Context
import android.view.textservice.SentenceSuggestionsInfo
import android.view.textservice.SpellCheckerSession
import android.view.textservice.SuggestionsInfo
import android.view.textservice.TextInfo
import android.view.textservice.TextServicesManager
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * O corretor ortográfico do aparelho, com uma sessão para cada idioma.
 *
 * O do Flutter abre uma só, no idioma das configurações: num celular em
 * português, um trecho em francês ficava sem correção, ou inteiro sublinhado.
 */
class Spelling(context: Context) {
    private val service = context.getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE) as? TextServicesManager
    private val sessions = HashMap<String, Session>()

    /**
     * O que ele estranha em [text]: início, tamanho e sugestões de cada palavra.
     * Nulo se não há corretor no idioma [tag] ("fr", "pt-BR").
     */
    fun check(tag: String, text: String, result: MethodChannel.Result) {
        val open = sessions[tag]?.takeUnless { it.gone } ?: Session(service, Locale.forLanguageTag(tag)).also { sessions[tag] = it }
        open.ask(text, result)
    }

    fun close() {
        sessions.values.forEach { it.close() }
        sessions.clear()
    }

    private class Session(service: TextServicesManager?, locale: Locale) : SpellCheckerSession.SpellCheckerSessionListener {
        /** As respostas chegam na ordem das perguntas. */
        private val waiting = ArrayDeque<MethodChannel.Result>()

        // "false": o idioma pedido, e não o das configurações.
        private val checker = service?.newSpellCheckerSession(null, locale, this, false)

        val gone get() = checker?.isSessionDisconnected == true

        fun ask(text: String, result: MethodChannel.Result) {
            if (checker == null) return result.success(null)
            waiting.addLast(result)
            // O espaço: sem nada depois, ele toma o ponto final por parte da última
            // palavra e estranha "livre.".
            checker.getSentenceSuggestions(arrayOf(TextInfo("$text ")), 3)
        }

        fun close() {
            checker?.close()
        }

        override fun onGetSuggestions(results: Array<SuggestionsInfo?>?) = Unit

        override fun onGetSentenceSuggestions(results: Array<SentenceSuggestionsInfo?>?) {
            val odd = ArrayList<Map<String, Any>>()
            for (sentence in results.orEmpty().filterNotNull()) {
                for (i in 0 until sentence.suggestionsCount) {
                    val info = sentence.getSuggestionsInfoAt(i) ?: continue
                    if (info.suggestionsAttributes and SuggestionsInfo.RESULT_ATTR_LOOKS_LIKE_TYPO == 0) continue
                    odd += mapOf(
                        "at" to sentence.getOffsetAt(i),
                        "length" to sentence.getLengthAt(i),
                        "words" to (0 until info.suggestionsCount).mapNotNull { info.getSuggestionAt(it)?.takeIf(String::isNotBlank) },
                    )
                }
            }
            waiting.removeFirstOrNull()?.success(odd)
        }
    }
}
