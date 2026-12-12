package com.litter.android.ui.conversation

import android.net.Uri
import androidx.annotation.OptIn
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.ContentDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.ui.PlayerView
import com.litter.android.state.ComposerFileAttachment
import com.litter.android.ui.LitterTextStyle
import com.litter.android.ui.LitterTheme
import com.litter.android.ui.scaled
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal fun List<ComposerFileAttachment>.attachPickedFile(
    file: ComposerFileAttachment,
    uri: Uri,
): List<ComposerFileAttachment> {
    if (uri.toString() != file.path) return this
    val index = indexOfFirst { it.path == file.path }
    if (index >= 0 && this[index].pickedUri == uri) return this
    val picked = if (file.pickedUri == uri) file else file.copy(pickedUri = uri)
    return if (index < 0) this + picked else toMutableList().apply { this[index] = picked }
}

internal fun ComposerFileAttachment.playbackUri(): Uri? = pickedUri?.takeIf {
    it.scheme == "content" && !it.authority.isNullOrBlank() && it.toString() == path
}

internal enum class DraftMedia { Audio, Video }

internal fun draftMedia(type: String?): DraftMedia? = when (type?.lowercase()) {
    "audio/mpeg", "audio/mp3", "audio/mp4", "audio/x-m4a", "audio/wav", "audio/x-wav" -> DraftMedia.Audio
    "video/mp4", "video/quicktime" -> DraftMedia.Video
    else -> null
}

@Composable
internal fun ComposerMediaPreview(file: ComposerFileAttachment, active: MutableState<Uri?>) {
    val uri = file.playbackUri() ?: return
    val context = LocalContext.current
    key(uri) {
        var attempt by remember { mutableStateOf(0) }
        val kind by produceState<Result<DraftMedia?>?>(null, attempt) {
            value = null
            value = withContext(Dispatchers.IO) {
                try {
                    Result.success(draftMedia(context.contentResolver.getType(uri)))
                } catch (error: RuntimeException) {
                    Result.failure(error)
                }
            }
        }
        if (kind?.isFailure == true) {
            TextButton(onClick = { attempt++ }) {
                Text("Cannot access this file. Retry", color = LitterTheme.accent)
            }
        }
        val media = kind?.getOrNull()
        if (media != null) {
            val open = active.value == uri
            TextButton(onClick = { active.value = if (open) null else uri }) {
                Text(
                    if (open) "Close preview" else "Preview ${file.label}",
                    color = LitterTheme.accent,
                    fontSize = LitterTextStyle.footnote.scaled,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            if (open) DraftPlayer(uri, media, active)
        }
    }
}

@OptIn(UnstableApi::class)
@Composable
private fun DraftPlayer(uri: Uri, media: DraftMedia, active: MutableState<Uri?>) {
    val context = LocalContext.current
    var surface by remember { mutableStateOf<PlayerView?>(null) }
    var notice by remember { mutableStateOf<String?>("Opening media…") }
    LifecycleResumeEffect(uri, active) {
        if (active.value != uri) return@LifecycleResumeEffect onPauseOrDispose {}
        var current: ExoPlayer? = null

        fun release() {
            val player = current ?: return
            current = null
            surface?.player = null
            surface = null
            player.release()
        }

        fun failed() {
            release()
            notice = "Cannot play this file. Check its format and access."
        }

        try {
            val source = ProgressiveMediaSource.Factory(DataSource.Factory { ContentDataSource(context) })
                .createMediaSource(MediaItem.fromUri(uri))
            val player = ExoPlayer.Builder(context)
                .setAudioAttributes(AudioAttributes.DEFAULT, true)
                .setHandleAudioBecomingNoisy(true)
                .build()
            current = player
            player.addListener(object : Player.Listener {
                override fun onPlayerError(error: PlaybackException) {
                    if (current === player) failed()
                }

                override fun onEvents(player: Player, events: Player.Events) {
                    if (current !== player) return
                    notice = when {
                        player.playbackState == Player.STATE_BUFFERING -> "Loading media…"
                        player.duration == C.TIME_UNSET -> "Duration unavailable"
                        else -> null
                    }
                }
            })
            surface = PlayerView(context).apply {
                artworkDisplayMode = PlayerView.ARTWORK_DISPLAY_MODE_OFF
                setShowPreviousButton(false)
                setShowNextButton(false)
                if (media == DraftMedia.Audio) {
                    controllerShowTimeoutMs = 0
                    controllerHideOnTouch = false
                    setShowRewindButton(false)
                    setShowFastForwardButton(false)
                }
                this.player = player
            }
            player.setMediaSource(source)
            player.prepare()
        } catch (_: RuntimeException) {
            failed()
        }
        onPauseOrDispose {
            release()
            if (active.value == uri) active.value = null
        }
    }
    notice?.let { Text(it, color = LitterTheme.textMuted, fontSize = LitterTextStyle.footnote.scaled) }
    surface?.let { view ->
        AndroidView(
            factory = { view },
            modifier = Modifier.fillMaxWidth().height(if (media == DraftMedia.Audio) 112.dp else 196.dp),
        )
    }
}
