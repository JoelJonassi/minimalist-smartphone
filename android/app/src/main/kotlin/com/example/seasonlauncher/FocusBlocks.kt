package com.example.seasonlauncher

import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.provider.Settings
import android.telecom.TelecomManager
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** The accessibility service and UI use the same expiry rules. */
object FocusBlocks {
    private const val PREFS = ScrollTrackerService.BLOCKER_PREFS
    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun boot(context: Context) = Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)
    private fun key(pkg: String) = "block_$pkg"
    private fun today() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun protected(context: Context, pkg: String): Boolean {
        if (pkg == context.packageName || pkg == "com.android.settings" ||
            pkg == "com.google.android.settings" || pkg == "com.android.phone" ||
            pkg == "com.google.android.dialer") return true
        val settings = context.packageManager.resolveActivity(Intent(Settings.ACTION_SETTINGS), 0)?.activityInfo?.packageName
        val phone = context.packageManager.resolveActivity(Intent(Intent.ACTION_DIAL), 0)?.activityInfo?.packageName
        val defaultDialer = context.getSystemService(TelecomManager::class.java)?.defaultDialerPackage
        return pkg == settings || pkg == phone || pkg == defaultDialer
    }

    @Synchronized fun remaining(context: Context, pkg: String): Long {
        val p = prefs(context)
        val wallEnd = p.getLong(key(pkg), 0L)
        if (wallEnd == 0L) return 0L
        val storedBoot = p.getInt("boot_$pkg", -1)
        val elapsedEnd = p.getLong("elapsed_$pkg", 0L)
        val currentBoot = boot(context)
        val left = if (storedBoot >= 0 && storedBoot == currentBoot && elapsedEnd > 0L) {
            elapsedEnd - SystemClock.elapsedRealtime()
        } else {
            // Migrate old blocks and rebase once after a restart. Subsequent reads use elapsed time.
            val wallLeft = wallEnd - System.currentTimeMillis()
            if (wallLeft > 0L && currentBoot >= 0) {
                p.edit().putLong("elapsed_$pkg", SystemClock.elapsedRealtime() + wallLeft)
                    .putInt("boot_$pkg", currentBoot).commit()
            }
            wallLeft
        }
        if (left <= 0L) clear(context, pkg)
        return left.coerceAtLeast(0L)
    }

    @Synchronized fun clear(context: Context, pkg: String) {
        prefs(context).edit().remove(key(pkg)).remove("strict_$pkg")
            .remove("elapsed_$pkg").remove("boot_$pkg")
            .remove("wait_$pkg").remove("wait_boot_$pkg").commit()
    }

    @Synchronized fun start(context: Context, pkg: String, durationMs: Long, strict: Boolean) {
        val p = prefs(context)
        val left = maxOf(remaining(context, pkg), durationMs)
        val nowWall = System.currentTimeMillis()
        p.edit().putLong(key(pkg), nowWall + left)
            .putLong("elapsed_$pkg", SystemClock.elapsedRealtime() + left)
            .putInt("boot_$pkg", boot(context))
            .putBoolean("strict_$pkg", p.getBoolean("strict_$pkg", false) || strict)
            .commit()
    }

    fun blockUntilMidnight(context: Context, pkg: String, strict: Boolean) {
        val now = Calendar.getInstance()
        now.add(Calendar.DAY_OF_YEAR, 1)
        now.set(Calendar.HOUR_OF_DAY, 0)
        now.set(Calendar.MINUTE, 0)
        now.set(Calendar.SECOND, 0)
        now.set(Calendar.MILLISECOND, 0)
        start(context, pkg, now.timeInMillis - System.currentTimeMillis(), strict)
    }

    fun strict(context: Context, pkg: String) = prefs(context).getBoolean("strict_$pkg", false)

    @Synchronized fun beginUnblock(context: Context, pkg: String): Long {
        if (remaining(context, pkg) == 0L || strict(context, pkg)) return 0L
        val p = prefs(context)
        val count = p.getInt("unblocks_${today()}", 0)
        val waitMs = (count + 1L) * 60_000L
        p.edit().putLong("wait_$pkg", SystemClock.elapsedRealtime() + waitMs)
            .putInt("wait_boot_$pkg", boot(context)).commit()
        return waitMs
    }

    @Synchronized fun waitRemaining(context: Context, pkg: String): Long {
        val p = prefs(context)
        if (p.getInt("wait_boot_$pkg", -1) != boot(context)) return Long.MAX_VALUE
        val deadline = p.getLong("wait_$pkg", 0L)
        if (deadline == 0L) return Long.MAX_VALUE
        return (deadline - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
    }

    @Synchronized fun cancelUnblock(context: Context, pkg: String) {
        prefs(context).edit().remove("wait_$pkg").remove("wait_boot_$pkg").commit()
    }

    @Synchronized fun finishUnblock(
        context: Context,
        pkg: String,
        sentence: String,
        challenge: Boolean = false
    ): Boolean {
        if (remaining(context, pkg) == 0L) return true
        if (strict(context, pkg)) return false
        if (!challenge && waitRemaining(context, pkg) != 0L) return false
        if (challenge) {
            val p = prefs(context)
            val dayKey = "unblocks_${today()}"
            p.edit().putInt(dayKey, p.getInt(dayKey, 0) + 1).commit()
            clear(context, pkg)
            return true
        }
        val words = sentence.trim().split(Regex("\\s+")).filter { it.isNotBlank() }
        if (words.size < 5 || sentence.trim().length < 20 || !sentence.trim().last().let { it == '.' || it == '!' || it == '?' }) return false
        val p = prefs(context)
        val dayKey = "unblocks_${today()}"
        p.edit().putInt(dayKey, p.getInt(dayKey, 0) + 1).commit()
        clear(context, pkg)
        return true
    }
}
