package com.yangfan.yangfan

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat

/**
 * Fired by [AlarmManager] for a time bucket. Re-arms the next daily occurrence
 * (or drops a one-time bucket), then launches the full-screen [AlarmActivity] —
 * directly and via a full-screen-intent notification (the reliable lock-screen
 * path on Android 10+).
 */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val bucket = intent.getIntExtra(AlarmScheduler.EXTRA_BUCKET, 0)
        val title = intent.getStringExtra(AlarmScheduler.EXTRA_TITLE) ?: AlarmScheduler.TITLE
        val body = intent.getStringExtra(AlarmScheduler.EXTRA_BODY) ?: ""
        val segments = intent.getStringExtra(AlarmScheduler.EXTRA_SEGMENTS) ?: "[]"
        val repeatDaily = intent.getBooleanExtra(AlarmScheduler.EXTRA_REPEAT_DAILY, false)

        if (repeatDaily) {
            AlarmScheduler.advanceDaily(context, bucket)
        } else {
            AlarmScheduler.removeBucket(context, bucket)
        }

        val activityIntent = Intent(context, AlarmActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(AlarmScheduler.EXTRA_BUCKET, bucket)
            putExtra(AlarmScheduler.EXTRA_TITLE, title)
            putExtra(AlarmScheduler.EXTRA_BODY, body)
            putExtra(AlarmScheduler.EXTRA_SEGMENTS, segments)
        }

        showFullScreenNotification(context, bucket, title, body, activityIntent)
        try {
            context.startActivity(activityIntent)
        } catch (e: Exception) {
            // Background activity start may be blocked; the full-screen intent covers it.
        }
    }

    private fun showFullScreenNotification(context: Context, bucket: Int, title: String, body: String, activityIntent: Intent) {
        AlarmScheduler.ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val fsPi = PendingIntent.getActivity(
            context, bucket, activityIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = NotificationCompat.Builder(context, AlarmScheduler.CHANNEL_ID)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body.replace("\n", " "))
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setOngoing(true)
            .setFullScreenIntent(fsPi, true)
            .setContentIntent(fsPi)
        try {
            nm.notify(bucket, builder.build())
        } catch (e: Exception) {
            // POST_NOTIFICATIONS may be denied.
        }
    }
}
