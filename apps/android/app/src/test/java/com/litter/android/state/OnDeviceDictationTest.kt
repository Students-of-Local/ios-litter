package com.litter.android.state

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OnDeviceDictationTest {
    @Test
    fun installedLanguageMustMatchTheRequestedRegionAndScript() {
        assertTrue(hasInstalledLanguage("en-US", listOf("en_us", "es-ES")))
        assertTrue(hasInstalledLanguage("zh-Hant-TW", listOf("zh-hant-tw")))
        assertFalse(hasInstalledLanguage("en-GB", listOf("en", "en-US")))
        assertFalse(hasInstalledLanguage("zh-Hant-TW", listOf("zh-Hans-TW")))
        assertFalse(hasInstalledLanguage("en-GB", emptyList()))
        for (tag in listOf("", " ", "-US", "und", "UND-US")) {
            assertFalse(hasInstalledLanguage(tag, listOf(tag)))
        }
    }

    @Test
    fun onlyAnActiveSessionAcceptsTheFinalResult() {
        for (phase in DictationPhase.entries) {
            assertNull(phase.transcript(emptyList()))
            assertNull(phase.transcript(listOf("   ")))
            assertNull(phase.transcript(null))
            val text = phase.transcript(listOf("  held  ", "alternative"))
            if (phase == DictationPhase.LISTENING || phase == DictationPhase.FINISHING) {
                assertEquals("held", text)
            } else {
                assertNull(text)
            }
        }
    }
}
