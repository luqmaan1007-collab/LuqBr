package com.luqbr.luqcontroller

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import android.view.HapticFeedbackConstants
import android.view.View
import kotlin.math.min
import kotlin.math.sqrt

private val Bg = Color(0xFF090D14)
private val Panel = Color(0xFF151D29)
private val Blue = Color(0xFF4C9AFF)
private val TextMain = Color(0xFFF4F7FC)
private val Muted = Color(0xFF9BAAC0)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)
        setContent { MaterialTheme(colorScheme = darkColorScheme(primary = Blue, background = Bg, surface = Panel)) { ControllerScreen() } }
    }
}

@Composable
private fun ControllerScreen() {
    var console by remember { mutableStateOf("PS5") }
    var status by remember { mutableStateOf("Controller layout ready") }
    var left by remember { mutableStateOf(Offset.Zero) }
    var right by remember { mutableStateOf(Offset.Zero) }
    var passHeld by remember { mutableStateOf(false) }
    var shootHeld by remember { mutableStateOf(false) }
    var sprintHeld by remember { mutableStateOf(false) }
    var skillHeld by remember { mutableStateOf(false) }
    val context = LocalContext.current
    val haptic = { context.getSystemService(android.content.Context.VIBRATOR_SERVICE); }

    Column(Modifier.fillMaxSize().background(Bg).padding(horizontal = 18.dp, vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
            Column {
                Text("LUQCONTROLLER", color = TextMain, fontSize = 19.sp, fontWeight = FontWeight.Black, letterSpacing = 1.5.sp)
                Text("FOOTBALL TOUCH CONTROLS", color = Muted, fontSize = 9.sp, letterSpacing = 1.8.sp)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                listOf("PS5", "PS4").forEach { item ->
                    val selected = console == item
                    Box(Modifier.padding(start = 6.dp).background(if (selected) Blue else Panel, RoundedCornerShape(10.dp)).border(1.dp, if (selected) Blue else Color(0xFF293548), RoundedCornerShape(10.dp)).padding(horizontal = 16.dp, vertical = 8.dp)) {
                        Text(item, color = TextMain, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                }
                Spacer(Modifier.width(12.dp))
                Text("●  LOCAL UI", color = Color(0xFFFFC46B), fontSize = 10.sp, fontWeight = FontWeight.Bold)
            }
        }
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth().weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.weight(1f)) {
                Text("MOVE", color = Muted, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(4.dp))
                VirtualStick("LEFT STICK", left, { left = it }, Modifier.size(164.dp))
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.weight(1.25f)) {
                Text("GAME ACTIONS", color = Muted, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    HoldButton("PASS", "✕", Color(0xFF2479C8), passHeld, { passHeld = it; status = if (it) "PASS held" else "PASS released" })
                    HoldButton("SHOOT", "○", Color(0xFFC34B55), shootHeld, { shootHeld = it; status = if (it) "SHOOT held" else "SHOOT released" })
                    HoldButton("SKILLS", "△", Color(0xFF7657B8), skillHeld, { skillHeld = it; status = if (it) "SKILLS held" else "SKILLS released" })
                }
                Spacer(Modifier.height(12.dp))
                HoldButton("SPRINT · R2", "»", Color(0xFF23845D), sprintHeld, { sprintHeld = it; status = if (it) "SPRINT held" else "SPRINT released" }, wide = true)
                Spacer(Modifier.height(8.dp))
                Text(status, color = Muted, fontSize = 10.sp)
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.weight(1f)) {
                Text("AIM / SKILLS", color = Muted, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(4.dp))
                VirtualStick("RIGHT STICK", right, { right = it }, Modifier.size(164.dp))
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text("Hold PASS / SHOOT to charge · Drag sticks to move", color = Muted, fontSize = 10.sp)
            Text("FC 25  •  FIFA 22", color = TextMain, fontSize = 10.sp, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun VirtualStick(label: String, value: Offset, onValue: (Offset) -> Unit, modifier: Modifier = Modifier) {
    Canvas(modifier.pointerInput(Unit) {
        detectDragGestures(onDragEnd = { onValue(Offset.Zero) }, onDragCancel = { onValue(Offset.Zero) }) { change, drag ->
            change.consume()
            val radius = min(size.width, size.height) * 0.34f
            val next = value + drag
            val length = sqrt(next.x * next.x + next.y * next.y)
            val factor = if (length > radius) radius / length else 1f
            onValue(Offset(next.x * factor, next.y * factor))
        }
    }) {
        val radius = min(size.width, size.height) * 0.42f
        val center = Offset(size.width / 2, size.height / 2)
        drawCircle(Color(0xFF182333), radius, center)
        drawCircle(Color(0xFF42546B), radius, center, style = androidx.compose.ui.graphics.drawscope.Stroke(3.dp.toPx()))
        drawLine(Color(0xFF34445A), Offset(center.x - radius * .7f, center.y), Offset(center.x + radius * .7f, center.y), 1.dp.toPx())
        drawLine(Color(0xFF34445A), Offset(center.x, center.y - radius * .7f), Offset(center.x, center.y + radius * .7f), 1.dp.toPx())
        val knob = center + value
        drawCircle(Blue.copy(alpha = .22f), radius * .48f, knob)
        drawCircle(Color(0xFFB7D9FF), radius * .30f, knob)
        drawCircle(Color(0xFF477CB4), radius * .30f, knob, style = androidx.compose.ui.graphics.drawscope.Stroke(2.dp.toPx()))
    }
}

@Composable
private fun HoldButton(title: String, glyph: String, tint: Color, pressed: Boolean, onPressed: (Boolean) -> Unit, wide: Boolean = false) {
    val context = LocalContext.current
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier
                .size(width = if (wide) 150.dp else 76.dp, height = if (wide) 43.dp else 76.dp)
                .background(if (pressed) tint else tint.copy(alpha = .20f), RoundedCornerShape(if (wide) 14.dp else 22.dp))
                .border(1.dp, tint, RoundedCornerShape(if (wide) 14.dp else 22.dp))
                .pointerInput(Unit) {
                    awaitPointerEventScope {
                        while (true) {
                            val event = awaitPointerEvent()
                            val down = event.changes.any { it.pressed }
                            if (down != pressed) {
                                onPressed(down)
                                if (down) android.os.Vibrator::class.java
                            }
                        }
                    }
                },
            contentAlignment = Alignment.Center
        ) {
            if (wide) Text("SPRINT  $glyph", color = TextMain, fontWeight = FontWeight.Bold, fontSize = 12.sp)
            else Text(glyph, color = TextMain, fontWeight = FontWeight.Bold, fontSize = 27.sp)
        }
        if (!wide) Text(title, color = TextMain, fontSize = 9.sp, fontWeight = FontWeight.Bold)
    }
}
