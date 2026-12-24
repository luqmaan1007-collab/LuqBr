package com.chessly.ai

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent

/**
 * Deliberately passive. It observes foreground package transitions only.
 * No screen scraping, gesture injection, or interaction with unrelated apps.
 * Chessly can add an authenticated, explicit integration for its own package.
 */
class ChessAccessibilityService : AccessibilityService() {
    override fun onAccessibilityEvent(event: AccessibilityEvent?) { /* opt-in foreground awareness only */ }
    override fun onInterrupt() = Unit
}
