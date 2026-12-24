package com.chessly.ai

import android.graphics.Bitmap
import android.graphics.Rect
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * Screenshot-based board locator for ordinary, axis-aligned 8x8 boards.
 *
 * It searches for a square region whose 64 cells have a repeating
 * light/dark checker pattern. This is a geometry detector, not a trained
 * chess-piece classifier: occupiedSquares is a visual-change heuristic and
 * must not be treated as a legal position or converted into piece identities.
 */
object BoardVision {
    data class Detection(
        val calibration: BoardCalibration,
        val score: Float,
        val occupiedSquares: Set<String>
    )

    private data class Candidate(
        val left: Int,
        val top: Int,
        val size: Int,
        val score: Float
    )

    /**
     * Finds the strongest checkerboard candidate in a screenshot.
     * Returns null when no sufficiently clear 8x8 pattern is found.
     *
     * The caller must pass a screenshot bitmap in the same coordinate space
     * used by AccessibilityService.dispatchGesture (normally screen pixels).
     */
    fun detect(bitmap: Bitmap, whiteAtBottom: Boolean = true): Detection? {
        if (bitmap.width < 240 || bitmap.height < 240) return null
        val minCell = max(12, min(bitmap.width, bitmap.height) / 70)
        val maxCell = min(bitmap.width, bitmap.height) / 8
        var best: Candidate? = null

        // Coarse scan keeps the search inexpensive on phone screenshots.
        val cellSteps = listOf(2, 3, 4, 6, 8, 10, 12).filter { it <= maxCell - minCell }
        for (cell in minCell..maxCell) {
            if (cellSteps.none { cell % it == 0 }) continue
            val board = cell * 8
            if (board > bitmap.width || board > bitmap.height) continue
            val stride = max(3, cell / 3)
            var y = 0
            while (y + board <= bitmap.height) {
                var x = 0
                while (x + board <= bitmap.width) {
                    val score = checkerScore(bitmap, x, y, cell)
                    if (score > (best?.score ?: 0f)) best = Candidate(x, y, board, score)
                    x += stride
                }
                y += stride
            }
        }

        val found = best ?: return null
        if (found.score < 0.10f) return null
        val rect = Rect(found.left, found.top, found.left + found.size, found.top + found.size)
        val calibration = runCatching { BoardCalibration(rect, whiteAtBottom) }.getOrNull() ?: return null
        return Detection(calibration, found.score, estimateOccupied(bitmap, calibration, whiteAtBottom))
    }

    /**
     * Contrast between the two checkerboard color groups, normalized against
     * within-group variation. Samples four inset points per square to reduce
     * interference from pieces near square centers.
     */
    private fun checkerScore(bitmap: Bitmap, left: Int, top: Int, cell: Int): Float {
        val groups = Array(2) { mutableListOf<FloatArray>() }
        val inset = max(2, cell / 6)
        for (row in 0 until 8) for (col in 0 until 8) {
            val points = arrayOf(
                inset to inset, cell - inset - 1 to inset,
                inset to cell - inset - 1, cell - inset - 1 to cell - inset - 1
            )
            var r = 0f; var g = 0f; var b = 0f
            for ((dx, dy) in points) {
                val color = bitmap.getPixel(left + col * cell + dx, top + row * cell + dy)
                r += android.graphics.Color.red(color) / 4f
                g += android.graphics.Color.green(color) / 4f
                b += android.graphics.Color.blue(color) / 4f
            }
            groups[(row + col) and 1].add(floatArrayOf(r, g, b))
        }
        fun mean(group: List<FloatArray>, channel: Int) = group.map { it[channel] }.average().toFloat()
        var separation = 0f
        var noise = 0f
        for (c in 0..2) {
            val m0 = mean(groups[0], c); val m1 = mean(groups[1], c)
            separation += abs(m0 - m1)
            noise += groups.sumOf { group -> group.sumOf { abs(it[c] - if (group === groups[0]) m0 else m1).toDouble() } }.toFloat() / 128f
        }
        return (separation / (3f * 255f)) / (0.08f + noise / (3f * 255f))
    }

    /**
     * Flags cells whose center differs from their corner/background samples.
     * This intentionally returns occupancy hints only; it cannot tell a
     * bishop from a queen, distinguish all piece sets, or validate check state.
     */
    private fun estimateOccupied(bitmap: Bitmap, board: BoardCalibration, whiteAtBottom: Boolean): Set<String> {
        val result = linkedSetOf<String>()
        val w = board.bounds.width() / 8f
        val h = board.bounds.height() / 8f
        for (row in 0 until 8) for (col in 0 until 8) {
            val x0 = board.bounds.left + col * w
            val y0 = board.bounds.top + row * h
            val center = bitmap.getPixel((x0 + w / 2).toInt(), (y0 + h / 2).toInt())
            val corners = listOf(
                bitmap.getPixel((x0 + w * .18f).toInt(), (y0 + h * .18f).toInt()),
                bitmap.getPixel((x0 + w * .82f).toInt(), (y0 + h * .18f).toInt()),
                bitmap.getPixel((x0 + w * .18f).toInt(), (y0 + h * .82f).toInt()),
                bitmap.getPixel((x0 + w * .82f).toInt(), (y0 + h * .82f).toInt())
            )
            val centerLum = luminance(center)
            val backgroundLum = corners.map(::luminance).average().toFloat()
            val spread = corners.map { abs(luminance(it) - backgroundLum) }.average().toFloat()
            if (abs(centerLum - backgroundLum) > max(18f, spread * 2.2f)) {
                val file = if (whiteAtBottom) col else 7 - col
                val rank = if (whiteAtBottom) 8 - row else row + 1
                result.add("${'a' + file}$rank")
            }
        }
        return result
    }

    private fun luminance(color: Int): Float =
        .2126f * android.graphics.Color.red(color) +
        .7152f * android.graphics.Color.green(color) +
        .0722f * android.graphics.Color.blue(color)
}
