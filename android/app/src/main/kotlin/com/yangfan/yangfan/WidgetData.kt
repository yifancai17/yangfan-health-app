package com.yangfan.yangfan

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import org.json.JSONObject

/**
 * Stores the home-screen widget data (pushed from Flutter) in SharedPreferences
 * and refreshes the 复诊倒计时 widget. Single source of truth that survives
 * process restarts.
 */
object WidgetData {
    private const val PREFS = "yangfan_widget"
    private const val KEY = "data"

    fun read(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, "{}")
        return try {
            JSONObject(raw ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }
    }

    /** Persists the countdown data and tells the widget to redraw. */
    fun saveAndUpdate(context: Context, days: Int?, hospital: String, date: String) {
        val obj = JSONObject()
        if (days != null) obj.put("days", days)
        obj.put("hospital", hospital)
        obj.put("date", date)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, obj.toString()).apply()
        notifyAll(context)
    }

    /** Broadcasts an update to the 复诊倒计时 widget. */
    fun notifyAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val cdIds = mgr.getAppWidgetIds(ComponentName(context, CountdownWidget::class.java))
        if (cdIds.isNotEmpty()) {
            context.sendBroadcast(Intent(context, CountdownWidget::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, cdIds)
            })
        }
    }
}
