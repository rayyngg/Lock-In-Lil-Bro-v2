package com.example.lock_in_lil_bro

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "lock_in_lil_bro/focus_mode"
    private var lockTaskActive = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()

        if (lockTaskActive) {
            try {
                startLockTask()
            } catch (error: Exception) {
                // Ignore resume-time lock reapplication failures here.
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            val notificationManager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            when (call.method) {
                "hasDndPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(notificationManager.isNotificationPolicyAccessGranted)
                    } else {
                        result.success(false)
                    }
                }

                "openDndSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent =
                            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        startActivity(intent)
                    }

                    result.success(null)
                }

                "enableDnd" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        if (!notificationManager.isNotificationPolicyAccessGranted) {
                            result.error(
                                "NO_DND_PERMISSION",
                                "Do Not Disturb permission not granted.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val previousFilter =
                            notificationManager.currentInterruptionFilter

                        val priorityCategories =
                            NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS or
                                    NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
                                    NotificationManager.Policy.PRIORITY_CATEGORY_MESSAGES

                        val policy = NotificationManager.Policy(
                            priorityCategories,
                            NotificationManager.Policy.PRIORITY_SENDERS_STARRED,
                            NotificationManager.Policy.PRIORITY_SENDERS_STARRED
                        )

                        notificationManager.notificationPolicy = policy

                        notificationManager.setInterruptionFilter(
                            NotificationManager.INTERRUPTION_FILTER_PRIORITY
                        )

                        result.success(previousFilter)
                    } else {
                        result.success(null)
                    }
                }

                "disableDnd" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        if (!notificationManager.isNotificationPolicyAccessGranted) {
                            result.error(
                                "NO_DND_PERMISSION",
                                "Do Not Disturb permission not granted.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val previousFilter =
                            call.argument<Int>("previousFilter")
                                ?: NotificationManager.INTERRUPTION_FILTER_ALL

                        notificationManager.setInterruptionFilter(previousFilter)
                    }

                    result.success(null)
                }

                "startLockTask" -> {
                    try {
                        lockTaskActive = true
                        startLockTask()
                        result.success(null)
                    } catch (error: Exception) {
                        lockTaskActive = false
                        result.error(
                            "LOCK_TASK_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "stopLockTask" -> {
                    try {
                        lockTaskActive = false
                        stopLockTask()
                        result.success(null)
                    } catch (error: Exception) {
                        result.error(
                            "STOP_LOCK_TASK_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
