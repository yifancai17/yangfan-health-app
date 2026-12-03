package com.yangfan.yangfan

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Re-arms all persisted alarms after the device reboots. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            -> AlarmScheduler.rescheduleAll(context)
        }
    }
}
