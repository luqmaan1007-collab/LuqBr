package com.luqbr.luqcontroller

import android.content.Context
import android.util.Base64
import android.view.Surface
import com.metallic.chiaki.lib.*
import java.net.InetSocketAddress

class ChiakiRemotePlay(
    context: Context,
    private val onStatus: (String) -> Unit,
    private val onHosts: (List<DiscoveryHost>) -> Unit,
    private val onLoginPinRequest: (Boolean) -> Unit
) {
    private val preferences = context.getSharedPreferences("chiaki_remote_play", Context.MODE_PRIVATE)
    private var discovery: DiscoveryService? = null
    private var registration: Regist? = null
    private var session: Session? = null
    private var surface: Surface? = null
    private var controller = ControllerState()

    @Synchronized
    fun startDiscovery() {
        if (discovery != null) return
        try {
            onStatus("Searching the local network for PS5 consoles…")
            discovery = DiscoveryService(
                DiscoveryServiceOptions(16U, 3U, 500U, InetSocketAddress("255.255.255.255", 987))
            ) { hosts -> onHosts(hosts.filter { it.hostAddr != null }) }
        } catch (error: Exception) {
            onStatus("PS5 discovery failed: ${error.message ?: error.javaClass.simpleName}")
        }
    }

    @Synchronized
    fun stopDiscovery() {
        discovery?.dispose()
        discovery = null
    }

    fun register(host: DiscoveryHost, psnOnlineId: String, psnAccountIdHex: String, pin: String) {
        val address = host.hostAddr ?: run {
            onStatus("The PS5 did not provide a network address")
            return
        }
        val accountId = try {
            val decoded = Base64.decode(psnAccountIdHex.trim(), Base64.DEFAULT)
            require(decoded.size == RegistInfo.ACCOUNT_ID_SIZE)
            decoded
        } catch (_: Exception) {
            onStatus("PSN Account ID must be the Base64 value that decodes to exactly 8 bytes")
            return
        }
        val pinValue = pin.toIntOrNull()
        if (pinValue == null || pin.length != 8) {
            onStatus("Enter the 8-digit code shown by PS5 → Settings → System → Remote Play → Link Device")
            return
        }
        synchronized(this) {
            registration?.dispose()
            registration = null
        }
        try {
            onStatus("Registering this phone with ${host.hostName ?: "PS5"}…")
            registration = Regist(
                RegistInfo(
                    target = if (host.isPS5) com.metallic.chiaki.lib.Target.PS5_1 else com.metallic.chiaki.lib.Target.PS4_10,
                    host = address,
                    broadcast = false,
                    psnOnlineId = psnOnlineId.ifBlank { null },
                    psnAccountId = accountId,
                    pin = pinValue
                ),
                ChiakiLog(ChiakiLog.Level.ALL.value) { _, _ -> }
            ) { event ->
                when (event) {
                    is RegistEventSuccess -> {
                        val registered = event.host
                        preferences.edit()
                            .putString("host", address)
                            .putBoolean("ps5", registered.target.isPS5)
                            .putString("regist_key", Base64.encodeToString(registered.rpRegistKey, Base64.NO_WRAP))
                            .putString("rp_key", Base64.encodeToString(registered.rpKey, Base64.NO_WRAP))
                            .apply()
                        onStatus("PS5 registration successful · starting Remote Play…")
                        connect(address, registered.target.isPS5, registered.rpRegistKey, registered.rpKey)
                        synchronized(this) {
                            registration?.dispose()
                            registration = null
                        }
                    }
                    RegistEventFailed -> onStatus("PS5 registration failed. Check the PSN Account ID and generate a fresh Link Device code.")
                    RegistEventCanceled -> onStatus("PS5 registration was cancelled")
                }
            }
        } catch (error: Exception) {
            onStatus("Could not start PS5 registration: ${error.message ?: error.javaClass.simpleName}")
        }
    }

    @Synchronized
    fun reconnectSaved() {
        val host = preferences.getString("host", null)
        val registKey = decode("regist_key")
        val rpKey = decode("rp_key")
        if (host == null || registKey == null || rpKey == null) {
            onStatus("No registered PS5 yet. Search for your console and register it first.")
            return
        }
        connect(host, preferences.getBoolean("ps5", true), registKey, rpKey)
    }

    @Synchronized
    private fun connect(host: String, ps5: Boolean, registKey: ByteArray, rpKey: ByteArray) {
        session?.stop()
        session?.dispose()
        session = null
        try {
            val profile = ConnectVideoProfile.preset(
                VideoResolutionPreset.RES_720P,
                VideoFPSPreset.FPS_60,
                Codec.CODEC_H264
            )
            val info = ConnectInfo(ps5, host, registKey, rpKey, profile)
            val created = Session(info, null, false)
            surface?.let { created.setSurface(it) }
            created.eventCallback = { event ->
                when (event) {
                    ConnectedEvent -> onStatus("PS5 Remote Play connected")
                    is LoginPinRequestEvent -> { onStatus(if (event.pinIncorrect) "PS5 rejected the previous login PIN" else "PS5 login PIN required"); onLoginPinRequest(event.pinIncorrect) }
                    is QuitEvent -> onStatus("Remote Play ended: ${event.reasonString ?: event.reason}")
                    is RumbleEvent -> Unit
                }
            }
            val result = created.start()
            if (!result.isSuccess) {
                created.dispose()
                onStatus("Remote Play could not start: $result")
            } else {
                session = created
                onStatus("Connecting to PS5 Remote Play…")
            }
        } catch (error: Exception) {
            onStatus("Remote Play initialization failed: ${error.message ?: error.javaClass.simpleName}")
        }
    }

    private fun decode(key: String): ByteArray? = preferences.getString(key, null)?.let {
        try { Base64.decode(it, Base64.NO_WRAP) } catch (_: Exception) { null }
    }

    @Synchronized
    fun attachSurface(surface: Surface?) {
        this.surface = surface
        session?.setSurface(surface)
    }

    @Synchronized
    fun submitLoginPin(pin: String) {
        session?.setLoginPin(pin)
    }

    @Synchronized
    fun setButton(index: Int, down: Boolean) {
        val mask = when (index) {
            0 -> ControllerState.BUTTON_CROSS
            1 -> ControllerState.BUTTON_MOON
            2 -> ControllerState.BUTTON_BOX
            3 -> ControllerState.BUTTON_PYRAMID
            4 -> ControllerState.BUTTON_L1
            5 -> ControllerState.BUTTON_R1
            8 -> ControllerState.BUTTON_OPTIONS
            9 -> ControllerState.BUTTON_SHARE
            10 -> ControllerState.BUTTON_L3
            11 -> ControllerState.BUTTON_R3
            12 -> ControllerState.BUTTON_PS
            13 -> ControllerState.BUTTON_TOUCHPAD
            else -> 0U
        }
        if (mask != 0U) {
            controller.buttons = if (down) controller.buttons or mask else controller.buttons and mask.inv()
            session?.setControllerState(controller)
        }
        if (index == 6) setTrigger(false, if (down) 255 else 0)
        if (index == 7) setTrigger(true, if (down) 255 else 0)
    }

    @Synchronized
    fun setAxis(axis: String, value: Float) {
        val v = (value.coerceIn(-1f, 1f) * Short.MAX_VALUE).toInt().toShort()
        when (axis) {
            "LX" -> controller.leftX = v
            "LY" -> controller.leftY = v
            "RX" -> controller.rightX = v
            "RY" -> controller.rightY = v
        }
        session?.setControllerState(controller)
    }

    @Synchronized
    fun setSprint(pressed: Boolean) = setTrigger(true, if (pressed) 255 else 0)

    @Synchronized
    private fun setTrigger(right: Boolean, value: Int) {
        if (right) controller.r2State = value.toUByte() else controller.l2State = value.toUByte()
        session?.setControllerState(controller)
    }

    @Synchronized
    fun close() {
        stopDiscovery()
        registration?.stop()
        registration?.dispose()
        registration = null
        session?.stop()
        session?.dispose()
        session = null
    }
}
