package com.litter.android.ui.conversation

import android.content.Intent
import android.net.Uri
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.litter.android.state.AppComposerPayload
import com.litter.android.state.ComposerFileAttachment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class FilePreviewTest {
    private val uri = Uri.parse("content://documents/document/report.pdf")

    @Test
    fun pickedFileGrantsOnlyReadAndLeavesPromptUnchanged() {
        val picked = ComposerFileAttachment("Report", uri.toString(), uri)
        val preview = requireNotNull(picked.previewIntent())
        assertEquals(Intent.ACTION_VIEW, preview.action)
        assertEquals(uri, preview.data)
        assertEquals(Intent.FLAG_GRANT_READ_URI_PERMISSION, preview.flags)

        fun inputs(file: ComposerFileAttachment) =
            AppComposerPayload("Read", fileAttachments = listOf(file)).toAppStartTurnRequest("test").input

        assertEquals(inputs(picked.copy(pickedUri = null)), inputs(picked))
    }

    @Test
    fun pathAloneAndUnrelatedOrNonContentUrisCannotOpen() {
        val file = ComposerFileAttachment("Report", uri.toString())
        assertNull(file.previewIntent())
        assertNull(file.copy(pickedUri = Uri.parse("content://documents/other")).previewIntent())
        for (path in listOf("file:///report", "/report", "https://example.org", "content:///report")) {
            assertNull(ComposerFileAttachment("Report", path, Uri.parse(path)).previewIntent())
        }
    }
}
