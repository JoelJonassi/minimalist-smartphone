package com.example.seasonlauncher

import android.Manifest
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.role.RoleManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.AlarmClock
import android.provider.CalendarContract
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    private companion object {
        const val REQUEST_LOCK_BACKGROUND = 2101
        const val EXTRA_SHOW_LOCK_SURFACE = "show_lock_surface"
    }
    private var channel: MethodChannel? = null
    private val bgExecutor = Executors.newFixedThreadPool(3)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var lastBatteryLevel = -1
    private var lastBatteryCharging = false
    private val lockBackgroundFile = "lock_background.bin"

    private val packageReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            channel?.invokeMethod("appsChanged", null)
        }
    }

    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val info = parseBattery(intent) ?: return
            val level = info["level"] as Int
            val charging = info["charging"] as Boolean
            if (level != lastBatteryLevel || charging != lastBatteryCharging) {
                lastBatteryLevel = level
                lastBatteryCharging = charging
                channel?.invokeMethod("batteryChanged", info)
            }
        }
    }

    private val screenLockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val action = intent?.action
            if (action == Intent.ACTION_SCREEN_OFF) {
                channel?.invokeMethod("screenStateChanged", false)
                val lockSurfaceEnabled = getSharedPreferences("launcher_lock", Context.MODE_PRIVATE)
                    .getBoolean("enabled", true)
                if (!lockSurfaceEnabled) return
                // Put the launcher lock surface above the system keyguard even when
                // another app was in the foreground when the screen was locked.
                try {
                    startActivity(Intent(this@MainActivity, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                        putExtra(EXTRA_SHOW_LOCK_SURFACE, true)
                    })
                } catch (_: Exception) {
                }
            } else if (action == Intent.ACTION_SCREEN_ON) {
                channel?.invokeMethod("screenStateChanged", true)
            } else if (action == Intent.ACTION_USER_PRESENT) {
                incrementTodayUnlocks()
            }
            channel?.invokeMethod("lockStateChanged", isDeviceLocked())
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
        }
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addAction(Intent.ACTION_PACKAGE_CHANGED)
            addDataScheme("package")
        }
        val batteryFilter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        val lockFilter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(packageReceiver, filter, RECEIVER_EXPORTED)
            registerReceiver(batteryReceiver, batteryFilter, RECEIVER_EXPORTED)
            registerReceiver(screenLockReceiver, lockFilter, RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(packageReceiver, filter)
            @Suppress("DEPRECATION")
            registerReceiver(batteryReceiver, batteryFilter)
            @Suppress("DEPRECATION")
            registerReceiver(screenLockReceiver, lockFilter)
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(packageReceiver)
        } catch (_: Exception) {
        }
        try {
            unregisterReceiver(batteryReceiver)
        } catch (_: Exception) {
        }
        try {
            unregisterReceiver(screenLockReceiver)
        } catch (_: Exception) {
        }
        bgExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val blockedPkg = intent.getStringExtra(ScrollTrackerService.EXTRA_BLOCKED_PKG)
        if (intent.getBooleanExtra(EXTRA_SHOW_LOCK_SURFACE, false)) {
            channel?.invokeMethod("lockStateChanged", true)
            return
        }
        if (blockedPkg != null) {
            val untilMs = intent.getLongExtra(ScrollTrackerService.EXTRA_BLOCKED_UNTIL, 0L)
            val strict = intent.getBooleanExtra(ScrollTrackerService.EXTRA_BLOCKED_STRICT, false)
            channel?.invokeMethod(
                "blockedAppIntercepted",
                mapOf("id" to blockedPkg, "untilMs" to untilMs, "strict" to strict)
            )
            return
        }
        channel?.invokeMethod("homePressed", null)
    }

    private fun <T> runAsync(result: MethodChannel.Result, block: () -> T) {
        if (bgExecutor.isShutdown) {
            result.success(null)
            return
        }
        bgExecutor.execute {
            try {
                val value = block()
                mainHandler.post {
                    if (!isDestroyed) result.success(value)
                }
            } catch (e: Exception) {
                mainHandler.post {
                    if (!isDestroyed) result.error("launcher", e.message, null)
                }
            }
        }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val methodChannel = MethodChannel(engine.dartExecutor.binaryMessenger, "launcher")
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "apps" -> runAsync(result) { apps() }
                    "icon" -> {
                        val pkg = call.arguments as String
                        runAsync(result) {
                            try { appIcon(pkg) } catch (_: Exception) { null }
                        }
                    }
                    "usage" -> runAsync(result) { usageMinutes() }
                    "usageDetails" -> runAsync(result) { usageDetails() }
                    "battery" -> runAsync(result) { batteryInfo() }
                    "scrollMetrics" -> runAsync(result) { scrollMetrics() }
                    "contextSummary" -> runAsync(result) { contextSummary() }
                    "getBlockedApps" -> runAsync(result) { getBlockedApps() }
                    "startFocusBlock" -> {
                        val args = call.arguments as? Map<*, *>
                        val pkgs = (args?.get("packages") as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                        val durationMin = (args?.get("durationMinutes") as? Number)?.toInt() ?: 30
                        val strict = (args?.get("strict") as? Boolean) ?: false
                        val untilMidnight = (args?.get("untilMidnight") as? Boolean) ?: false
                        runAsync(result) { startFocusBlock(pkgs, durationMin, strict, untilMidnight) }
                    }
                    "unblockApp" -> {
                        result.error("unblock", "Use the normal mode waiting step", null)
                    }
                    "beginUnblock" -> {
                        val pkg = call.arguments as String
                        result.success(FocusBlocks.beginUnblock(this, pkg))
                    }
                    "unblockWaitRemaining" -> {
                        val pkg = call.arguments as String
                        result.success(FocusBlocks.waitRemaining(this, pkg))
                    }
                    "cancelUnblock" -> {
                        FocusBlocks.cancelUnblock(this, call.arguments as String)
                        result.success(null)
                    }
                    "finishUnblock" -> {
                        val args = call.arguments as Map<*, *>
                        val pkg = args["package"] as String
                        val success = FocusBlocks.finishUnblock(
                            this,
                            pkg,
                            args["sentence"] as String,
                            (args["challenge"] as? Boolean) ?: false
                        )
                        result.success(mapOf("success" to success, "blocks" to getBlockedApps()["blocks"]))
                    }
                    "isDefaultLauncher" -> runAsync(result) { isDefaultLauncher() }
                    "isLocked" -> result.success(isDeviceLocked())
                    "setShowWhenLocked" -> {
                        val enabled = (call.arguments as? Boolean) ?: true
                        getSharedPreferences("launcher_lock", Context.MODE_PRIVATE)
                            .edit().putBoolean("enabled", enabled).apply()
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                            setShowWhenLocked(enabled)
                        }
                        result.success(null)
                    }
                    "setDailyAppLimits" -> {
                        val limits = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        val prefs = getSharedPreferences(ScrollTrackerService.BLOCKER_PREFS, Context.MODE_PRIVATE)
                        val edit = prefs.edit()
                        prefs.all.keys.filter { it.startsWith("limit_") }.forEach { edit.remove(it) }
                        limits.forEach { (pkg, minutes) ->
                            if (pkg is String && minutes is Number && minutes.toInt() > 0) {
                                edit.putInt("limit_$pkg", minutes.toInt())
                            }
                        }
                        edit.apply()
                        result.success(null)
                    }
                    "notificationSettings" -> {
                        startActivity(Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS"))
                        result.success(null)
                    }
                    "getSavedNotifications" -> {
                        val raw = getSharedPreferences(NotificationCaptureService.PREFS, MODE_PRIVATE)
                            .getString(NotificationCaptureService.STORE, "[]") ?: "[]"
                        val json = JSONArray(raw)
                        val list = ArrayList<Map<String, Any?>>()
                        for (i in 0 until json.length()) {
                            val item = json.getJSONObject(i)
                            list.add(mapOf("id" to item.optString("id"), "package" to item.optString("package"),
                                "title" to item.optString("title"), "text" to item.optString("text"), "time" to item.optLong("time")))
                        }
                        result.success(list)
                    }
                    "setNotificationFilters" -> {
                        val filters = (call.arguments as? List<*>)?.filterIsInstance<String>()?.toSet() ?: emptySet()
                        getSharedPreferences(NotificationCaptureService.PREFS, MODE_PRIVATE).edit()
                            .putStringSet(NotificationCaptureService.FILTERS, filters).apply()
                        result.success(null)
                    }
                    "clearSavedNotification" -> {
                        val id = call.arguments as String
                        val prefs = getSharedPreferences(NotificationCaptureService.PREFS, MODE_PRIVATE)
                        val old = JSONArray(prefs.getString(NotificationCaptureService.STORE, "[]") ?: "[]")
                        val next = JSONArray()
                        for (i in 0 until old.length()) if (old.getJSONObject(i).optString("id") != id) next.put(old.getJSONObject(i))
                        prefs.edit().putString(NotificationCaptureService.STORE, next.toString()).apply()
                        result.success(null)
                    }
                    "openSavedNotification" -> {
                        val pkg = call.arguments as String
                        packageManager.getLaunchIntentForPackage(pkg)?.let { startActivity(it) }
                        result.success(null)
                    }
                    "getLockBackgroundPath" -> result.success(lockBackgroundFile().takeIf { it.exists() }?.absolutePath)
                    "clearLockBackground" -> {
                        lockBackgroundFile().delete()
                        result.success(null)
                        channel?.invokeMethod("lockBackgroundChanged", null)
                    }
                    "pickLockBackground" -> {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }, REQUEST_LOCK_BACKGROUND)
                        result.success(null)
                    }
                    "unlock" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val km = getSystemService(KeyguardManager::class.java)
                            km?.requestDismissKeyguard(this, null)
                        }
                        result.success(null)
                    }
                    "requestCalendarPermission" -> {
                        if (checkSelfPermission(Manifest.permission.READ_CALENDAR) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.READ_CALENDAR), 1002)
                        }
                        result.success(null)
                    }
                    "setDefaultLauncher" -> {
                        requestDefaultLauncher()
                        result.success(null)
                    }
                    else -> {
                        val intent = when (call.method) {
                            "open" -> packageManager.getLaunchIntentForPackage(call.arguments as String)
                            "phone" -> Intent(Intent.ACTION_DIAL)
                            "messages" -> {
                                val msg = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_APP_MESSAGING)
                                if (msg.resolveActivity(packageManager) != null) msg
                                else Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:"))
                            }
                            "camera" -> Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
                            "clock" -> Intent(AlarmClock.ACTION_SHOW_ALARMS)
                            "calendar" -> Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_APP_CALENDAR)
                            "usageSettings" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                            "accessibilitySettings" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            "appPermissions" -> Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            "homeSettings" -> Intent(Settings.ACTION_HOME_SETTINGS)
                            "appInfo" -> Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:${call.arguments as String}")
                            )
                            "uninstall" -> Intent(
                                Intent.ACTION_DELETE,
                                Uri.parse("package:${call.arguments as String}")
                            )
                            "openUrl" -> Intent(
                                Intent.ACTION_VIEW,
                                Uri.parse(call.arguments as String)
                            )
                            else -> null
                        }
                        if (intent != null) {
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                }
            } catch (e: Exception) {
                result.error("launcher", e.message, null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_LOCK_BACKGROUND || resultCode != RESULT_OK) return
        val uri = data?.data ?: return
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: Exception) {
        }
        try {
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(lockBackgroundFile()).use { output -> input.copyTo(output) }
            }
            channel?.invokeMethod("lockBackgroundChanged", lockBackgroundFile().absolutePath)
        } catch (_: IOException) {
        }
    }

    private fun lockBackgroundFile(): File = File(filesDir, lockBackgroundFile)

    private fun getBlockedApps(): Map<String, Any> {
        val prefs = getSharedPreferences(ScrollTrackerService.BLOCKER_PREFS, Context.MODE_PRIVATE)
        val active = HashMap<String, Map<String, Any>>()
        for ((key, value) in prefs.all) {
            if (!key.startsWith("block_") || value !is Long) continue
            val pkg = key.removePrefix("block_")
            val remaining = FocusBlocks.remaining(this, pkg)
            if (remaining > 0L) {
                val strict = prefs.getBoolean("strict_$pkg", false)
                active[pkg] = mapOf("untilMs" to System.currentTimeMillis() + remaining,
                    "remainingMs" to remaining, "strict" to strict)
            }
        }
        return mapOf(
            "serviceEnabled" to isScrollServiceEnabled(),
            "blocks" to active
        )
    }

    private fun startFocusBlock(
        packages: List<String>,
        durationMinutes: Int,
        strict: Boolean,
        untilMidnight: Boolean
    ): Map<String, Any> {
        val durationMs = if (untilMidnight) {
            Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis - System.currentTimeMillis()
        } else {
            durationMinutes.coerceAtLeast(1) * 60_000L
        }
        for (pkg in packages) {
            if (FocusBlocks.protected(this, pkg)) continue
            FocusBlocks.start(this, pkg, durationMs.coerceAtLeast(60_000L), strict)
        }
        return getBlockedApps()
    }

    private fun todayKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun incrementTodayUnlocks() {
        val prefs = getSharedPreferences(ScrollTrackerService.PREFS_NAME, Context.MODE_PRIVATE)
        val key = "unlocks_${todayKey()}"
        prefs.edit().putInt(key, prefs.getInt(key, 0) + 1).apply()
    }

    private fun isScrollServiceEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val expected = ComponentName(this, ScrollTrackerService::class.java).flattenToString()
        val shortName = "$packageName/.ScrollTrackerService"
        return enabled.split(':').any {
            it.equals(expected, ignoreCase = true) || it.equals(shortName, ignoreCase = true)
        }
    }

    private fun scrollMetrics(): Map<String, Any> {
        val prefs = getSharedPreferences(ScrollTrackerService.PREFS_NAME, Context.MODE_PRIVATE)
        val all = prefs.all
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val cal = Calendar.getInstance()
        val todayStr = fmt.format(cal.time)
        val curYear = todayStr.substring(0, 4)
        val curMonth = todayStr.substring(0, 7)

        fun getDouble(key: String): Double {
            val bits = all[key] as? Long ?: return 0.0
            return java.lang.Double.longBitsToDouble(bits)
        }

        val todayM = getDouble("day_$todayStr")
        val allTimeM = getDouble("all_time")

        // Last 7 days (oldest -> today) & previous 7 days for week-over-week comparison
        val last7 = ArrayList<Map<String, Any>>()
        var weekM = 0.0
        var prevWeekM = 0.0
        val dayLabels = arrayOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
        for (offset in 6 downTo 0) {
            val c = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -offset) }
            val k = fmt.format(c.time)
            val m = getDouble("day_$k")
            weekM += m
            val dow = (c.get(Calendar.DAY_OF_WEEK) + 5) % 7 // Mon=0..Sun=6
            last7.add(mapOf("day" to dayLabels[dow], "metres" to m))
        }
        for (offset in 13 downTo 7) {
            val c = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -offset) }
            prevWeekM += getDouble("day_${fmt.format(c.time)}")
        }

        var monthM = 0.0
        var yearM = 0.0
        val appPrefix = "app_${todayStr}_"
        val perApp = ArrayList<Map<String, Any>>()

        for ((key, value) in all) {
            if (value !is Long) continue
            val m = java.lang.Double.longBitsToDouble(value)
            if (key.startsWith("day_")) {
                val datePart = key.removePrefix("day_")
                if (datePart.startsWith(curMonth)) monthM += m
                if (datePart.startsWith(curYear)) yearM += m
            } else if (key.startsWith(appPrefix) && m > 0.05) {
                val pkg = key.removePrefix(appPrefix)
                val label = try {
                    val ai = packageManager.getApplicationInfo(pkg, 0)
                    packageManager.getApplicationLabel(ai).toString()
                } catch (_: Exception) {
                    pkg
                }
                perApp.add(mapOf("id" to pkg, "name" to label, "metres" to m))
            }
        }
        perApp.sortByDescending { it["metres"] as Double }

        return mapOf(
            "enabled" to isScrollServiceEnabled(),
            "today" to todayM,
            "week" to weekM,
            "prevWeek" to prevWeekM,
            "month" to monthM,
            "year" to yearM,
            "allTime" to allTimeM,
            "last7" to last7,
            "perApp" to perApp.take(12)
        )
    }

    private fun contextSummary(): Map<String, Any?> {
        val prefs = getSharedPreferences(ScrollTrackerService.PREFS_NAME, Context.MODE_PRIVATE)
        val unlocks = prefs.getInt("unlocks_${todayKey()}", 0)

        // Next alarm
        var nextAlarmMs: Long? = null
        try {
            val am = getSystemService(AlarmManager::class.java)
            nextAlarmMs = am?.nextAlarmClock?.triggerTime
        } catch (_: Exception) {
        }

        // Next calendar event (next 24h) if READ_CALENDAR is granted
        val hasCalendarPerm =
            checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED
        var nextEventTitle: String? = null
        var nextEventMs: Long? = null
        if (hasCalendarPerm) {
            try {
                val now = System.currentTimeMillis()
                val end = now + 24L * 60L * 60L * 1000L
                val uri = CalendarContract.Instances.CONTENT_URI.buildUpon()
                    .appendPath(now.toString())
                    .appendPath(end.toString())
                    .build()
                val projection = arrayOf(
                    CalendarContract.Instances.TITLE,
                    CalendarContract.Instances.BEGIN,
                    CalendarContract.Instances.ALL_DAY
                )
                contentResolver.query(
                    uri,
                    projection,
                    "${CalendarContract.Instances.BEGIN} >= ?",
                    arrayOf(now.toString()),
                    "${CalendarContract.Instances.BEGIN} ASC"
                )?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val allDay = cursor.getInt(2) == 1
                        if (allDay) continue
                        val title = cursor.getString(0)?.trim()
                        if (!title.isNullOrEmpty()) {
                            nextEventTitle = title
                            nextEventMs = cursor.getLong(1)
                            break
                        }
                    }
                }
            } catch (_: Exception) {
            }
        }

        return mapOf(
            "unlocks" to unlocks,
            "nextAlarmMs" to nextAlarmMs,
            "nextEventTitle" to nextEventTitle,
            "nextEventMs" to nextEventMs,
            "hasCalendarPermission" to hasCalendarPerm
        )
    }

    private fun isDeviceLocked(): Boolean {
        val km = getSystemService(KeyguardManager::class.java)
        return km?.isKeyguardLocked == true
    }

    private fun isDefaultLauncher(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val roleManager = getSystemService(RoleManager::class.java)
            if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_HOME)) {
                return roleManager.isRoleHeld(RoleManager.ROLE_HOME)
            }
        }
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved = packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
        return resolved?.activityInfo?.packageName == packageName
    }

    @Suppress("DEPRECATION")
    private fun requestDefaultLauncher() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val roleManager = getSystemService(RoleManager::class.java)
            if (roleManager != null &&
                roleManager.isRoleAvailable(RoleManager.ROLE_HOME) &&
                !roleManager.isRoleHeld(RoleManager.ROLE_HOME)
            ) {
                try {
                    startActivityForResult(roleManager.createRequestRoleIntent(RoleManager.ROLE_HOME), 1001)
                    return
                } catch (_: Exception) {
                }
            }
        }
        startActivity(Intent(Settings.ACTION_HOME_SETTINGS))
    }

    private fun parseBattery(intent: Intent?): Map<String, Any>? {
        if (intent == null) return null
        val rawLevel = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
        if (rawLevel < 0 || scale <= 0) return null
        val pct = ((rawLevel * 100f) / scale).toInt().coerceIn(0, 100)
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        return mapOf("level" to pct, "charging" to charging)
    }

    private fun batteryInfo(): Map<String, Any> {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        return parseBattery(intent) ?: mapOf("level" to 100, "charging" to false)
    }

    private fun appIcon(pkg: String): ByteArray {
        val drawable = packageManager.getApplicationIcon(pkg)
        val size = 72
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(canvas)
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 85, out)
        bitmap.recycle()
        return out.toByteArray()
    }

    private fun apps(): List<Map<String, String>> {
        val main = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(main, 0)
            .map { mapOf("id" to it.activityInfo.packageName, "name" to it.loadLabel(packageManager).toString()) }
            .filter { it["id"] != packageName }
            .map { it + ("protected" to FocusBlocks.protected(this, it.getValue("id")).toString()) }
            .distinctBy { it["id"] }
    }

    @Suppress("DEPRECATION")
    private fun usageMinutes(): Int? {
        val ops = getSystemService(APP_OPS_SERVICE) as AppOpsManager
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        if (mode != AppOpsManager.MODE_ALLOWED) return null
        val start = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0)
        }.timeInMillis
        val now = System.currentTimeMillis()
        val events = (getSystemService(USAGE_STATS_SERVICE) as UsageStatsManager).queryEvents(start, now)
        val event = UsageEvents.Event()
        val open = HashMap<String, Long>()
        var total = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.packageName == packageName) continue
            val key = event.packageName + event.className
            if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) open[key] = event.timeStamp
            if (event.eventType == UsageEvents.Event.MOVE_TO_BACKGROUND) {
                open.remove(key)?.let { total += event.timeStamp - it }
            }
        }
        open.values.forEach { total += now - it }
        return (total / 60000).toInt()
    }

    @Suppress("DEPRECATION")
    private fun usageDetails(): Map<String, Any>? {
        val ops = getSystemService(APP_OPS_SERVICE) as AppOpsManager
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        if (mode != AppOpsManager.MODE_ALLOWED) return null

        val usm = getSystemService(USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val dayLabels = arrayOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")

        // Today's per-app screen time from UsageEvents
        val startToday = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val events = usm.queryEvents(startToday, now)
        val event = UsageEvents.Event()
        val open = HashMap<String, Long>()
        val perPkgMs = HashMap<String, Long>()
        var totalTodayMs = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.packageName == packageName) continue
            val key = event.packageName + "|" + event.className
            if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                open[key] = event.timeStamp
            } else if (event.eventType == UsageEvents.Event.MOVE_TO_BACKGROUND) {
                open.remove(key)?.let { startTs ->
                    val dur = (event.timeStamp - startTs).coerceAtLeast(0L)
                    totalTodayMs += dur
                    perPkgMs[event.packageName] = (perPkgMs[event.packageName] ?: 0L) + dur
                }
            }
        }
        for ((key, startTs) in open) {
            val pkg = key.substringBefore("|")
            val dur = (now - startTs).coerceAtLeast(0L)
            totalTodayMs += dur
            perPkgMs[pkg] = (perPkgMs[pkg] ?: 0L) + dur
        }

        val topApps = perPkgMs.entries
            .filter { it.value >= 60_000L }
            .sortedByDescending { it.value }
            .take(10)
            .map { (pkg, ms) ->
                val label = try {
                    val ai = packageManager.getApplicationInfo(pkg, 0)
                    packageManager.getApplicationLabel(ai).toString()
                } catch (_: Exception) {
                    pkg
                }
                mapOf("id" to pkg, "name" to label, "minutes" to (ms / 60_000L).toInt())
            }

        // Last 7 days screen time (using daily aggregated UsageStats for past days + exact today)
        val last7 = ArrayList<Map<String, Any>>()
        for (offset in 6 downTo 0) {
            val dayStart = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, -offset)
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }
            val dow = (dayStart.get(Calendar.DAY_OF_WEEK) + 5) % 7
            val mins = if (offset == 0) {
                (totalTodayMs / 60_000L).toInt()
            } else {
                val s = dayStart.timeInMillis
                val e = s + 24L * 60L * 60L * 1000L
                val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, s, e) ?: emptyList()
                val sumMs = stats
                    .filter { it.packageName != packageName && it.firstTimeStamp >= s - 3_600_000L }
                    .sumOf { it.totalTimeInForeground }
                (sumMs / 60_000L).toInt()
            }
            last7.add(mapOf("day" to dayLabels[dow], "minutes" to mins))
        }

        return mapOf(
            "todayMinutes" to (totalTodayMs / 60_000L).toInt(),
            "topApps" to topApps,
            "last7" to last7
        )
    }
}
