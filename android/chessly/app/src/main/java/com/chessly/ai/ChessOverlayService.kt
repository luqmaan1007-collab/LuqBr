package com.chessly.ai

import android.app.Service
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class ChessOverlayService : Service() {
    private var window: android.view.View? = null
    private var running = false
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return START_NOT_STICKY }
        if (window == null) {
            val panel = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(14, 12, 14, 12)
                setBackgroundColor(0xEE18221F.toInt())
            }
            val label = TextView(this).apply { text = "CHESSLY AI  ·  Companion"; setTextColor(-1); textSize = 14f }
            val status = TextView(this).apply { text = "External board: awaiting Chessly FEN"; setTextColor(-1) }
            val toggle = Button(this).apply {
                text = "START AUTOPLAY"
                setOnClickListener {
                    running = !running
                    text = if (running) "STOP AUTOPLAY" else "START AUTOPLAY"
                    status.text = if (running) "Autoplay armed · waiting for authorized board state" else "Autoplay stopped"
                }
            }
            val close = Button(this).apply { text = "Close overlay"; setOnClickListener { stopSelf() } }
            panel.addView(label); panel.addView(status); panel.addView(toggle); panel.addView(close)
            val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
            val params = WindowManager.LayoutParams(WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT, type,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT).apply { gravity = Gravity.TOP or Gravity.END; x = 16; y = 120 }
            window = panel
            (getSystemService(WINDOW_SERVICE) as WindowManager).addView(panel, params)
        }
        return START_STICKY
    }
    override fun onDestroy() {
        window?.let { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) }
        window = null
        super.onDestroy()
    }
}
