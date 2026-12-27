package com.luqbr.luqcontroller

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val Night = Color(0xFF101722)
private val Blue = Color(0xFF4C9BFF)
private val White = Color(0xFFF4F7FB)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility = 4 or 1024 or 4096 or 512
        setContent { MaterialTheme(colorScheme = darkColorScheme()) { ControllerScreen() } }
    }
}

@Composable
private fun ControllerScreen() {
    var status by remember { mutableStateOf("Layout ready · Remote Play bridge not connected") }
    var left by remember { mutableStateOf(Offset.Zero) }
    var right by remember { mutableStateOf(Offset.Zero) }
    var skillsMode by remember { mutableStateOf(false) }
    val sink = remember { ControllerInputRouter { event -> status = "Input: $event · bridge not connected" } }
    Column(Modifier.fillMaxSize().background(Night).padding(horizontal = 18.dp, vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.weight(1f)) {
                Text("LUQCONTROLLER", color = White, fontSize = 19.sp, fontWeight = FontWeight.Black)
                Text("FOOTBALL EDITION  ·  FC 25 / FIFA 22", color = Blue, fontSize = 10.sp)
            }
            Text("PS5 / PS4", color = White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.height(6.dp))
        Text(status, color = Color(0xFF9EADBF), fontSize = 10.sp, maxLines = 1)
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.Start) {
                Text("MOVE", color = Color.LightGray, fontSize = 10.sp)
                VirtualStick("LEFT STICK", left, { left = it; sink.axis("LEFT_X", it.x); sink.axis("LEFT_Y", it.y) })
            }
            Column(Modifier.weight(1.25f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                HoldButton("PASS", "✕", Color(0xFF246A9D), Modifier.fillMaxWidth(.78f).height(54.dp), { sink.button("CROSS", true) }, { sink.button("CROSS", false) })
                Spacer(Modifier.height(8.dp))
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                    HoldButton("SPRINT", "R2", Color(0xFF28664D), Modifier.weight(1f).height(48.dp), { sink.button("R2", true) }, { sink.button("R2", false) })
                    Spacer(Modifier.width(8.dp))
                    HoldButton("SKILLS", "L1", Color(0xFF62508E), Modifier.weight(1f).height(48.dp), { skillsMode = true; sink.button("L1", true) }, { skillsMode = false; sink.button("L1", false) })
                }
                Spacer(Modifier.height(8.dp))
                HoldButton("SHOOT", "○", Color(0xFF9B3F42), Modifier.fillMaxWidth(.78f).height(54.dp), { sink.button("CIRCLE", true) }, { sink.button("CIRCLE", false) })
                Text(if (skillsMode) "SKILL MODIFIER HELD · use right stick" else "Hold PASS / SHOOT to charge", color = Color(0xFF9EADBF), fontSize = 9.sp)
            }
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                Text("SKILLS / AIM", color = Color.LightGray, fontSize = 10.sp)
                VirtualStick("RIGHT STICK", right, { right = it; sink.axis("RIGHT_X", it.x); sink.axis("RIGHT_Y", it.y) })
            }
        }
    }
}

@Composable
private fun VirtualStick(label: String, value: Offset, onMove: (Offset) -> Unit) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(Modifier.size(142.dp).pointerInput(Unit) {
            detectDragGestures(onDragEnd = { onMove(Offset.Zero) }, onDragCancel = { onMove(Offset.Zero) }) { change, _ ->
                val centerPoint = Offset(size.width / 2f, size.height / 2f)
                val radius = size.minDimension * .34f
                val p = change.position - centerPoint
                val length = p.getDistance()
                val scale = if (length > radius) radius / length else 1f
                onMove(Offset((p.x * scale / radius).coerceIn(-1f, 1f), (p.y * scale / radius).coerceIn(-1f, 1f)))
                change.consume()
            }
        }) {
            val r = size.minDimension * .43f
            drawCircle(Color(0xFF34465B), r)
            drawCircle(Color(0xFF60758D), r, style = androidx.compose.ui.graphics.drawscope.Stroke(3.dp.toPx()))
            drawCircle(Color(0xFF182433), r * .52f)
            drawCircle(Blue, r * .28f, center = center + Offset(value.x * r * .62f, value.y * r * .62f))
        }
        Text(label, color = Color(0xFF9EADBF), fontSize = 9.sp)
    }
}

@Composable
private fun HoldButton(title: String, glyph: String, color: Color, modifier: Modifier, onDown: () -> Unit, onUp: () -> Unit) {
    Box(modifier.background(color, RoundedCornerShape(14.dp)).pointerInput(title) {
        detectTapGestures(onPress = {
            onDown()
            try { awaitRelease() } finally { onUp() }
        })
    }, contentAlignment = Alignment.Center) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(glyph, color = White, fontSize = 20.sp, fontWeight = FontWeight.Bold)
            Text(title, color = White, fontSize = 12.sp, fontWeight = FontWeight.Black)
        }
    }
}

private class ControllerInputRouter(private val emit: (String) -> Unit) {
    fun button(name: String, down: Boolean) = emit("$name " + if (down) "DOWN" else "UP")
    fun axis(name: String, value: Float) = emit(name + "=" + "%.2f".format(value))
}
