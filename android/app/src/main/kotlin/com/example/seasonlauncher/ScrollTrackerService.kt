package com.example.seasonlauncher

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.accessibility.AccessibilityEvent
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs

/**
 * Privacy-first service that:
 * 1. Enforces active Focus app blocks on TYPE_WINDOW_STATE_CHANGED.
 * 2. Estimates scroll distance on TYPE_VIEW_SCROLLED.
 * Never reads screen content (canRetrieveWindowContent="false").
 */
class ScrollTrackerService : AccessibilityService() {
    private val lastScrollY = HashMap<String, Int>()
    private val lastScrollX = HashMap<String, Int>()
    private val dayFmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    private var lastInterceptPkg: String? = null
    private var lastInterceptAt: Long = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return

        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> handleWindowChanged(pkg)
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> handleScrolled(event, pkg)
        }
    }

    private fun handleWindowChanged(pkg: String) {
        val prefs = getSharedPreferences(BLOCKER_PREFS, Context.MODE_PRIVATE)
        val untilMs = prefs.getLong("block_$pkg", 0L)
        if (untilMs <= 0L) return

        val now = System.currentTimeMillis()
        if (now >= untilMs) {
            // Expired — clean up automatically
            prefs.edit()
                .remove("block_$pkg")
                .remove("strict_$pkg")
                .apply()
            return
        }

        // Debounce repeated window events for the same app within 1.2s
        if (pkg == lastInterceptPkg && (now - lastInterceptAt) < 1200L) return
        lastInterceptPkg = pkg
        lastInterceptAt = now

        val strict = prefs.getBoolean("strict_$pkg", false)
        performGlobalAction(GLOBAL_ACTION_HOME)

        val shield = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(EXTRA_BLOCKED_PKG, pkg)
            putExtra(EXTRA_BLOCKED_UNTIL, untilMs)
            putExtra(EXTRA_BLOCKED_STRICT, strict)
        }
        try {
            startActivity(shield)
        } catch (_: Exception) {
        }
    }

    private fun handleScrolled(event: AccessibilityEvent, pkg: String) {
        var deltaPx = 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            deltaPx = abs(event.scrollDeltaY) + abs(event.scrollDeltaX)
        }
        if (deltaPx == 0) {
            val key = "$pkg:${event.className ?: ""}"
            val sy = event.scrollY
            val sx = event.scrollX
            if (sy >= 0) {
                val prev = lastScrollY[key]
                if (prev != null) {
                    val d = abs(sy - prev)
                    if (d in 1..4000) deltaPx += d
                }
                lastScrollY[key] = sy
            }
            if (sx >= 0) {
                val prev = lastScrollX[key]
                if (prev != null) {
                    val d = abs(sx - prev)
                    if (d in 1..4000) deltaPx += d
                }
                lastScrollX[key] = sx
            }
        }
        if (deltaPx <= 0 || deltaPx > 8000) return

        val ydpi = resources.displayMetrics.ydpi.takeIf { it > 50f } ?: 400f
        val metres = (deltaPx.toDouble() / ydpi.toDouble()) * 0.0254
        if (metres <= 0.0 || metres > 5.0) return

        val today = dayFmt.format(Date())
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val dayKey = "day_$today"
        val appDayKey = "app_${today}_$pkg"
        val totalDay = java.lang.Double.longBitsToDouble(prefs.getLong(dayKey, 0L)) + metres
        val totalApp = java.lang.Double.longBitsToDouble(prefs.getLong(appDayKey, 0L)) + metres
        val totalAll = java.lang.Double.longBitsToDouble(prefs.getLong("all_time", 0L)) + metres

        prefs.edit()
            .putLong(dayKey, java.lang.Double.doubleToRawLongBits(totalDay))
            .putLong(appDayKey, java.lang.Double.doubleToRawLongBits(totalApp))
            .putLong("all_time", java.lang.Double.doubleToRawLongBits(totalAll))
            .apply()
    }

    override fun onInterrupt() {
        // No ongoing feedback to interrupt.
    }

    companion object {
        const val PREFS_NAME = "scroll_metrics"
        const val BLOCKER_PREFS = "app_blocker"
        const val EXTRA_BLOCKED_PKG = "extra_blocked_pkg"
        const val EXTRA_BLOCKED_UNTIL = "extra_blocked_until"
        const val EXTRA_BLOCKED_STRICT = "extra_blocked_strict"
    }
}
