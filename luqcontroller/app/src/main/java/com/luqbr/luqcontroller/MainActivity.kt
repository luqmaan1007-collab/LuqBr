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
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.snapshots.SnapshotStateList
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import kotlin.math.roundToInt

private val Night = Color(0xFF101722)
private val Blue = Color(0xFF4C9BFF)
private val White = Color(0xFFF4F7FB)

private data class CustomPadButton(
    val id: Int,
    val label: String,
    val bit: Int,
    val x: Float,
    val y: Float
)

private val buttonMappings = listOf(
    "CROSS" to 0, "CIRCLE" to 1, "SQUARE" to 2, "TRIANGLE" to 3,
    "L1" to 4, "R1" to 5, "L2" to 6, "R2" to 7,
    "OPTIONS" to 8, "SHARE" to 9, "L3" to 10, "R3" to 11,
    "PS" to 12, "TOUCHPAD" to 13, "EXTRA 1" to 14, "EXTRA 2" to 15
)

class MainActivity : ComponentActivity() {
    private lateinit var gamepad: BluetoothGamepad
    private var connectionStatus by mutableStateOf("Bluetooth gamepad not started")

    private val discoverableLauncher = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        connectionStatus = "Bluetooth HID is running. On PS5 open Settings → Accessories → Bluetooth Accessories and try pairing LuqController. Keep this app open."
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
    var editing by remember { mutableStateOf(false) }
    var showAddDialog by remember { mutableStateOf(false) }
    var showPs5Guide by remember { mutableStateOf(false) }
    var newLabel by remember { mutableStateOf("") }
    var selectedMapping by remember { mutableStateOf("CROSS") }
    val customButtons = remember { mutableStateListOf<CustomPadButton>() }
    var nextId by remember { mutableIntStateOf(1) }

