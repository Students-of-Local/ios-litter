package com.litter.android.ui.conversation

import android.net.Uri
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.litter.android.state.ComposerFileAttachment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ComposerMediaPreviewTest {
    @Test
    fun exactPickerGrantIsRequiredEvenUnderOneAuthority() {
        val uri = Uri.parse("content://documents/document/audio%3A42")
        val other = Uri.parse("content://documents/document/audio%3A43")
        val file = ComposerFileAttachment("Recording", uri.toString())
        assertNull(file.playbackUri())
        assertNull(file.copy(pickedUri = other).playbackUri())
        for (suffix in listOf("?version=2", "#chapter")) {
            assertNull(file.copy(pickedUri = Uri.parse("$uri$suffix")).playbackUri())
        }
        val first = emptyList<ComposerFileAttachment>().attachPickedFile(file, uri)
        assertEquals(uri, first.single().playbackUri())
        assertEquals(first, first.attachPickedFile(file, uri))
        assertEquals(first, listOf(file).attachPickedFile(file, uri))
        assertEquals(first, first.attachPickedFile(file, other))
        for (path in listOf("/song.mp3", "content:///song.mp3", "file:///song.mp3", "https://example.org/song.mp3")) {
            assertNull(ComposerFileAttachment("Recording", path, Uri.parse(path)).playbackUri())
        }
    }

    @Test
    fun onlyKnownProgressiveTypesGetAPlayer() {
        for (type in listOf("audio/mpeg", "audio/mp3", "audio/mp4", "audio/x-m4a", "audio/wav", "audio/x-wav")) {
            assertEquals(DraftMedia.Audio, draftMedia(type))
        }
        assertEquals(DraftMedia.Video, draftMedia("VIDEO/MP4"))
        assertEquals(DraftMedia.Video, draftMedia("video/quicktime"))
        for (type in listOf(null, "application/octet-stream", "audio/x-mpegurl", "application/vnd.apple.mpegurl", "application/pdf")) {
            assertNull(draftMedia(type))
        }
    }
}
