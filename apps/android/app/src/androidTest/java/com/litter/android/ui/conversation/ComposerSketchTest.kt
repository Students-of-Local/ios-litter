package com.litter.android.ui.conversation

import android.graphics.BitmapFactory
import android.graphics.Color
import androidx.compose.ui.geometry.Offset
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ComposerSketchTest {
    @Test
    fun sketchKeepsInkAndWhitePaperInTheDraftImage() {
        assertNull(sketchAttachment(emptyList()))
        val line = SketchStroke(Color.BLACK, Offset(640f, 768f))
        line.extend(Offset(896f, 768f))
        val file = requireNotNull(sketchAttachment(listOf(line)))
        val image = BitmapFactory.decodeByteArray(file.data, 0, file.data.size)
        assertEquals("image/jpeg", file.mimeType)
        assertEquals(1024, image.width)
        assertEquals(1024, image.height)
        assertTrue(Color.red(image.getPixel(768, 768)) < 50)
        assertTrue(Color.red(image.getPixel(50, 50)) > 240)
    }
}
