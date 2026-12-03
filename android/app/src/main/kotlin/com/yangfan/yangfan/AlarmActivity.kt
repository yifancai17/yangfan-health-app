package com.yangfan.yangfan

import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray

/**
 * Full-screen alarm screen (like the phone alarm clock). Shows over the lock
 * screen, turns the screen on, plays the alarm ringtone (STREAM_ALARM at max
 * volume, looping, ignoring silent mode) and vibrates until dismissed.
 */
class AlarmActivity : Activity() {
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var alarmBucket = 0
    private var alarmTitle = AlarmScheduler.TITLE
    private var alarmBody = ""
    private var segmentsJsonStr = "[]"
    private var segments = JSONArray()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        alarmBucket = intent.getIntExtra(AlarmScheduler.EXTRA_BUCKET, 0)
        alarmTitle = intent.getStringExtra(AlarmScheduler.EXTRA_TITLE) ?: AlarmScheduler.TITLE
        alarmBody = intent.getStringExtra(AlarmScheduler.EXTRA_BODY) ?: ""
        segmentsJsonStr = intent.getStringExtra(AlarmScheduler.EXTRA_SEGMENTS) ?: "[]"
        segments = try {
            JSONArray(segmentsJsonStr)
        } catch (e: Exception) {
            JSONArray()
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            (getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager)?.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        setContentView(buildUi())

        // Remove the full-screen-intent notification that launched us.
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(alarmBucket)

        startAlarm()
    }

