package com.chessly.ai

import android.graphics.Bitmap
import kotlin.math.sqrt

/**
 * Lightweight, on-device, example-trained chess piece recognizer and FEN encoder.
 *
 * It does not ship with a pretrained model. The user/integration labels one
 * example for each piece code on the current board (P N B R Q K p n b r q k).
 * The recognizer then compares normalized square crops against those examples.
 * This is useful for a fixed app/theme; it is not guaranteed across unrelated
 * piece artwork, zoom levels, animations, or board themes.
 */
class ChessFenRecognizer {
    data class Prediction(
        val pieces: Map<String, Char>,
        val unknownSquares: Set<String>,
        val confidence: Map<String, Float>
    )

    private data class Template(val code: Char, val features: FloatArray)
    private val templates = mutableListOf<Template>()

    val trainedPieceCodes: Set<Char>
        get() = templates.map { it.code }.toSet()

    /** Add/update a labeled sample. code is one of PNBRQKpnbrqk. */
    fun train(bitmap: Bitmap, board: BoardCalibration, square: String, code: Char) {
        require(code in "PNBRQKpnbrqk") { "Piece code must be one of PNBRQKpnbrqk." }
        require(square.matches(Regex("^[a-h][1-8]$"))) { "Invalid square: $square" }
        val feature = describe(bitmap, board, square)
        templates.removeAll { it.code == code }
        templates.add(Template(code, feature))
    }

    fun clearTraining() = templates.clear()

    /**
     * Classifies each square against labeled templates. Empty squares are
     * rejected by a background-contrast check. Unknowns stay unknown rather
     * than being silently guessed.
     */
    fun recognize(bitmap: Bitmap, board: BoardCalibration, threshold: Float = 0.22f): Prediction {
        require(templates.isNotEmpty()) { "Train at least one piece template first." }
        require(threshold in 0f..2f)
        val pieces = linkedMapOf<String, Char>()
        val unknown = linkedSetOf<String>()
        val confidence = linkedMapOf<String, Float>()
        for (rank in 1..8) for (file in 'a'..'h') {
            val square = "$file$rank"
            if (!looksOccupied(bitmap, board, square)) continue
            val feature = describe(bitmap, board, square)
            val best = templates.minByOrNull { distance(feature, it.features) } ?: continue
            val distance = distance(feature, best.features)
            val score = (1f - distance / 1.5f).coerceIn(0f, 1f)
            if (distance <= threshold) {
                pieces[square] = best.code
                confidence[square] = score
            } else {
                unknown.add(square)
                confidence[square] = score
            }
        }
        return Prediction(pieces, unknown, confidence)
    }

    /** Encode a square->piece map into standard six-field FEN. */
    fun toFen(
        pieces: Map<String, Char>,
        sideToMove: Char,
        castling: String = "-",
        enPassant: String = "-",
        halfmoveClock: Int = 0,
        fullmoveNumber: Int = 1
    ): String {
        require(sideToMove == 'w' || sideToMove == 'b')
        require(castling == "-" || (castling.all { it in "KQkq" } && castling.toSet().size == castling.length))
        require(enPassant == "-" || enPassant.matches(Regex("^[a-h][36]$")))
        require(halfmoveClock >= 0 && fullmoveNumber >= 1)
        require(pieces.keys.all { it.matches(Regex("^[a-h][1-8]$")) })
        require(pieces.values.all { it in "PNBRQKpnbrqk" })
        require(pieces.values.count { it == 'K' } == 1) { "Position must contain exactly one white king." }
        require(pieces.values.count { it == 'k' } == 1) { "Position must contain exactly one black king." }

        val rows = (8 downTo 1).map { rank ->
            val row = StringBuilder()
            var empty = 0
            for (file in 'a'..'h') {
                val piece = pieces["$file$rank"]
                if (piece == null) empty++ else {
                    if (empty > 0) { row.append(empty); empty = 0 }
                    row.append(piece)
                }
            }
            if (empty > 0) row.append(empty)
            row.toString()
        }
        return rows.joinToString("/") + " $sideToMove $castling $enPassant $halfmoveClock $fullmoveNumber"
    }

    private fun describe(bitmap: Bitmap, board: BoardCalibration, square: String): FloatArray {
        val center = board.centerOf(square)
        val cell = board.bounds.width() / 8f
        val left = (center.x - cell * .38f).toInt().coerceAtLeast(0)
        val top = (center.y - cell * .38f).toInt().coerceAtLeast(0)
        val right = (center.x + cell * .38f).toInt().coerceAtMost(bitmap.width)
        val bottom = (center.y + cell * .38f).toInt().coerceAtMost(bitmap.height)
        require(right > left && bottom > top)
        val result = FloatArray(16 * 16 * 3)
        var index = 0
        for (y in 0 until 16) for (x in 0 until 16) {
            val px = (left + (x + .5f) * (right - left) / 16f).toInt().coerceIn(left, right - 1)
            val py = (top + (y + .5f) * (bottom - top) / 16f).toInt().coerceIn(top, bottom - 1)
            val c = bitmap.getPixel(px, py)
            result[index++] = android.graphics.Color.red(c) / 255f
            result[index++] = android.graphics.Color.green(c) / 255f
            result[index++] = android.graphics.Color.blue(c) / 255f
        }
        // Normalize brightness and contrast so the descriptor is less tied to
        // screen brightness while retaining piece silhouette/color information.
        val mean = result.average().toFloat()
        val variance = result.map { (it - mean) * (it - mean) }.average().toFloat()
        val scale = sqrt(variance).coerceAtLeast(.06f)
        return FloatArray(result.size) { ((result[it] - mean) / scale).coerceIn(-3f, 3f) }
    }

    private fun looksOccupied(bitmap: Bitmap, board: BoardCalibration, square: String): Boolean {
        val center = board.centerOf(square)
        val cell = board.bounds.width() / 8f
        val cx = center.x.toInt().coerceIn(0, bitmap.width - 1)
        val cy = center.y.toInt().coerceIn(0, bitmap.height - 1)
        val centerColor = bitmap.getPixel(cx, cy)
        val background = listOf(
            bitmap.getPixel((center.x - cell * .34f).toInt().coerceIn(0, bitmap.width - 1), (center.y - cell * .34f).toInt().coerceIn(0, bitmap.height - 1)),
            bitmap.getPixel((center.x + cell * .34f).toInt().coerceIn(0, bitmap.width - 1), (center.y - cell * .34f).toInt().coerceIn(0, bitmap.height - 1)),
            bitmap.getPixel((center.x - cell * .34f).toInt().coerceIn(0, bitmap.width - 1), (center.y + cell * .34f).toInt().coerceIn(0, bitmap.height - 1)),
            bitmap.getPixel((center.x + cell * .34f).toInt().coerceIn(0, bitmap.width - 1), (center.y + cell * .34f).toInt().coerceIn(0, bitmap.height - 1))
        )
        val lum = luminance(centerColor)
        val bg = background.map(::luminance).average().toFloat()
        return kotlin.math.abs(lum - bg) > 16f
    }

    private fun luminance(c: Int) =
        .2126f * android.graphics.Color.red(c) +
        .7152f * android.graphics.Color.green(c) +
        .0722f * android.graphics.Color.blue(c)

    private fun distance(a: FloatArray, b: FloatArray): Float {
        var sum = 0f
        for (i in a.indices) {
            val d = a[i] - b[i]
            sum += d * d
        }
        return sqrt(sum / a.size)
    }
}
