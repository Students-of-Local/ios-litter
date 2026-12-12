package com.litter.android.ui.conversation

import android.content.ContentProvider
import android.content.ContentResolver
import android.content.ContentValues
import android.content.ContextWrapper
import android.content.Intent
import android.database.MatrixCursor
import android.net.Uri
import android.provider.OpenableColumns
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.filters.SdkSuppress
import com.litter.android.state.AppComposerPayload
import com.litter.android.state.ComposerFileAttachment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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

    @Test
    @SdkSuppress(minSdkVersion = 29)
    fun documentWithMetadataCanDisappearBeforeOpening() {
        val provider = object : ContentProvider() {
            override fun onCreate() = true
            override fun getType(uri: Uri) = "application/pdf"
            override fun query(
                uri: Uri, projection: Array<out String>?, selection: String?,
                selectionArgs: Array<out String>?, sortOrder: String?,
            ) = MatrixCursor(arrayOf(OpenableColumns.DISPLAY_NAME)).apply {
                addRow(arrayOf("Report.pdf"))
            }
            override fun openFile(uri: Uri, mode: String): android.os.ParcelFileDescriptor =
                throw java.io.FileNotFoundException()
            override fun insert(uri: Uri, values: ContentValues?) = null
            override fun delete(uri: Uri, where: String?, args: Array<out String>?) = 0
            override fun update(uri: Uri, values: ContentValues?, where: String?, args: Array<out String>?) = 0
        }
        val resolver = ContentResolver.wrap(provider)
        val context = object : ContextWrapper(null) {
            override fun getContentResolver() = resolver
        }
        val picked = (readPickedComposerAttachment(context, uri) as PickedComposerAttachment.File).attachment
        assertEquals("Report", picked.label)
        assertEquals(uri, picked.previewIntent()?.data)
        assertFalse(resolver.canOpenForPreview(uri))
    }
}