    Column(
        Modifier.fillMaxSize().background(Color(0xFF080F20)).padding(horizontal = 16.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.weight(1f)) {
                Text("LUQCONTROLLER", color = White, fontSize = 21.sp, fontWeight = FontWeight.Black, letterSpacing = 1.2.sp)
                Text("PLAYSTATION-STYLE REMOTE DECK", color = Color(0xFF83B9FF), fontSize = 9.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.4.sp)
            }
            TextButton(onClick = { showPs5Guide = true }) {
                Text("PS5 GUIDE", color = Color(0xFF9CCBFF), fontWeight = FontWeight.Bold, fontSize = 10.sp)
            }
            TextButton(onClick = { editing = !editing }) {
                Text(if (editing) "SAVE LAYOUT" else "CUSTOMIZE", color = Color(0xFF9CCBFF), fontWeight = FontWeight.Bold, fontSize = 10.sp)
            }
            Button(onClick = onStart, colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF2678E8)), shape = RoundedCornerShape(18.dp), contentPadding = PaddingValues(horizontal = 18.dp, vertical = 10.dp)) {
                Text("PAIR PS5", color = Color.White, fontWeight = FontWeight.Black, fontSize = 11.sp)
            }
        }
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = Color(0xFF14243B)),
            shape = RoundedCornerShape(16.dp)
        ) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(9.dp).background(if (status.contains("Connected", true)) Color(0xFF4BE0A1) else Color(0xFF4C9BFF), RoundedCornerShape(50)))
                Spacer(Modifier.width(9.dp))
                Column(Modifier.weight(1f)) {
                    Text(if (status.contains("Connected", true)) "CONSOLE LINK ACTIVE" else "BLUETOOTH LINK", color = White, fontSize = 10.sp, fontWeight = FontWeight.Black)
                    Text(status, color = Color(0xFFB5C9E3), fontSize = 9.sp, maxLines = 2)
                }
                if (editing) {
                    OutlinedButton(onClick = { newLabel = ""; selectedMapping = "CROSS"; showAddDialog = true }, contentPadding = PaddingValues(horizontal = 10.dp, vertical = 5.dp)) {
                        Text("+ BUTTON", fontSize = 9.sp)
                    }
                }
            }
        }
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = Color(0xFF182235)),
            shape = RoundedCornerShape(14.dp)
        ) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 13.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("USB-C", color = Color(0xFF8CBFFF), fontSize = 11.sp, fontWeight = FontWeight.Black)
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text("WIRED CONTROLLER MODE", color = White, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                    Text("Not available on standard Android. Requires root and kernel USB HID gadget support; a cable alone cannot enable it.", color = Color(0xFFB5C9E3), fontSize = 8.sp, maxLines = 2)
                }
                Text("UNAVAILABLE", color = Color(0xFFFFC56D), fontSize = 8.sp, fontWeight = FontWeight.Black)
            }
        }
        BoxWithConstraints(Modifier.fillMaxSize()) {
            Row(
                Modifier.fillMaxSize().background(Color(0xFF0D192D), RoundedCornerShape(24.dp)).padding(horizontal = 8.dp, vertical = 5.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("MOVEMENT", color = Color(0xFF8CBFFF), fontSize = 9.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                    VirtualStick("LEFT STICK", left) {
                        left = it
                        gamepad.setAxis("LX", it.x)
                        gamepad.setAxis("LY", it.y)
                    }
                }
                Column(Modifier.weight(1.35f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                        HoldButton("THROUGH / GK RUSH", "△", Color(0xFF287A62), Modifier.fillMaxWidth(.92f).height(43.dp),
                            { gamepad.setButton(3, true) }, { gamepad.setButton(3, false) })
                    }
                    Spacer(Modifier.height(5.dp))
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        HoldButton("PASS", "✕", Color(0xFF246A9D), Modifier.weight(1f).height(43.dp),
                            { gamepad.setButton(0, true) }, { gamepad.setButton(0, false) })
                        HoldButton("LOB / CROSS", "□", Color(0xFF62508E), Modifier.weight(1f).height(43.dp),
                            { gamepad.setButton(2, true) }, { gamepad.setButton(2, false) })
                    }
                    Spacer(Modifier.height(5.dp))
                    ShotGestureButton(
                        modifier = Modifier.fillMaxWidth(.94f).height(58.dp),
                        onShootDown = { gamepad.setButton(1, true) },
                        onShootUp = { gamepad.setButton(1, false) },
                        onChip = {
                            gamepad.setButton(4, true)
                            gamepad.setButton(1, true)
                            gamepad.setButton(1, false)
                            gamepad.setButton(4, false)
                        },
                        onPowerShot = {
                            gamepad.setButton(4, true)
                            gamepad.setButton(5, true)
                            gamepad.setButton(1, true)
                            gamepad.setButton(1, false)
                            gamepad.setButton(5, false)
                            gamepad.setButton(4, false)
                        }
                    )
                    Spacer(Modifier.height(5.dp))
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        HoldButton("SPRINT", "R2", Color(0xFF28664D), Modifier.weight(1f).height(43.dp),
                            { gamepad.setSprint(true) }, { gamepad.setSprint(false) })
                        HoldButton("SKILL MOD", "L1", Color(0xFF62508E), Modifier.weight(1f).height(43.dp),
                            { gamepad.setButton(4, true) }, { gamepad.setButton(4, false) })
                        HoldButton("FINESSE", "R1", Color(0xFF8A6236), Modifier.weight(1f).height(43.dp),
                            { gamepad.setButton(5, true) }, { gamepad.setButton(5, false) })
                    }
                    Text("Hold SHOOT to charge · Swipe ↑ for CHIP · Swipe ↔ for POWER SHOT · Hold △ for GK rush",
                        color = Color(0xFF9EADBF), fontSize = 8.sp)
                }
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("SKILL MOVES", color = Color(0xFF8CBFFF), fontSize = 9.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                    VirtualStick("RIGHT STICK", right) {
                        right = it
                        gamepad.setAxis("RX", it.x)
                        gamepad.setAxis("RY", it.y)
                    }
                }
            }
            customButtons.forEach { button ->
                CustomButtonControl(
                    button = button,
                    editing = editing,
                    parentWidth = constraints.maxWidth.toFloat(),
                    parentHeight = constraints.maxHeight.toFloat(),
                    onMove = { moved ->
                        val index = customButtons.indexOfFirst { it.id == moved.id }
                        if (index >= 0) customButtons[index] = moved
                    },
                    onDown = { gamepad.setButton(button.bit, true) },
                    onUp = { gamepad.setButton(button.bit, false) },
                    onDelete = { customButtons.removeAll { it.id == button.id } }
                )
            }
        }
    }

    if (showPs5Guide) {
        AlertDialog(
            onDismissRequest = { showPs5Guide = false },
            title = { Text("Connect LuqController to PS5") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("1. On PS5, open Settings → System → Remote Play and enable Enable Remote Play.")
                    Text("2. For wake-from-rest support, open Settings → System → Power Saving → Features Available in Rest Mode. Enable Stay Connected to the Internet and Enable Turning on PS5 from Network.")
                    Text("3. Connect your Galaxy A16 and PS5 to the same home network. Ethernet for PS5 and Wi-Fi for the phone is recommended.")
                    Text("4. For manual Remote Play registration, on PS5 open Settings → System → Remote Play → Link Device and keep the displayed one-time code ready.")
                    Text("5. In a Remote Play client, select Add/Register Console, choose PS5, enter your PSN account ID and the one-time code, then save the registered console.")
                    Text("6. Select the registered PS5 and start the stream. Keep the console on or in Rest Mode.")
                    Divider()
                    Text("IMPORTANT: LuqController's in-app discovery, registration and streaming screens are not finished in this build. The steps above prepare your PS5, but this app cannot connect to it yet. The Bluetooth gamepad mode is separate and PS5 may reject generic Bluetooth controllers.", color = Color(0xFFFFC56D), fontWeight = FontWeight.SemiBold)
                }
            },
            confirmButton = {
                TextButton(onClick = { showPs5Guide = false }) { Text("GOT IT") }
            }
        )
    }

    if (showAddDialog) {
        AlertDialog(
            onDismissRequest = { showAddDialog = false },
            title = { Text("Add controller button") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    OutlinedTextField(
                        value = newLabel,
                        onValueChange = { newLabel = it.take(14) },
                        label = { Text("Button label") },
                        placeholder = { Text("e.g. DRIBBLE") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters)
                    )
                    var expanded by remember { mutableStateOf(false) }
                    Box {
                        OutlinedButton(onClick = { expanded = true }, modifier = Modifier.fillMaxWidth()) {
                            Text("Controller input: $selectedMapping")
                        }
                        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
                            buttonMappings.forEach { (name, _) ->
                                DropdownMenuItem(text = { Text(name) }, onClick = {
                                    selectedMapping = name
                                    expanded = false
                                })
                            }
                        }
                    }
                    Text("After adding, turn on Edit Layout and drag the button to any position.", color = Color(0xFFB8C6D8), fontSize = 12.sp)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    val mapping = buttonMappings.first { it.first == selectedMapping }
                    val label = newLabel.trim().ifBlank { mapping.first }
                    customButtons.add(CustomPadButton(nextId++, label, mapping.second, .5f, .5f))
                    editing = true
                    showAddDialog = false
                }) { Text("ADD") }
            },
            dismissButton = { TextButton(onClick = { showAddDialog = false }) { Text("CANCEL") } }
        )
    }
}

