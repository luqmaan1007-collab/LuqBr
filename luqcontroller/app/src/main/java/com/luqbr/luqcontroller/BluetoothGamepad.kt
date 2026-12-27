package com.luqbr.luqcontroller

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothHidDevice
import android.bluetooth.BluetoothHidDeviceAppSdpSettings
import android.bluetooth.BluetoothProfile
import android.content.Context
import android.os.Build
import java.util.concurrent.Executor

class BluetoothGamepad(
    private val context: Context,
    private val onStatus: (String) -> Unit
) {
    private var adapter: BluetoothAdapter? = BluetoothAdapter.getDefaultAdapter()
    private var hid: BluetoothHidDevice? = null
    private var registered = false
    private var buttons = 0
    private var leftX = 128
    private var leftY = 128
    private var rightX = 128
    private var rightY = 128
    private var leftTrigger = 0
    private var rightTrigger = 0

    private val executor = Executor { command ->
        android.os.Handler(android.os.Looper.getMainLooper()).post(command)
    }

    private val descriptor = byteArrayOf(
        0x05, 0x01, 0x09, 0x05, 0xA1.toByte(), 0x01,
        0x85.toByte(), 0x01,
        0x05, 0x09, 0x19, 0x01, 0x29, 0x10, 0x15, 0x00, 0x25, 0x01,
        0x95.toByte(), 0x10, 0x75, 0x01, 0x81.toByte(), 0x02,
        0x05, 0x01, 0x09, 0x39, 0x15, 0x00, 0x25, 0x07, 0x35, 0x00,
        0x46, 0x3B, 0x01, 0x65, 0x14, 0x75, 0x04, 0x95.toByte(), 0x01,
        0x81.toByte(), 0x42, 0x65, 0x00, 0x75, 0x04, 0x95.toByte(), 0x01,
        0x81.toByte(), 0x03,
        0x05, 0x01, 0x09, 0x30, 0x09, 0x31, 0x09, 0x33, 0x09, 0x34,
        0x09, 0x32, 0x09, 0x35, 0x15, 0x00, 0x26, 0xFF.toByte(), 0x00,
        0x75, 0x08, 0x95.toByte(), 0x06, 0x81.toByte(), 0x02,
        0xC0.toByte()
    )

    private val callback = object : BluetoothHidDevice.Callback() {
        override fun onAppStatusChanged(pluggedDevice: BluetoothDevice?, isRegistered: Boolean) {
            registered = isRegistered
            onStatus(if (isRegistered) {
                if (pluggedDevice != null) "Bluetooth HID host connected"
                else "HID gamepad registered · open PS5 Settings → Accessories → Bluetooth Accessories to pair"
            } else {
                "Bluetooth gamepad registration stopped"
            })
            if (isRegistered) sendReport()
        }

        override fun onConnectionStateChanged(device: BluetoothDevice, state: Int) {
            when (state) {
                BluetoothProfile.STATE_CONNECTED -> onStatus("Bluetooth host connected · test the sticks and buttons")
                BluetoothProfile.STATE_CONNECTING -> onStatus("Connecting to PlayStation…")
                BluetoothProfile.STATE_DISCONNECTED -> onStatus("Host disconnected · keep LuqController open and pair again from the PS5 Bluetooth Accessories screen")
                BluetoothProfile.STATE_DISCONNECTING -> onStatus("Disconnecting…")
            }
            if (state == BluetoothProfile.STATE_CONNECTED) sendReport()
        }
    }

    @SuppressLint("MissingPermission")
    fun start() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            onStatus("Bluetooth gamepad mode requires Android 9 or newer")
            return
        }
        val bluetooth = adapter
        if (bluetooth == null) {
            onStatus("This phone does not have Bluetooth")
            return
        }
        if (!bluetooth.isEnabled) {
            onStatus("Turn on Bluetooth in Android settings, then tap Start again")
            return
        }
        if (hid != null) {
            register()
            return
        }
        onStatus("Starting Bluetooth gamepad service…")
        val ok = bluetooth.getProfileProxy(context, object : BluetoothProfile.ServiceListener {
            override fun onServiceConnected(profile: Int, proxy: BluetoothProfile) {
                if (profile == BluetoothProfile.HID_DEVICE) {
                    hid = proxy as BluetoothHidDevice
                    register()
                }
            }

            override fun onServiceDisconnected(profile: Int) {
                if (profile == BluetoothProfile.HID_DEVICE) {
                    hid = null
                    registered = false
                    onStatus("Bluetooth gamepad service disconnected")
                }
            }
        }, BluetoothProfile.HID_DEVICE)
        if (!ok) onStatus("Android could not open the Bluetooth HID profile")
    }

    @SuppressLint("MissingPermission")
    private fun register() {
        val device = hid ?: return
        if (registered) {
            onStatus("Gamepad ready · make phone discoverable on Bluetooth")
            return
        }
        val sdp = BluetoothHidDeviceAppSdpSettings(
            "LuqController",
            "Wireless gamepad controller",
            "LuqBr",
            BluetoothHidDevice.SUBCLASS2_GAMEPAD,
            descriptor
        )
        val accepted = device.registerApp(sdp, null, null, executor, callback)
        onStatus(if (accepted) "Registering LuqController Bluetooth gamepad…" else "Android rejected HID gamepad registration")
    }

    @SuppressLint("MissingPermission")
    fun setButton(bit: Int, down: Boolean) {
        if (bit !in 0..15) return
        buttons = if (down) buttons or (1 shl bit) else buttons and (1 shl bit).inv()
        sendReport()
    }

    fun setAxis(axis: String, value: Float) {
        val v = ((value.coerceIn(-1f, 1f) * 127f) + 128f).toInt().coerceIn(0, 255)
        when (axis) {
            "LX" -> leftX = v
            "LY" -> leftY = v
            "RX" -> rightX = v
            "RY" -> rightY = v
        }
        sendReport()
    }

    @SuppressLint("MissingPermission")
    fun setSprint(pressed: Boolean) {
        buttons = if (pressed) buttons or (1 shl 7) else buttons and (1 shl 7).inv()
        rightTrigger = if (pressed) 255 else 0
        sendReport()
    }

    @SuppressLint("MissingPermission")
    private fun sendReport() {
        val service = hid ?: return
        if (!registered) return
        val host = service.connectedDevices.firstOrNull() ?: return
        val report = byteArrayOf(
            (buttons and 0xFF).toByte(),
            ((buttons shr 8) and 0xFF).toByte(),
            0x0F,
            leftX.toByte(),
            leftY.toByte(),
            rightX.toByte(),
            rightY.toByte(),
            leftTrigger.toByte(),
            rightTrigger.toByte()
        )
        service.sendReport(host, 1, report)
    }

    @SuppressLint("MissingPermission")
    fun close() {
        hid?.let {
            if (registered) it.unregisterApp()
            adapter?.closeProfileProxy(BluetoothProfile.HID_DEVICE, it)
        }
        hid = null
        registered = false
    }
}
