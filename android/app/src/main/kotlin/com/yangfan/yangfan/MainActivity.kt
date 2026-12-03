package com.yangfan.yangfan

import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "yangfan/sound"
    private val ringtonePickerRequest = 4123
    private var ringtone: Ringtone? = null
    private var pendingPickResult: MethodChannel.Result? = null

    // Destination requested by a home-screen widget tap ("follow_up" | "reminder").
    private var launchTarget: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra("widget_target")?.let { launchTarget = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Capture a cold-start widget tap target.
        intent?.getStringExtra("widget_target")?.let { launchTarget = it }

        // Make the "提醒闹钟" channel available immediately so the user can
        // customise its sound before any alarm fires.
        AlarmScheduler.ensureChannel(applicationContext)

        // Home-screen widgets: receive data + report the launch target.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yangfan/widget").setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    try {
                        val days = call.argument<Number>("days")?.toInt()
                        val hospital = call.argument<String>("hospital") ?: ""
                        val date = call.argument<String>("date") ?: ""
                        WidgetData.saveAndUpdate(applicationContext, days, hospital, date)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("WIDGET_ERROR", e.message, null)
                    }
                }
                "consumeLaunchTarget" -> {
                    val t = launchTarget
                    launchTarget = null
                    result.success(t)
                }
                else -> result.notImplemented()
            }
        }

        // Real AlarmManager-backed alarms (like the phone alarm clock).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yangfan/alarm").setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarm" -> {
                    try {
                        val id = (call.argument<Number>("id"))!!.toInt()
                        val trigger = (call.argument<Number>("triggerAtMillis"))!!.toLong()
                        val text = call.argument<String>("text") ?: ""
                        val kind = call.argument<String>("kind") ?: "medication"
                        val repeatDaily = call.argument<Boolean>("repeatDaily") ?: false
                        val hospital = call.argument<String>("hospital") ?: ""
                        val deptDoctor = call.argument<String>("deptDoctor") ?: ""
                        val datetime = call.argument<String>("datetime") ?: ""
                        AlarmScheduler.schedule(applicationContext, id, trigger, text, kind, repeatDaily, hospital, deptDoctor, datetime)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ALARM_SCHEDULE_ERROR", e.message, null)
                    }
                }
                "cancelAlarm" -> {
                    AlarmScheduler.cancel(applicationContext, (call.argument<Number>("id"))!!.toInt())
                    result.success(true)
                }
                "cancelAllAlarms" -> {
                    AlarmScheduler.clearAll(applicationContext)
                    result.success(true)
                }
                "rescheduleAll" -> {
                    AlarmScheduler.rescheduleAll(applicationContext)
                    result.success(true)
                }
                "canScheduleExactAlarms" -> {
                    val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) am.canScheduleExactAlarms() else true
                    result.success(ok)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                // Opens the system ringtone picker (ACTION_RINGTONE_PICKER) filtered
                // to notification sounds. Returns {uri, title} for the picked sound,
                // or null if cancelled / "silent" chosen. This is the standard OS
                // picker and works reliably on all devices, incl. Xiaomi MIUI.
                "pickRingtone" -> {
                    if (pendingPickResult != null) {
                        result.error("ALREADY_PICKING", "A ringtone picker is already open", null)
                    } else {
                        pendingPickResult = result
                        try {
                            val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                                putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                                putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "选择通知铃声")
                                putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                                putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                                putExtra(
                                    RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI,
                                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                )
                                val current = call.argument<String>("current")
                                if (!current.isNullOrEmpty()) {
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(current))
                                }
                            }
                            startActivityForResult(intent, ringtonePickerRequest)
                        } catch (e: Exception) {
                            pendingPickResult = null
                            result.error("RINGTONE_PICKER_ERROR", e.message, null)
                        }
                    }
                }
                // Plays a specific ringtone URI (empty/null = system default) — used
                // for the 试听 preview, bypassing the notification channel.
                "playUri" -> {
                    try {
                        ringtone?.stop()
                        val uriStr = call.argument<String>("uri")
                        val uri = if (uriStr.isNullOrEmpty())
                            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        else Uri.parse(uriStr)
                        ringtone = RingtoneManager.getRingtone(applicationContext, uri)
                        ringtone?.play()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("RINGTONE_ERROR", e.message, null)
                    }
                }
                "playDefaultRingtone" -> {
                    try {
                        ringtone?.stop()
                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        ringtone = RingtoneManager.getRingtone(applicationContext, uri)
                        ringtone?.play()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("RINGTONE_ERROR", e.message, null)
                    }
                }
                "stopRingtone" -> {
                    try {
                        ringtone?.stop()
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                // 0 = silent, 1 = vibrate, 2 = normal, -1 = unknown.
                "getRingerMode" -> {
                    try {
                        val am = applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        result.success(am.ringerMode)
                    } catch (e: Exception) {
                        result.success(-1)
                    }
                }
                // Opens this app's system notification settings page directly,
                // falling back to the app details page if unavailable.
                "openNotificationSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            startActivity(intent)
                            result.success(true)
                        } catch (e2: Exception) {
                            result.success(false)
                        }
                    }
                }
                // True when Do-Not-Disturb is filtering notifications.
                "isDndActive" -> {
                    try {
                        val nm = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        val filter = nm.currentInterruptionFilter
                        val active = filter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                            filter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
                        result.success(active)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != ringtonePickerRequest) return
        val res = pendingPickResult ?: return
        pendingPickResult = null
        if (resultCode == Activity.RESULT_OK && data != null) {
            @Suppress("DEPRECATION")
            val uri: Uri? = data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            if (uri == null) {
                res.success(null) // "silent" / none
                return
            }
            val title = try {
                RingtoneManager.getRingtone(applicationContext, uri)?.getTitle(applicationContext) ?: "已选铃声"
            } catch (e: Exception) {
                "已选铃声"
            }
            res.success(mapOf("uri" to uri.toString(), "title" to title))
        } else {
            res.success(null) // cancelled
        }
    }

    override fun onDestroy() {
        ringtone?.stop()
        super.onDestroy()
    }
}
