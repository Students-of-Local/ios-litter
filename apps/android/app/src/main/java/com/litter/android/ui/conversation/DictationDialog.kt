package com.litter.android.ui.conversation

import android.Manifest
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.RequiresApi
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.litter.android.state.DictationPhase
import com.litter.android.state.OnDeviceDictation
import java.util.Locale
import kotlinx.coroutines.delay

@RequiresApi(33)
@Composable
internal fun DictationDialog(
    onDismiss: () -> Unit,
    onRemote: () -> Unit,
    onTranscript: (String) -> Unit,
    onRealtime: (() -> Unit)? = null,
) {
    var local by remember { mutableStateOf(false) }
    if (!local) {
        AlertDialog(
            onDismissRequest = onDismiss,
            title = { Text("Voice input") },
            text = {
                Column {
                    TextButton(onClick = { local = true }) { Text("Dictate on device") }
                    TextButton(onClick = { onDismiss(); onRemote() }) { Text("Transcribe with OpenAI") }
                    if (onRealtime != null) {
                        TextButton(onClick = { onDismiss(); onRealtime() }) { Text("Start realtime voice") }
                    }
                }
            },
            confirmButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
        )
        return
    }

    val context = LocalContext.current
    val tag = remember { Locale.getDefault().stripExtensions().toLanguageTag() }
    val session = remember {
        OnDeviceDictation(context, tag) { text ->
            onTranscript(text)
            onDismiss()
        }
    }
    val cancel = { session.close(); onDismiss() }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission(), session::permission)
    DisposableEffect(session) {
        session.prepare()
        onDispose { session.close() }
    }
    LifecycleEventEffect(Lifecycle.Event.ON_STOP) { cancel() }
    val phase = session.phase
    LaunchedEffect(phase) {
        when (phase) {
            DictationPhase.PERMISSION -> {
                try {
                    permission.launch(Manifest.permission.RECORD_AUDIO)
                } catch (_: RuntimeException) {
                    session.permission(false)
                }
                delay(60_000)
            }
            DictationPhase.CHECKING, DictationPhase.FINISHING -> delay(10_000)
            DictationPhase.LISTENING -> delay(60_000)
            else -> return@LaunchedEffect
        }
        if (session.phase == phase) session.timeout()
    }

    AlertDialog(
        onDismissRequest = cancel,
        title = { Text("On-device dictation") },
        text = {
            Text(when (phase) {
                DictationPhase.CHECKING -> "Checking offline speech for $tag…"
                DictationPhase.PERMISSION -> "Waiting for microphone permission…"
                DictationPhase.LISTENING -> "Listening in $tag…"
                DictationPhase.FINISHING -> "Finishing dictation…"
                DictationPhase.FAILED -> session.error
                DictationPhase.CLOSED -> ""
            })
        },
        confirmButton = {
            if (phase == DictationPhase.LISTENING) {
                TextButton(onClick = session::stop) { Text("Stop") }
            }
        },
        dismissButton = {
            TextButton(onClick = cancel) { Text(if (phase == DictationPhase.FAILED) "Close" else "Cancel") }
        },
    )
}
