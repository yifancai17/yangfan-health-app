package com.yangfan.yangfan

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/**
 * 复诊倒计时 (2x2): "距下次复诊" + "还有XX天", or "暂无复诊安排" when there is no
 * upcoming 未就诊 appointment. Tapping opens the app to 复诊提醒 (未就诊).
 */
class CountdownWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) render(context, manager, id)
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val data = WidgetData.read(context)
            val views = RemoteViews(context.packageName, R.layout.countdown_widget)

            // Compute the countdown + date + weekday from the stored date so the
            // daily auto-update decrements correctly even when the app isn't opened.
            val cal = parseDate(data.optString("date", ""))
            if (cal != null) {
                val days = daysUntil(cal)
                views.setViewVisibility(R.id.cd_content, View.VISIBLE)
                views.setViewVisibility(R.id.cd_bottom, View.VISIBLE)
                views.setViewVisibility(R.id.cd_empty, View.GONE)
                views.setTextViewText(R.id.cd_days_num, days.toString())
                views.setTextViewText(
                    R.id.cd_date,
                    "${cal.get(Calendar.YEAR)}年${cal.get(Calendar.MONTH) + 1}月${cal.get(Calendar.DAY_OF_MONTH)}日",
                )
                views.setTextViewText(R.id.cd_week, weekdayCn(cal))
            } else {
                views.setViewVisibility(R.id.cd_content, View.GONE)
                views.setViewVisibility(R.id.cd_bottom, View.GONE)
                views.setViewVisibility(R.id.cd_empty, View.VISIBLE)
            }

            // Tap → open app to 复诊提醒 未就诊.
            val launch = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("widget_target", "follow_up")
            }
            val pi = PendingIntent.getActivity(
                context, 1001, launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.cd_root, pi)

            manager.updateAppWidget(id, views)
        }

        /** Parses "yyyy-MM-dd" into a midnight Calendar; null if blank/invalid. */
        private fun parseDate(ymd: String): Calendar? {
            if (ymd.isBlank()) return null
            val parts = ymd.split("-")
            if (parts.size != 3) return null
            val y = parts[0].toIntOrNull() ?: return null
            val m = parts[1].toIntOrNull() ?: return null
            val d = parts[2].toIntOrNull() ?: return null
            return Calendar.getInstance().apply {
                set(y, m - 1, d, 0, 0, 0); set(Calendar.MILLISECOND, 0)
            }
        }

        /** Whole-day count from today to [target], clamped to 0 (same-day → 0). */
        private fun daysUntil(target: Calendar): Int {
            val today = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }
            val diff = ((target.timeInMillis - today.timeInMillis) / 86_400_000L).toInt()
            return if (diff < 0) 0 else diff
        }

        private fun weekdayCn(cal: Calendar): String = when (cal.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> "星期一"
            Calendar.TUESDAY -> "星期二"
            Calendar.WEDNESDAY -> "星期三"
            Calendar.THURSDAY -> "星期四"
            Calendar.FRIDAY -> "星期五"
            Calendar.SATURDAY -> "星期六"
            else -> "星期日"
        }
    }
}
