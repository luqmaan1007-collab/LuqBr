package com.luqbr.luqcontroller

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.core.content.ContextCompat

private val Night = Color(0xFF101722)
private val Blue = Color(0xFF4C9BFF)
private val White = Color(0xFFF4F7FB)

class MainActivity : ComponentActivity() {
    private lateinit var gamepad: BluetoothGamepad
    private var connectionStatus by mutableStateOf("Bluetooth gamepad not started")

    private val discoverableLauncher = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        connectionStatus = if (it.resultCode == RESULT_OK) "Phone is discoverable · select LuqController on your PlayStation" else "Discoverability was not enabled · try again"
    }

    private val permissionLauncher = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        if (result.values.all { it }) startBluetoothGamepad()
        else connectionStatus = "Bluetooth permissions are required to use controller mode"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        gamepad = BluetoothGamepad(this) { connectionStatus = it }
        setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                ControllerScreen(connectionStatus, ::requestBluetoothAccess, gamepad)
            }
        }
    }

    private fun requestBluetoothAccess() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val needed = arrayOf(Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_ADVERTISE)
                .filter { ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED }
            if (needed.isNotEmpty()) {
                permissionLauncher.launch(needed.toTypedArray())
                return
            }
        }
        startBluetoothGamepad()
    }

    @SuppressLint("MissingPermission")
    private fun startBluetoothGamepad() {
        val adapter = BluetoothAdapter.getDefaultAdapter()
        if (adapter == null) {
            connectionStatus = "This phone does not support Bluetooth"
            return
        }
        if (!adapter.isEnabled) {
            connectionStatus = "Turn on Bluetooth in Android settings, then tap Connect again"
            startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE))
            return
        }
        gamepad.start()
        val discoverable = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE).apply {
            putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 300)
        }
        discoverableLauncher.launch(discoverable)
    }

    override fun onDestroy() {
        if (::gamepad.isInitialized) gamepad.close()
        super.onDestroy()
    }
}

@Composable
private fun ControllerScreen(status: String, onStart: () -> Unit, gamepad: BluetoothGamepad) {
    var left by remember { mutableStateOf(Offset.Zero) }
    var right by remember { mutableStateOf(Offset.Zero) }
    Column(
        Modifier.fillMaxSize().background(Night).padding(horizontal = 14.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.weight(1f)) {
                Text("LUQCONTROLLER", color = White, fontSize = 19.sp, fontWeight = FontWeight.Black)
                Text("WIRELESS BLUETOOTH GAMEPAD", color = Blue, fontSize = 10.sp, fontWeight = FontWeight.Bold)
            }
            Button(onClick = onStart, colors = ButtonDefaults.buttonColors(containerColor = Blue), contentPadding = PaddingValues(horizontal = 14.dp, vertical = 8.dp)) {
                Text("CONNECT", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 11.sp)
            }
        }
        Text(status, color = Color(0xFFB8C6D8), fontSize = 10.sp, maxLines = 2)
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("MOVE", color = Color.LightGray, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                VirtualStick("LEFT STICK", left) {
                    left = it
                    gamepad.setAxis("LX", it.x)
                    gamepad.setAxis("LY", it.y)
                }
            }
            Column(Modifier.weight(1.35f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                HoldButton("PASS", "✕", Color(0xFF246A9D), Modifier.fillMaxWidth(.82f).height(48.dp), { gamepad.setButton(0, true) }, { gamepad.setButton(0, false) })
                Spacer(Modifier.height(7.dp))
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                    HoldButton("SPRINT", "R2", Color(0xFF28664D), Modifier.weight(1f).height(46.dp), { gamepad.setSprint(true) }, { gamepad.setSprint(false) })
                    Spacer(Modifier.width(7.dp))
                    HoldButton("SKILLS", "L1", Color(0xFF62508E), Modifier.weight(1f).height(46.dp), { gamepad.setButton(4, true) }, { gamepad.setButton(4, false) })
                }
                Spacer(Modifier.height(7.dp))
                HoldButton("SHOOT", "○", Color(0xFF9B3F42), Modifier.fillMaxWidth(.82f).height(48.dp), { gamepad.setButton(1, true) }, { gamepad.setButton(1, false) })
                Text("Hold PASS / SHOOT to charge · use right stick for skills", color = Color(0xFF9EADBF), fontSize = 8.sp)
            }
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("SKILLS", color = Color.LightGray, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                VirtualStick("RIGHT STICK", right) {
                    right = it
                    gamepad.setAxis("RX", it.x)
                    gamepad.setAxis("RY", it.y)
                }
            }
        }
    }
}

@Composable
private fun VirtualStick(label: String, value: Offset, onMove: (Offset) -> Unit) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(Modifier.size(136.dp).pointerInput(Unit) {
            fun update(position: Offset) {
                val c = Offset(size.width / 2f, size.height / 2f)
                val radius = size.minDimension * .34f
                val delta = position - c
                val length = delta.getDistance()
                val scale = if (length > radius) radius / length else 1f
                onMove(Offset((delta.x * scale / radius).coerceIn(-1f, 1f), (delta.y * scale / radius).coerceIn(-1f, 1f)))
            }
            detectDragGestures(onDragStart = ::update, onDragEnd = { onMove(Offset.Zero) }, onDragCancel = { onMove(Offset.Zero) }) { change, _ ->
                update(change.position)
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
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
            Text(glyph, color = White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            Text(title, color = White, fontSize = 11.sp, fontWeight = FontWeight.Black)
        }
    }
}