    private fun buildUi(): View {
        val teal = Color.parseColor("#2D7D7D")
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#4A9E9E"), Color.parseColor("#2D7D7D")),
            )
            setPadding(dp(28), dp(48), dp(28), dp(28))
        }
        // Keep content clear of the status bar and the buttons clear of the
        // system navigation bar (SafeArea-equivalent for a plain Activity).
        root.setOnApplyWindowInsetsListener { v, insets ->
            val top: Int
            val bottom: Int
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val b = insets.getInsets(WindowInsets.Type.systemBars())
                top = b.top
                bottom = b.bottom
            } else {
                @Suppress("DEPRECATION") top = insets.systemWindowInsetTop
                @Suppress("DEPRECATION") bottom = insets.systemWindowInsetBottom
            }
            v.setPadding(dp(28), dp(48) + top, dp(28), dp(28) + bottom)
            insets
        }

        // Content centered in the upper area (everything above the buttons).
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        content.addView(textLine("扬帆提醒", 28f, Color.WHITE, bold = true))
        content.addView(spacer(dp(28)))
        renderSegments(content)
        root.addView(content)

        // Divider.
        root.addView(View(this).apply {
            setBackgroundColor(Color.parseColor("#33FFFFFF"))
            layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(1)).apply {
                setMargins(dp(4), 0, dp(4), dp(18))
            }
        })

        // Buttons: left 知道了 (solid white / teal text), right 5分钟后提醒 (outline).
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        row.addView(pillButton("知道了", Color.WHITE, teal) { dismiss() }, buttonParams())
        row.addView(pillButton("5分钟后提醒", null, Color.WHITE) { snooze() }, buttonParams())
        root.addView(row)
        return root
    }

    /** Renders the structured reminder content (medications then appointments). */
    private fun renderSegments(content: LinearLayout) {
        val meds = mutableListOf<String>()
        val appts = mutableListOf<org.json.JSONObject>()
        val others = mutableListOf<String>()
        for (i in 0 until segments.length()) {
            val seg = segments.optJSONObject(i) ?: continue
            val text = seg.optString("text", "")
            when (seg.optString("kind", "medication")) {
                "medication" -> if (text.isNotEmpty()) meds.add(text)
                "appointment" -> appts.add(seg)
                else -> if (text.isNotEmpty()) others.add(text)
            }
        }

        // Nothing structured (e.g. an old raw body) → show the plain body, one
        // TextView per line so \n line breaks render correctly.
        if (meds.isEmpty() && appts.isEmpty() && others.isEmpty()) {
            for (line in alarmBody.split("\n")) {
                if (line.isNotEmpty()) content.addView(textLine(line, 18f, Color.parseColor("#F2FFFFFF")))
            }
            return
        }

        var first = true
        if (meds.isNotEmpty()) {
            content.addView(textLine("用药提醒", 16f, Color.parseColor("#CCFFFFFF")))
            content.addView(spacer(dp(10)))
            for (m in meds) content.addView(textLine(m, 22f, Color.WHITE, bold = true))
            first = false
        }
        for (a in appts) {
            if (!first) content.addView(spacer(dp(22)))
            first = false
            content.addView(textLine("复诊提醒", 16f, Color.parseColor("#CCFFFFFF")))
            content.addView(spacer(dp(6)))
            val hospital = a.optString("hospital", "")
            if (hospital.isNotEmpty()) content.addView(textLine(hospital, 24f, Color.WHITE, bold = true))
            val deptDoctor = a.optString("deptDoctor", "")
            if (deptDoctor.isNotEmpty()) {
                content.addView(spacer(dp(6)))
                content.addView(textLine(deptDoctor, 16f, Color.parseColor("#B3FFFFFF")))
            }
            val datetime = a.optString("datetime", "")
            if (datetime.isNotEmpty()) {
                content.addView(spacer(dp(6)))
                content.addView(textLine(datetime, 16f, Color.WHITE))
            }
        }
        for (o in others) {
            if (!first) content.addView(spacer(dp(16)))
            first = false
            // Split on \n so each line is its own TextView.
            for (line in o.split("\n")) {
                if (line.isNotEmpty()) content.addView(textLine(line, 18f, Color.parseColor("#F2FFFFFF")))
            }
        }
    }

    private fun textLine(text: String, size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        this.text = text
        setTextColor(color)
        textSize = size
        gravity = Gravity.CENTER
        setLineSpacing(dp(4).toFloat(), 1f)
        if (bold) typeface = Typeface.create(typeface, Typeface.BOLD)
    }

    private fun spacer(h: Int) = View(this).apply {
        layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, h)
    }

    private fun buttonParams() = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
        setMargins(dp(8), 0, dp(8), 0)
    }

    /** [fillColor] = null renders an outline (transparent fill + white border). */
    private fun pillButton(label: String, fillColor: Int?, textColor: Int, onClick: () -> Unit): Button {
        return Button(this).apply {
            text = label
            setTextColor(textColor)
            isAllCaps = false
            textSize = 16f
            stateListAnimator = null
            background = GradientDrawable().apply {
                cornerRadius = dp(28).toFloat()
                if (fillColor != null) {
                    setColor(fillColor)
                } else {
                    setColor(Color.TRANSPARENT)
                    setStroke(dp(2), Color.parseColor("#AAFFFFFF"))
                }
            }
            setPadding(dp(8), dp(15), dp(8), dp(15))
            setOnClickListener { onClick() }
        }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun startAlarm() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.setStreamVolume(AudioManager.STREAM_ALARM, am.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
            // Use the sound the user set on the single "提醒闹钟" channel, so all
            // reminders share one ringtone; fall back to the system alarm tone.
            var uri: Uri? = null
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                uri = (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .getNotificationChannel(AlarmScheduler.CHANNEL_ID)?.sound
            }
            if (uri == null) {
                uri = RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            }
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                setDataSource(this@AlarmActivity, uri)
                isLooping = true
                prepare()
                start()
            }
        } catch (e: Exception) {
            // ignore — at worst the alarm is silent
        }
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            val pattern = longArrayOf(0, 500, 200, 500, 200, 500)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (e: Exception) {
            // ignore
        }
    }

    private fun stopAlarm() {
        try {
            player?.stop()
            player?.release()
        } catch (e: Exception) {
        }
        player = null
        try {
            vibrator?.cancel()
        } catch (e: Exception) {
        }
        vibrator = null
    }

    private fun dismiss() {
        stopAlarm()
        finish()
    }

    private fun snooze() {
        stopAlarm()
        // Re-show 5 minutes later by passing the EXACT same title/body/segments
        // extras through the same receiver/activity code path — 100% identical.
        val snoozeId = 900_000_000 + ((System.currentTimeMillis() / 1000L) % 90_000_000L).toInt()
        val triggerAt = System.currentTimeMillis() + 5 * 60 * 1000L
        AlarmScheduler.scheduleVerbatim(applicationContext, snoozeId, triggerAt, alarmTitle, alarmBody, segmentsJsonStr)
        finish()
    }

    override fun onDestroy() {
        stopAlarm()
        super.onDestroy()
    }
}
