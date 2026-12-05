package com.example.apexfast

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.appwidget.AppWidgetManager
import android.content.ComponentName

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "apexfast/widget").setMethodCallHandler { call, result ->
            when (call.method) {
                "refresh" -> { TaskWidgetProvider.refresh(this); result.success(null) }
                "setAlpha" -> {
                    TaskWidgetProvider.saveAlpha(this, call.argument<Int>("value") ?: 65)
                    TaskWidgetProvider.refresh(this)
                    result.success(null)
                }
                "setWidgetFilter" -> {
                    val view = call.argument<String>("view") ?: "all"
                    val groupId = call.argument<Int>("groupId")
                    getSharedPreferences("task_widget", MODE_PRIVATE).edit().apply {
                        putString("view", view)
                        if (groupId == null) remove("groupId") else putInt("groupId", groupId)
                        commit()
                    }
                    TaskWidgetProvider.refresh(this)
                    result.success(null)
                }
                "getAlpha" -> {
                    result.success((TaskWidgetProvider.alpha(this) * 100).toInt())
                }
                "pinWidget" -> {
                    val manager = AppWidgetManager.getInstance(this)
                    val provider = ComponentName(this, TaskWidgetProvider::class.java)
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O &&
                        manager.isRequestPinAppWidgetSupported) {
                        manager.requestPinAppWidget(provider, null, null)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
