package com.saakhbahi.app

import android.content.Intent
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Uses FlutterFragmentActivity for local_auth 3.x BiometricPrompt.
 * Exposes platform channels for:
 * 1. FLAG_SECURE screenshot & screen-recording protection
 * 2. Battery Optimization settings intent (for reliable offline reminders)
 * 3. Lightweight native MediaRecorder for encrypted audio notes
 */
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "com.saakhbahi.app/security"
        private const val AUDIO_CHANNEL = "com.saakhbahi.app/audio"
    }

    private var recorder: MediaRecorder? = null
    private var currentAudioPath: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setScreenshotBlocked" -> {
                        val blocked = call.argument<Boolean>("blocked") ?: true
                        if (blocked) {
                            window.setFlags(
                                WindowManager.LayoutParams.FLAG_SECURE,
                                WindowManager.LayoutParams.FLAG_SECURE
                            )
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                    "openBatteryOptimizationSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(fallback)
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRecording" -> {
                        val outputPath = call.argument<String>("outputPath")
                        if (outputPath == null) {
                            result.error("INVALID_PATH", "Output path required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            stopRecorderInternal()
                            val r = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                MediaRecorder(this)
                            } else {
                                @Suppress("DEPRECATION")
                                MediaRecorder()
                            }
                            r.setAudioSource(MediaRecorder.AudioSource.MIC)
                            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                            r.setAudioEncodingBitRate(64000)
                            r.setAudioSamplingRate(22050)
                            r.setOutputFile(outputPath)
                            r.prepare()
                            r.start()
                            recorder = r
                            currentAudioPath = outputPath
                            result.success(true)
                        } catch (e: Exception) {
                            stopRecorderInternal()
                            result.error("RECORD_ERROR", e.message, null)
                        }
                    }
                    "stopRecording" -> {
                        val path = currentAudioPath
                        stopRecorderInternal()
                        result.success(path)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun stopRecorderInternal() {
        try {
            recorder?.stop()
        } catch (_: Exception) {
        }
        try {
            recorder?.release()
        } catch (_: Exception) {
        }
        recorder = null
        currentAudioPath = null
    }

    override fun onDestroy() {
        stopRecorderInternal()
        super.onDestroy()
    }
}
