package com.example.seasonlauncher

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

class NotificationCaptureService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName
        if (pkg == packageName || isUrgent(sbn)) return
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val filters = prefs.getStringSet(FILTERS, emptySet()) ?: emptySet()
        if (filters.isEmpty() || !filters.contains(pkg)) return
        val extras = sbn.notification.extras
        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val text = extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()
        if (title.isBlank() && text.isBlank()) return
        val items = JSONArray(prefs.getString(STORE, "[]"))
        val item = JSONObject().apply {
            put("id", UUID.randomUUID().toString())
            put("package", pkg)
            put("title", title)
            put("text", text)
            put("time", System.currentTimeMillis())
        }
        val next = JSONArray()
        next.put(item)
        for (i in 0 until minOf(items.length(), 199)) next.put(items.getJSONObject(i))
        prefs.edit().putString(STORE, next.toString()).apply()
        cancelNotification(sbn.key)
    }

    private fun isUrgent(sbn: StatusBarNotification): Boolean {
        val n = sbn.notification
        val category = n.category.orEmpty()
        val text = n.extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty().lowercase()
        return category == Notification.CATEGORY_CALL || category == Notification.CATEGORY_ALARM ||
            category == Notification.CATEGORY_EVENT ||
            listOf("verification", "security code", "one-time", "otp", "bank", "payment").any { text.contains(it) }
    }

    companion object {
        const val PREFS = "notification_inbox"
        const val STORE = "items"
        const val FILTERS = "filters"
    }
}
