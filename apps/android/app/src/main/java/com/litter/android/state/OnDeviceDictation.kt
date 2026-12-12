package com.litter.android.state

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.annotation.RequiresApi
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

internal fun hasInstalledLanguage(tag: String, installed: List<String>): Boolean =
    tag.substringBefore('-').let { it.isNotBlank() && !it.equals("und", true) } &&
        installed.any { it.replace('_', '-').equals(tag, true) }

internal enum class DictationPhase {
    CHECKING, PERMISSION, LISTENING, FINISHING, FAILED, CLOSED;

    fun transcript(results: List<String>?): String? = when (this) {
        LISTENING, FINISHING -> results?.firstOrNull()?.trim()?.takeIf { it.isNotEmpty() }
        else -> null
    }
}

@RequiresApi(33)
internal class OnDeviceDictation(
    private val context: Context,
    private val tag: String,
    private val onTranscript: (String) -> Unit,
) : RecognitionListener, RecognitionSupportCallback {
    var phase by mutableStateOf(DictationPhase.CHECKING)
        private set
    var error = ""
        private set
    private var recognizer: SpeechRecognizer? = null
    private val request = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE, tag)
        .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)

    fun prepare() {
        if (phase != DictationPhase.CHECKING || recognizer != null) return
        try {
            if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) {
                return fail("On-device dictation is unavailable on this phone.")
            }
            val engine = SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
            recognizer = engine
            engine.setRecognitionListener(this)
            engine.checkRecognitionSupport(request, context.mainExecutor, this)
        } catch (_: RuntimeException) {
            fail("Could not check on-device dictation.")
        }
    }

    override fun onSupportResult(recognitionSupport: RecognitionSupport) {
        if (phase != DictationPhase.CHECKING) return
        if (!hasInstalledLanguage(tag, recognitionSupport.installedOnDeviceLanguages)) {
            return fail("Install the $tag offline speech language in Android settings to dictate on device.")
        }
        phase = DictationPhase.PERMISSION
    }

    fun permission(granted: Boolean) {
        if (phase != DictationPhase.PERMISSION) return
        if (!granted) return fail("Microphone permission is required to dictate.")
        phase = DictationPhase.LISTENING
        try {
            recognizer?.startListening(request)
        } catch (_: RuntimeException) {
            fail("The microphone could not start.")
        }
    }

    fun stop() {
        if (phase != DictationPhase.LISTENING) return
        phase = DictationPhase.FINISHING
        try {
            recognizer?.stopListening()
        } catch (_: RuntimeException) {
            fail("Could not finish dictation.")
        }
    }

    override fun onEndOfSpeech() {
        if (phase == DictationPhase.LISTENING) phase = DictationPhase.FINISHING
    }

    override fun onResults(results: Bundle?) {
        if (phase != DictationPhase.LISTENING && phase != DictationPhase.FINISHING) return
        val text = phase.transcript(results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION))
            ?: return fail("No speech recognized. Try again.")
        close()
        onTranscript(text)
    }

    override fun onError(error: Int) {
        fail(when (error) {
            SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission is required to dictate."
            SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech recognized. Try again."
            else -> "On-device dictation is unavailable for $tag."
        })
    }

    fun timeout() = fail("On-device dictation timed out.")

    private fun fail(reason: String) {
        if (phase == DictationPhase.CLOSED || phase == DictationPhase.FAILED) return
        error = reason
        phase = DictationPhase.FAILED
        release()
    }

    fun close() {
        phase = DictationPhase.CLOSED
        release()
    }

    private fun release() {
        val engine = recognizer ?: return
        recognizer = null
        runCatching { engine.cancel() }
        runCatching { engine.destroy() }
    }

    override fun onReadyForSpeech(params: Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(rmsdB: Float) {}
    override fun onBufferReceived(buffer: ByteArray?) {}
    override fun onPartialResults(partialResults: Bundle?) {}
    override fun onEvent(eventType: Int, params: Bundle?) {}
}
