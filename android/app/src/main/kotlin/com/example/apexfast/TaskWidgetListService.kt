package com.example.apexfast

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray
import java.io.File
import java.util.Calendar

class TaskWidgetListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Factory(this)
}

private class Factory(private val context: Context) : RemoteViewsService.RemoteViewsFactory {
    data class Row(
        val id: Int,
        val title: String,
        val dueLabel: String,
        val completed: Boolean,
        val bucket: Int,
        val dueMillis: Long,
        val hasReminder: Boolean,
        val createdAt: Long,
    )

    private val rows = mutableListOf<Row>()

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        rows.clear()
        try {
            val file = File(context.dataDir, "app_flutter/apexfast_json/task_collections.json")
            if (!file.exists()) return
            val sp = context.getSharedPreferences("task_widget", Context.MODE_PRIVATE)
            val view = sp.getString("view", "all") ?: "all"
            val groupFilter = if (sp.contains("groupId")) sp.getInt("groupId", -1) else null

            val todayStart = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val dayMs = 24L * 60 * 60 * 1000

            val array = JSONArray(file.readText())
            for (i in 0 until array.length()) {
                val o = array.getJSONObject(i)
                if (o.optBoolean("deleted", false)) continue
                val completed = o.optBoolean("completed", false)

                when (view) {
                    "completed" -> if (!completed) continue
                    "today", "upcoming3", "upcoming7" -> if (completed) continue
                    else -> {}
                }
                val gid = if (o.isNull("groupId")) null else o.optInt("groupId", -1)
                when {
                    groupFilter == null && gid != null -> continue
                    groupFilter != null && gid != groupFilter -> continue
                }
                val dueStr = o.optString("dueDate", "")
                val dueMs = if (dueStr.isBlank()) -1L else isoToMillis(dueStr) ?: -1L
                if (view == "today" || view == "upcoming3" || view == "upcoming7") {
                    if (dueMs < 0) continue
                    // 与 App 端 task_service.dart 对齐：
                    // 今日 = [今天, 明天)；3天 = [今天, 今天+4天)；7天 = [今天, 今天+8天)。
                    // 不再把"昨天（逾期1天）"算进今日/近3天。
                    if (dueMs < todayStart) continue
                    if (view == "today" && dueMs >= todayStart + dayMs) continue
                    if (view == "upcoming3" && dueMs >= todayStart + 4 * dayMs) continue
                    if (view == "upcoming7" && dueMs >= todayStart + 8 * dayMs) continue
                }

                // 与 app 端一致的智能排序分桶
                val bucket = when {
                    view == "completed" -> 2
                    completed -> 2
                    dueMs in 0 until todayStart -> 0   // 逾期
                    dueMs >= todayStart -> 1            // 今天/未来
                    else -> 3                           // 无日期
                }
                rows.add(Row(
                    id = o.optInt("id", i),
                    title = o.optString("title", ""),
                    dueLabel = o.optString("dueLabel", ""),
                    completed = completed,
                    bucket = bucket,
                    dueMillis = if (dueMs < 0) Long.MAX_VALUE else dueMs,
                    hasReminder = !o.isNull("reminderAt") && o.optString("reminderAt", "").isNotBlank(),
                    createdAt = isoToMillis(o.optString("createdAt", "")) ?: 0L,
                ))
            }
            rows.sortWith(compareBy<Row>(
                { it.bucket },
                { it.dueMillis },
                { if (it.hasReminder) 0 else 1 },
                { -it.createdAt },
            ))
        } catch (_: Exception) {
            rows.clear()
        }
    }

    private fun isoToMillis(s: String): Long? {
        return try {
            java.time.Instant.parse(s).toEpochMilli()
        } catch (_: Exception) {
            try {
                java.time.LocalDateTime.parse(s)
                    .atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()
            } catch (_: Exception) { null }
        }
    }

    override fun onDestroy() = rows.clear()
    override fun getCount() = rows.size.coerceAtMost(30)
    override fun getViewTypeCount() = 1
    override fun hasStableIds() = true
    override fun getItemId(position: Int): Long =
        if (position in rows.indices) rows[position].id.toLong() else position.toLong()

    override fun getViewAt(position: Int): RemoteViews {
        val item = rows[position]
        return RemoteViews(context.packageName, R.layout.task_widget_item).apply {
            setTextViewText(R.id.item_title, item.title)
            setTextViewText(R.id.item_due, item.dueLabel)
            setViewVisibility(R.id.item_checkbox_checked,
                if (item.completed) android.view.View.VISIBLE else android.view.View.GONE)
            // 点任务行：与 Provider 里的 setPendingIntentTemplate 合并后拉起 App。
            setOnClickFillInIntent(R.id.item_root, android.content.Intent())
        }
    }

    override fun getLoadingView(): RemoteViews? = null
}
