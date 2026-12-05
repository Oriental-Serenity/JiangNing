package com.example.apexfast

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.widget.RemoteViews

class TaskWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        refresh(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            AppWidgetManager.ACTION_APPWIDGET_UPDATE,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            REFRESH_ACTION -> {
                refresh(context)
                animateRefresh(context)
            }
        }
    }

    companion object {
        private const val PREFS_NAME = "task_widget"
        private const val KEY_ALPHA = "alpha"
        private const val DEFAULT_ALPHA = 65
        private const val MIN_ALPHA = 20
        private const val MAX_ALPHA = 100
        private const val REFRESH_ACTION = "com.example.apexfast.REFRESH_WIDGET"
        private var refreshAnimating = false
        private val refreshHandler = Handler(Looper.getMainLooper())

        fun saveAlpha(context: Context, value: Int) {
            val alpha = value.coerceIn(MIN_ALPHA, MAX_ALPHA)
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putInt(KEY_ALPHA, alpha)
                .commit()
        }

        fun alpha(context: Context): Float {
            val value = context
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getInt(KEY_ALPHA, DEFAULT_ALPHA)
                .coerceIn(MIN_ALPHA, MAX_ALPHA)
            return value / 100f
        }

        /** 当前透明度百分比（20~100，步长 5）。 */
        private fun alphaPercent(context: Context): Int =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getInt(KEY_ALPHA, DEFAULT_ALPHA)
                .coerceIn(MIN_ALPHA, MAX_ALPHA)

        /**
         * 按透明度档位选择预生成的圆角背景。
         *
         * 不再用 RemoteViews.setFloat("setAlpha")：launcher 复用旧 view hierarchy 时
         * 不会重新应用这种"绘制状态"属性，导致首次生效后再也不更新。把透明度烘焙进
         * 背景 drawable 的颜色 alpha，每次 updateAppWidget 都 setBackgroundResource，
         * launcher 必然重新加载背景。
         */
        private fun bgResForAlpha(percent: Int): Int = when ((percent / 5) * 5) {
            20 -> R.drawable.task_widget_bg_20
            25 -> R.drawable.task_widget_bg_25
            30 -> R.drawable.task_widget_bg_30
            35 -> R.drawable.task_widget_bg_35
            40 -> R.drawable.task_widget_bg_40
            45 -> R.drawable.task_widget_bg_45
            50 -> R.drawable.task_widget_bg_50
            55 -> R.drawable.task_widget_bg_55
            60 -> R.drawable.task_widget_bg_60
            65 -> R.drawable.task_widget_bg_65
            70 -> R.drawable.task_widget_bg_70
            75 -> R.drawable.task_widget_bg_75
            80 -> R.drawable.task_widget_bg_80
            85 -> R.drawable.task_widget_bg_85
            90 -> R.drawable.task_widget_bg_90
            95 -> R.drawable.task_widget_bg_95
            else -> R.drawable.task_widget_bg_100
        }

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TaskWidgetProvider::class.java))
            if (ids.isEmpty()) return
            ids.forEach { id -> manager.updateAppWidget(id, buildViews(context, id)) }
            manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_list)
        }

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        private fun viewTitle(view: String): String = when (view) {
            "today" -> "今日"
            "upcoming3" -> "近3天"
            "upcoming7" -> "近7天"
            "completed" -> "已完成"
            else -> "全部"
        }

        private fun buildViews(context: Context, widgetId: Int): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.task_widget)
            val sp = prefs(context)
            val view = sp.getString("view", "all") ?: "all"
            val groupId = if (sp.contains("groupId")) sp.getInt("groupId", -1) else null
            val groupName = groupName(context, groupId)
            val title = if (groupName.isNullOrBlank()) viewTitle(view) else "${viewTitle(view)} · $groupName"
            views.setTextViewText(R.id.widget_title, title)
            // 透明度烘焙进背景 drawable，每次都 setBackgroundResource 触发 launcher 重新加载。
            views.setInt(R.id.widget_root, "setBackgroundResource", bgResForAlpha(alphaPercent(context)))
            val tap = PendingIntent.getActivity(
                context, widgetId,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, tap)
            views.setOnClickPendingIntent(R.id.widget_open, tap)
            views.setRemoteAdapter(R.id.widget_list, Intent(context, TaskWidgetListService::class.java))
            views.setEmptyView(R.id.widget_list, R.id.widget_empty)
            // 列表项点击模板：配合 Factory 里每个 item 的 setOnClickFillInIntent，
            // 点任务行拉起 App。
            views.setPendingIntentTemplate(R.id.widget_list, tap)

            // 右上角刷新按钮：直接发送 Provider 广播，立即重建标题和列表。
            val launch = PendingIntent.getBroadcast(
                context, widgetId + 1000,
                Intent(REFRESH_ACTION).setPackage(context.packageName),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_refresh, launch)
            return views
        }

        private fun animateRefresh(context: Context) {
            if (refreshAnimating) return
            refreshAnimating = true
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TaskWidgetProvider::class.java))
            val frames = intArrayOf(
                R.drawable.widget_refresh_45,
                R.drawable.widget_refresh_90,
                R.drawable.widget_refresh_135,
                R.drawable.widget_refresh_180,
                R.drawable.widget_refresh_225,
                R.drawable.widget_refresh_270,
                R.drawable.widget_refresh_315,
                R.drawable.widget_refresh,
            )
            frames.forEachIndexed { index, frame ->
                refreshHandler.postDelayed({
                    ids.forEach { id ->
                        val views = buildViews(context, id)
                        views.setImageViewResource(R.id.widget_refresh, frame)
                        manager.updateAppWidget(id, views)
                    }
                    if (index == frames.lastIndex) refreshAnimating = false
                }, index * 50L)
            }
        }

        private fun groupName(context: Context, groupId: Int?): String? {
            if (groupId == null || groupId < 0) return null
            return try {
                val file = java.io.File(context.dataDir, "app_flutter/apexfast_json/task_groups.json")
                if (!file.exists()) return null
                val array = org.json.JSONArray(file.readText())
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    if (o.optInt("id", -1) == groupId) return o.optString("name").ifBlank { null }
                }
                null
            } catch (_: Exception) { null }
        }
    }
}
