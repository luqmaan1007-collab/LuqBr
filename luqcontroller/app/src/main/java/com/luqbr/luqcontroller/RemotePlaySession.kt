package com.luqbr.luqcontroller

import android.view.Surface
import com.metallic.chiaki.lib.ConnectInfo
import com.metallic.chiaki.lib.ControllerState
import com.metallic.chiaki.lib.Event
import com.metallic.chiaki.lib.Session

class RemotePlaySession(
    private val connectInfo: ConnectInfo,
    private val onEvent: (Event) -> Unit
) {
    private var session: Session? = null

    @Synchronized
    fun start(): String {
        if (session != null) return "Remote Play session already started"
        return try {
            val created = Session(connectInfo, null, false)
            created.eventCallback = onEvent
            val result = created.start()
            if (!result.isSuccess) {
                created.dispose()
                "Remote Play could not start: $result"
            } else {
                session = created
                "Remote Play session starting"
            }
        } catch (error: Exception) {
            "Remote Play initialization failed: ${error.message ?: error.javaClass.simpleName}"
        }
    }

    @Synchronized
    fun setSurface(surface: Surface?) {
        session?.setSurface(surface)
    }

    @Synchronized
    fun sendControllerState(state: ControllerState) {
        session?.setControllerState(state)
    }

    @Synchronized
    fun submitLoginPin(pin: String) {
        session?.setLoginPin(pin)
    }

    @Synchronized
    fun close() {
        val active = session ?: return
        session = null
        active.stop()
        active.dispose()
    }
}
