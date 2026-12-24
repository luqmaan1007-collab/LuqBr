package com.chessly.ai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.view.accessibility.AccessibilityEvent

/**
 * User-enabled gesture bridge. It only sends taps while the explicitly
 * configured Chessly target package is foregrounded. It does not scrape
 * screen contents or infer a board position.
 */
class ChessAccessibilityService : AccessibilityService() {
    @Volatile private var foregroundPackage: String? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        foregroundPackage = event?.packageName?.toString()
    }

    override fun onInterrupt() = Unit

    fun isAuthorizedTargetForeground(): Boolean =
        foregroundPackage == getString(R.string.chessly_target_package)

    /** Send a validated UCI move as two taps on a previously calibrated board. */
    fun performMove(calibration: BoardCalibration, uci: String, onResult: (Boolean) -> Unit) {
        if (!isAuthorizedTargetForeground()) {
            onResult(false)
            return
        }
        val (from, to) = try {
            calibration.moveCenters(uci)
        } catch (_: IllegalArgumentException) {
            onResult(false)
            return
        }
        tap(from.x, from.y) { first ->
            if (!first || !isAuthorizedTargetForeground()) onResult(false)
            else tap(to.x, to.y, onResult)
        }
    }

    private fun tap(x: Float, y: Float, done: (Boolean) -> Unit) {
        val path = Path().apply { moveTo(x, y) }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 90))
            .build()
        val accepted = dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) = done(true)
            override fun onCancelled(gestureDescription: GestureDescription?) = done(false)
        }, null)
        if (!accepted) done(false)
    }

    companion object {
        @Volatile var instance: ChessAccessibilityService? = null
            private set
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }
}
