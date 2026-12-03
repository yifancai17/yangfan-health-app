package com.yangfan.yangfan

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Schedules real alarms via [AlarmManager], grouping everything that fires in the
 * same minute into ONE alarm ("bucket"). Each contributing item is kept as a
 * segment keyed by its original id, so a single medication/appointment can still
 * be added or cancelled independently while the on-screen alarm shows the merged
 * content (e.g. "该吃早药了：A · B" + "复诊提醒：医院").
 *
 * All alarms share the single "提醒闹钟" channel / TYPE_ALARM sound.
 */
object AlarmScheduler {
    const val EXTRA_BUCKET = "bucket_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"
    const val EXTRA_SEGMENTS = "segments_json"
    const val EXTRA_REPEAT_DAILY = "repeat_daily"
    const val EXTRA_TRIGGER_AT = "trigger_at"

    const val CHANNEL_ID = "yangfan_alarm_fs"
    const val CHANNEL_NAME = "提醒闹钟"
    const val TITLE = "扬帆提醒"

    private const val PREFS = "yangfan_alarms"
    private const val KEY = "data"
    private const val DAY_MS = 24L * 60 * 60 * 1000

    // ── Channel ────────────────────────────────────────────────────────────────
    /** Creates the single alarm channel up-front so the user can customise its
     *  sound (设置 → 通知类别 → 提醒闹钟 → 声音). Default sound = system alarm tone. */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(CHANNEL_ID, CHANNEL_NAME, NotificationManager.IMPORTANCE_HIGH).apply {
            description = "用药与复诊提醒（闹钟）"
            enableVibration(true)
            val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            if (alarmUri != null) {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                setSound(alarmUri, attrs)
            }
        }
        nm.createNotificationChannel(channel)
    }

    // ── Scheduling ───────────────────────────────────────────────────────────
    fun schedule(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        text: String,
        kind: String,
        repeatDaily: Boolean,
        hospital: String = "",
        deptDoctor: String = "",
        datetime: String = "",
    ) {
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: JSONObject()
        val idIndex = data.optJSONObject("idIndex") ?: JSONObject()
        val newBucket = bucketOf(triggerAtMillis)

        // Move the id out of any previous (different) bucket first.
        if (idIndex.has(id.toString())) {
            val prev = idIndex.getInt(id.toString())
            if (prev != newBucket) detach(context, buckets, idIndex, id, prev)
        }

        val bucketObj = buckets.optJSONObject(newBucket.toString()) ?: JSONObject().apply {
            put("trigger", triggerAtMillis)
            put("repeatDaily", repeatDaily)
            put("segments", JSONObject())
        }
        bucketObj.put("trigger", triggerAtMillis)
        if (repeatDaily) bucketObj.put("repeatDaily", true)
        val segments = bucketObj.optJSONObject("segments") ?: JSONObject()
        segments.put(id.toString(), JSONObject().apply {
            put("text", text)
            put("kind", kind)
            if (hospital.isNotEmpty()) put("hospital", hospital)
            if (deptDoctor.isNotEmpty()) put("deptDoctor", deptDoctor)
            if (datetime.isNotEmpty()) put("datetime", datetime)
        })
        bucketObj.put("segments", segments)
        buckets.put(newBucket.toString(), bucketObj)
        idIndex.put(id.toString(), newBucket)

        data.put("buckets", buckets)
        data.put("idIndex", idIndex)
        save(context, data)
        armBucket(context, newBucket, bucketObj)
    }

    /**
     * Schedules a one-off alarm that re-emits the EXACT title / body / segments it
     * was given — used by "5分钟后提醒" so the repeat alarm passes the same Intent
     * extras through the same receiver/activity code path as the first alarm.
     */
    fun scheduleVerbatim(context: Context, id: Int, triggerAtMillis: Long, title: String, body: String, segmentsJson: String) {
        val bucket = bucketOf(triggerAtMillis)
        val bucketObj = JSONObject().apply {
            put("trigger", triggerAtMillis)
            put("repeatDaily", false)
            put("title", title)
            put("body", body)
            put("segmentsRaw", segmentsJson)
            put("segments", JSONObject()) // unused for verbatim alarms
        }
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: JSONObject()
        buckets.put(bucket.toString(), bucketObj)
        val idIndex = data.optJSONObject("idIndex") ?: JSONObject()
        idIndex.put(id.toString(), bucket)
        data.put("buckets", buckets)
        data.put("idIndex", idIndex)
        save(context, data)
        armBucket(context, bucket, bucketObj)
    }

    fun cancel(context: Context, id: Int) {
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: return
        val idIndex = data.optJSONObject("idIndex") ?: return
        if (!idIndex.has(id.toString())) return
        detach(context, buckets, idIndex, id, idIndex.getInt(id.toString()))
        data.put("buckets", buckets)
        data.put("idIndex", idIndex)
        save(context, data)
    }

    fun clearAll(context: Context) {
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: JSONObject()
        for (b in keysOf(buckets)) b.toIntOrNull()?.let { cancelAlarm(context, it) }
        save(context, JSONObject())
    }

    /** Re-arms every persisted alarm (boot / app start). */
    fun rescheduleAll(context: Context) {
        ensureChannel(context)
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: return
        val now = System.currentTimeMillis()
        var changed = false
        for (key in keysOf(buckets)) {
            val bucketObj = buckets.optJSONObject(key) ?: continue
            var trigger = bucketObj.optLong("trigger", 0)
            val repeatDaily = bucketObj.optBoolean("repeatDaily", false)
            if (trigger <= now) {
                if (!repeatDaily) continue
                while (trigger <= now) trigger += DAY_MS
                bucketObj.put("trigger", trigger)
                changed = true
            }
            key.toIntOrNull()?.let { armBucket(context, it, bucketObj) }
        }
        if (changed) save(context, data)
    }

    /** Re-arms a daily bucket 24h later (called by the receiver on fire). */
    fun advanceDaily(context: Context, oldBucket: Int) {
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: return
        val bucketObj = buckets.optJSONObject(oldBucket.toString()) ?: return
        val idIndex = data.optJSONObject("idIndex") ?: JSONObject()
        val trigger = bucketObj.optLong("trigger", System.currentTimeMillis()) + DAY_MS
        val newBucket = bucketOf(trigger)
        bucketObj.put("trigger", trigger)
        buckets.remove(oldBucket.toString())
        buckets.put(newBucket.toString(), bucketObj)
        for (sid in keysOf(bucketObj.optJSONObject("segments") ?: JSONObject())) idIndex.put(sid, newBucket)
        data.put("buckets", buckets)
        data.put("idIndex", idIndex)
        save(context, data)
        armBucket(context, newBucket, bucketObj)
    }

    /** Drops a fired one-time bucket from the store. */
    fun removeBucket(context: Context, bucket: Int) {
        val data = data(context)
        val buckets = data.optJSONObject("buckets") ?: return
        val bucketObj = buckets.optJSONObject(bucket.toString())
        if (bucketObj != null) {
            val idIndex = data.optJSONObject("idIndex") ?: JSONObject()
            for (sid in keysOf(bucketObj.optJSONObject("segments") ?: JSONObject())) idIndex.remove(sid)
            buckets.remove(bucket.toString())
            data.put("buckets", buckets)
            data.put("idIndex", idIndex)
            save(context, data)
        }
        cancelAlarm(context, bucket)
    }

    /** Builds the merged on-screen text from a bucket's segments. */
    fun composeBody(bucketObj: JSONObject): String {
        val segments = bucketObj.optJSONObject("segments") ?: return ""
        val meds = mutableListOf<String>()
        val appts = mutableListOf<String>()
        val others = mutableListOf<String>()
        for (sid in keysOf(segments)) {
            val seg = segments.optJSONObject(sid) ?: continue
            val text = seg.optString("text", "")
            if (text.isEmpty()) continue
            when (seg.optString("kind", "medication")) {
                "medication" -> meds.add(text)
                "appointment" -> appts.add(text)
                else -> others.add(text)
            }
        }
        val lines = mutableListOf<String>()
        // No "该吃药了" prefix; each medication on its own line (matches the
        // full-screen layout). Used only for the fallback full-screen notification.
        if (meds.isNotEmpty()) lines.add("用药提醒\n" + meds.joinToString("\n"))
        if (appts.isNotEmpty()) lines.add("复诊提醒：" + appts.joinToString(" · "))
        if (others.isNotEmpty()) lines.add(others.joinToString("\n"))
        return lines.joinToString("\n")
    }

    /** Segments serialized for the full-screen activity to render structurally. */
    fun segmentsJson(bucketObj: JSONObject): String {
        val segments = bucketObj.optJSONObject("segments") ?: return "[]"
        val arr = JSONArray()
        for (sid in keysOf(segments)) {
            val seg = segments.optJSONObject(sid) ?: continue
            arr.put(JSONObject().apply {
                put("kind", seg.optString("kind", "medication"))
                put("text", seg.optString("text", ""))
                put("hospital", seg.optString("hospital", ""))
                put("deptDoctor", seg.optString("deptDoctor", ""))
                put("datetime", seg.optString("datetime", ""))
            })
        }
        return arr.toString()
    }

    // ── internals ──────────────────────────────────────────────────────────────
    private fun bucketOf(triggerAtMillis: Long): Int = (triggerAtMillis / 60000L).toInt()

    private fun detach(context: Context, buckets: JSONObject, idIndex: JSONObject, id: Int, bucket: Int) {
        idIndex.remove(id.toString())
        val bucketObj = buckets.optJSONObject(bucket.toString()) ?: return
        val segments = bucketObj.optJSONObject("segments") ?: JSONObject()
        segments.remove(id.toString())
        if (segments.length() == 0) {
            cancelAlarm(context, bucket)
            buckets.remove(bucket.toString())
        } else {
            bucketObj.put("segments", segments)
            buckets.put(bucket.toString(), bucketObj)
            armBucket(context, bucket, bucketObj)
        }
    }

    private fun armBucket(context: Context, bucket: Int, bucketObj: JSONObject) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val trigger = bucketObj.optLong("trigger", System.currentTimeMillis())
        val repeatDaily = bucketObj.optBoolean("repeatDaily", false)
        // Verbatim buckets (snooze) carry the exact title/body/segments to re-emit
        // unchanged; normal buckets derive them from their segments.
        val title = if (bucketObj.has("title")) bucketObj.optString("title", TITLE) else TITLE
        val body = if (bucketObj.has("body")) bucketObj.optString("body") else composeBody(bucketObj)
        val segs = if (bucketObj.has("segmentsRaw")) bucketObj.optString("segmentsRaw") else segmentsJson(bucketObj)
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = "com.yangfan.yangfan.ALARM_$bucket"
            putExtra(EXTRA_BUCKET, bucket)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_SEGMENTS, segs)
            putExtra(EXTRA_REPEAT_DAILY, repeatDaily)
            putExtra(EXTRA_TRIGGER_AT, trigger)
        }
        val pi = PendingIntent.getBroadcast(
            context, bucket, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        try {
            when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms() ->
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
                else ->
                    am.setExact(AlarmManager.RTC_WAKEUP, trigger, pi)
            }
        } catch (e: SecurityException) {
            am.set(AlarmManager.RTC_WAKEUP, trigger, pi)
        }
    }

    private fun cancelAlarm(context: Context, bucket: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java).apply { action = "com.yangfan.yangfan.ALARM_$bucket" }
        val pi = PendingIntent.getBroadcast(
            context, bucket, intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
    }

    // ── persistence ──────────────────────────────────────────────────────────
    private fun data(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, "{}")
        return try {
            JSONObject(raw ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }
    }

    private fun save(context: Context, obj: JSONObject) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, obj.toString()).apply()
    }

    private fun keysOf(obj: JSONObject): List<String> {
        val list = mutableListOf<String>()
        val keys = obj.keys()
        while (keys.hasNext()) list.add(keys.next())
        return list
    }
}
