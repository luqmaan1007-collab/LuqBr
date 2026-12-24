package com.chessly.ai

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import android.util.DisplayMetrics
import android.view.WindowManager
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class MainActivity : Activity() {
    private lateinit var overlayButton: Button
    private lateinit var captureButton: Button
    private lateinit var status: TextView
    private var launchOverlayAfterPermission = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val title = TextView(this).apply {
            text = "♟  CHESSLY AI  ·  STOCKFISH"
            textSize = 20f
            setPadding(20, 18, 20, 12)
        }
        status = TextView(this).apply {
            text = "Grant overlay access, then approve screen capture to scan a chessboard."
            setPadding(16, 8, 16, 8)
        }
        overlayButton = Button(this).apply {
            text = "Enable floating overlay"
            setOnClickListener { enableOverlay() }
        }
        captureButton = Button(this).apply {
            text = "Capture screen and detect board"
            setOnClickListener { requestScreenCapture() }
        }
        val accessibility = Button(this).apply {
            text = "Enable move-control accessibility"
            setOnClickListener { startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)) }
        }
        root.addView(title)
        root.addView(status)
        root.addView(overlayButton)
        root.addView(captureButton)
        root.addView(accessibility)
        val web = WebView(this).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            webChromeClient = WebChromeClient()
            webViewClient = WebViewClient()
            loadUrl("file:///android_asset/chessly.html")
        }
        root.addView(web, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
    }

    private fun enableOverlay() {
        if (Settings.canDrawOverlays(this)) {
            startOverlay()
        } else {
            launchOverlayAfterPermission = true
            startActivityForResult(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")),
                REQUEST_OVERLAY
            )
        }
    }

    private fun startOverlay() {
        startService(Intent(this, ChessOverlayService::class.java))
        status.text = "Floating overlay enabled."
    }

    private fun requestScreenCapture() {
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(manager.createScreenCaptureIntent(), REQUEST_CAPTURE)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQUEST_OVERLAY -> {
                if (Settings.canDrawOverlays(this) && launchOverlayAfterPermission) startOverlay()
                else status.text = "Overlay permission was not granted."
                launchOverlayAfterPermission = false
            }
            REQUEST_CAPTURE -> {
                if (resultCode == RESULT_OK && data != null) {
                    val metrics = DisplayMetrics()
                    @Suppress("DEPRECATION")
                    (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(metrics)
                    val service = Intent(this, ScreenCaptureService::class.java).apply {
                        putExtra(ScreenCaptureService.EXTRA_RESULT_CODE, resultCode)
                        putExtra(ScreenCaptureService.EXTRA_RESULT_DATA, data)
                        putExtra(ScreenCaptureService.EXTRA_WIDTH, metrics.widthPixels)
                        putExtra(ScreenCaptureService.EXTRA_HEIGHT, metrics.heightPixels)
                        putExtra(ScreenCaptureService.EXTRA_DENSITY, metrics.densityDpi)
                    }
                    if (android.os.Build.VERSION.SDK_INT >= 26) startForegroundService(service) else startService(service)
                    status.text = "Screen capture approved. Scanning for an 8×8 board…"
                } else {
                    status.text = "Screen capture permission was not granted."
                }
            }
        }
    }

    companion object {
        private const val REQUEST_OVERLAY = 4101
        private const val REQUEST_CAPTURE = 4102
    }
}
