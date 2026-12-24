package com.chessly.ai

import android.graphics.Rect
import android.graphics.PointF

/**
 * Maps any calibrated, axis-aligned 8x8 chessboard to screen coordinates.
 * The board may use any colors, textures, or piece artwork: geometry is based
 * only on the four outer edges supplied by the user/integration.
 */
data class BoardCalibration(
    val bounds: Rect,
    val whiteAtBottom: Boolean = true
) {
    init {
        require(bounds.width() > 0 && bounds.height() > 0) { "Board bounds must be non-empty." }
        require(kotlin.math.abs(bounds.width() - bounds.height()) <=
            (maxOf(bounds.width(), bounds.height()) * 0.12f)) {
            "Calibrate a square board area."
        }
    }

    /** Algebraic square such as e4 -> center point in screen pixels. */
    fun centerOf(square: String): PointF {
        require(square.matches(Regex("^[a-h][1-8]$"))) { "Invalid chess square: $square" }
        val file = square[0] - 'a'
        val rank = square[1] - '1'
        val column = if (whiteAtBottom) file else 7 - file
        val row = if (whiteAtBottom) 7 - rank else rank
        val cellW = bounds.width() / 8f
        val cellH = bounds.height() / 8f
        return PointF(
            bounds.left + (column + 0.5f) * cellW,
            bounds.top + (row + 0.5f) * cellH
        )
    }

    /** Returns the two screen-space square centers for a UCI move (e2e4, a7a8q). */
    fun moveCenters(uci: String): Pair<PointF, PointF> {
        require(uci.matches(Regex("^[a-h][1-8][a-h][1-8][qrbnQRBN]?$"))) {
            "Invalid UCI move: $uci"
        }
        return centerOf(uci.substring(0, 2)) to centerOf(uci.substring(2, 4))
    }
}
