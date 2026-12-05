package com.example.apexfast

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class TaskWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        TaskWidgetProvider.refresh(context)
    }
}