@Composable
private fun ShotGestureButton(
    modifier: Modifier,
    onShootDown: () -> Unit,
    onShootUp: () -> Unit,
    onChip: () -> Unit,
    onPowerShot: () -> Unit
) {
    var dragX by remember { mutableFloatStateOf(0f) }
    var dragY by remember { mutableFloatStateOf(0f) }
    Box(
        modifier
            .background(Color(0xFF9B3F42), RoundedCornerShape(14.dp))
            .pointerInput(Unit) {
                detectDragGestures(
                    onDragStart = { dragX = 0f; dragY = 0f },
                    onDrag = { change, amount ->
                        dragX += amount.x
                        dragY += amount.y
                        change.consume()
                    },
                    onDragEnd = {
                        if (dragY < -28f && kotlin.math.abs(dragY) > kotlin.math.abs(dragX)) onChip()
                        else if (kotlin.math.abs(dragX) > 28f) onPowerShot()
                    }
                )
            }
            .pointerInput(Unit) {
                detectTapGestures(onPress = {
                    onShootDown()
                    try { awaitRelease() } finally { onShootUp() }
                })
            },
        contentAlignment = Alignment.Center
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                Text("○", color = White, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                Text("SHOOT", color = White, fontSize = 12.sp, fontWeight = FontWeight.Black)
            }
            Text("HOLD = POWER UP  ·  ↑ CHIP  ·  ↔ POWER SHOT", color = White, fontSize = 7.sp, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun CustomButtonControl(
    button: CustomPadButton,
    editing: Boolean,
    parentWidth: Float,
    parentHeight: Float,
    onMove: (CustomPadButton) -> Unit,
    onDown: () -> Unit,
    onUp: () -> Unit,
    onDelete: () -> Unit
) {
    val width = 76.dp
    val height = 48.dp
    Box(
        Modifier.offset {
            IntOffset(
                (button.x * parentWidth - 38.dp.toPx()).roundToInt(),
                (button.y * parentHeight - 24.dp.toPx()).roundToInt()
            )
        }.size(width, height)
            .background(if (editing) Color(0xFF38516C) else Color(0xFF315D85), RoundedCornerShape(13.dp))
            .pointerInput(editing, button.id, parentWidth, parentHeight) {
                if (editing) {
                    detectDragGestures { change, drag ->
                        change.consume()
                        onMove(button.copy(
                            x = (button.x + drag.x / parentWidth).coerceIn(.06f, .94f),
                            y = (button.y + drag.y / parentHeight).coerceIn(.08f, .92f)
                        ))
                    }
                } else {
                    detectTapGestures(onPress = {
                        onDown()
                        try { awaitRelease() } finally { onUp() }
                    })
                }
            },
        contentAlignment = Alignment.Center
    ) {
        Text(button.label, color = White, fontSize = 10.sp, fontWeight = FontWeight.Black, maxLines = 2)
        if (editing) {
            Box(Modifier.align(Alignment.TopEnd).size(22.dp).pointerInput(button.id) { detectTapGestures { onDelete() } }, contentAlignment = Alignment.Center) { Text("×", color = Color.White, fontSize = 14.sp) }
        }
    }
}

@Composable
private fun VirtualStick(label: String, value: Offset, onMove: (Offset) -> Unit) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(Modifier.size(136.dp).pointerInput(Unit) {
            fun update(position: Offset) {
                val c = Offset(size.width / 2f, size.height / 2f)
                val radius = minOf(size.width, size.height) * .34f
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
            val r = minOf(size.width, size.height) * .43f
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
