package com.litter.android.ui.conversation

import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Path
import android.widget.Toast
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.litter.android.state.ComposerImageAttachment
import com.litter.android.ui.LitterTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private const val SIDE = 1024
private val inks = listOf("Black" to Color.Black, "Blue" to Color(0xFF0066E6), "Red" to Color(0xFFDF3038))

internal class SketchStroke(val ink: Int, start: Offset) {
    val path = Path().apply { moveTo(start.x, start.y) }
    var tip by mutableStateOf(start)
        private set

    fun extend(point: Offset) {
        path.lineTo(point.x, point.y)
        tip = point
    }
}

private fun android.graphics.Canvas.drawSketch(strokes: List<SketchStroke>) {
    drawColor(android.graphics.Color.WHITE)
    val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        strokeWidth = 8f
        strokeJoin = Paint.Join.ROUND
        strokeCap = Paint.Cap.ROUND
    }
    for (stroke in strokes) {
        pen.color = stroke.ink
        pen.style = Paint.Style.STROKE
        drawPath(stroke.path, pen)
        pen.style = Paint.Style.FILL
        drawCircle(stroke.tip.x, stroke.tip.y, pen.strokeWidth / 2, pen)
    }
}

internal fun sketchAttachment(strokes: List<SketchStroke>): ComposerImageAttachment? {
    if (strokes.isEmpty()) return null
    val image = Bitmap.createBitmap(SIDE, SIDE, Bitmap.Config.ARGB_8888)
    android.graphics.Canvas(image).drawSketch(strokes)
    image.setHasAlpha(false)
    return prepareBitmapAttachment(image)
}

@Composable
internal fun ComposerSketch(onCancel: () -> Unit, onAttach: (ComposerImageAttachment) -> Unit) {
    val strokes = remember { mutableStateListOf<SketchStroke>() }
    var ink by remember { mutableStateOf(Color.Black) }
    var saving by remember { mutableStateOf(false) }
    val editable = !saving && strokes.isNotEmpty()
    val context = LocalContext.current
    val cancel = { saving = false; onCancel() }

    if (saving) {
        LaunchedEffect(Unit) {
            val image = withContext(Dispatchers.Default) { sketchAttachment(strokes) }
            if (!saving) return@LaunchedEffect
            if (image != null) {
                onAttach(image)
            } else {
                saving = false
                Toast.makeText(context, "Could not attach sketch.", Toast.LENGTH_SHORT).show()
            }
        }
    }

    Dialog(onDismissRequest = cancel, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize(), color = LitterTheme.background) {
            Column(Modifier.safeDrawingPadding().padding(16.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    TextButton(onClick = cancel) { Text("Cancel") }
                    Spacer(Modifier.weight(1f))
                    Text("Sketch", color = LitterTheme.textPrimary)
                    Spacer(Modifier.weight(1f))
                    Button(enabled = editable, onClick = { saving = true }) { Text("Attach") }
                }
                Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                    Canvas(Modifier.aspectRatio(1f).clipToBounds().pointerInput(ink, saving) {
                        if (saving) return@pointerInput
                        awaitEachGesture {
                            val down = awaitFirstDown()
                            down.consume()
                            fun Offset.onPaper() = this * (SIDE.toFloat() / size.width.coerceAtLeast(1))
                            val stroke = SketchStroke(ink.toArgb(), down.position.onPaper())
                            strokes.add(stroke)
                            do {
                                val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                                change.consume()
                                stroke.extend(change.position.onPaper())
                            } while (change.pressed)
                        }
                    }) {
                        val canvas = drawContext.canvas.nativeCanvas
                        canvas.save()
                        canvas.scale(size.width / SIDE, size.height / SIDE)
                        canvas.drawSketch(strokes)
                        canvas.restore()
                    }
                }
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    TextButton(enabled = editable, onClick = { strokes.removeLastOrNull() }) { Text("Undo") }
                    Spacer(Modifier.weight(1f))
                    for ((name, color) in inks) {
                        Box(Modifier.size(48.dp).semantics { contentDescription = name }
                            .selectable(ink == color, role = Role.RadioButton) { ink = color }
                            .padding(6.dp).border(2.dp, if (ink == color) LitterTheme.accent else Color.Transparent, CircleShape)
                            .padding(5.dp).background(color, CircleShape).border(1.dp, Color.Gray, CircleShape))
                    }
                    Spacer(Modifier.weight(1f))
                    TextButton(enabled = editable, onClick = { strokes.clear() }) { Text("Clear") }
                }
            }
        }
    }
}
