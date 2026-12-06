package com.example.refocus

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class RefocusAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "RefocusAccessSvc"
        var instance: RefocusAccessibilityService? = null
            private set

        @Volatile
        var currentForegroundPackage: String? = null

        private val IGNORED_TRANSIENT_PACKAGES = setOf(
            "com.refocus.app",
            "com.example.refocus",
            "com.android.systemui",
            "com.google.android.inputmethod.latin",
            "com.touchtype.swiftkey",
            "com.samsung.android.honeyboard",
            "com.android.permissioncontroller",
            "com.google.android.permissioncontroller"
        )
        private val BROWSER_PACKAGES = setOf(
            "com.android.chrome",
            "org.mozilla.firefox",
            "com.microsoft.emmx",
            "com.sec.android.app.sbrowser",
            "com.brave.browser",
            "com.opera.browser"
        )
    }

    private var activeOverlayView: View? = null
    private var overlayDismissRunnable: Runnable? = null
    private var lastBlockerShownAt = 0L
    private val handler = Handler(Looper.getMainLooper())
    private val wm by lazy { getSystemService(Context.WINDOW_SERVICE) as WindowManager }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        Log.d(TAG, "RefocusAccessibilityService connected")
        val prefs = applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        if (prefs.getBoolean("flutter.protection_enabled", false)) {
            RefocusForegroundService.startService(this)
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val isStateChange = event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        val isContentChange = event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        val isWindowsChange = event.eventType == AccessibilityEvent.TYPE_WINDOWS_CHANGED
        if (!isStateChange && !isContentChange && !isWindowsChange) return
        val pkg = event.packageName?.toString()
        if (pkg != null && IGNORED_TRANSIENT_PACKAGES.any { pkg.startsWith(it) }) {
            return
        }

        val prefs = applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean("flutter.protection_enabled", false)
        if (enabled && RefocusForegroundService.instance == null) {
            RefocusForegroundService.startService(this)
        }

        if (enabled && ((pkg != null && BROWSER_PACKAGES.contains(pkg)) || isWindowsChange) && isBlockedWebsiteOpen(prefs)) {
            performGlobalAction(GLOBAL_ACTION_HOME)
            showBlockerOverlay(isDailyLock = false, cooldownRemaining = 0)
            return
        }

        if (!isStateChange && !isWindowsChange) return
        val activePkg = getVisibleProtectedApp(applicationContext) ?: pkg ?: return
        currentForegroundPackage = activePkg

        if (enabled && RefocusForegroundService.isProtectedApp(applicationContext, activePkg)) {
            val now = System.currentTimeMillis()
            val cooldownUntil = getSafeLong(prefs, "flutter.cooldown_until_epoch_ms")
            val status = prefs.getString("flutter.protection_status", "idle") ?: "idle"
            val cooldownRemaining = getSafeInt(prefs, "flutter.cooldown_remaining", 0)
            val sessions = getSafeInt(prefs, "flutter.sessions_today", 0)
            val limit = getSafeInt(prefs, "flutter.daily_session_limit", 5)

            val isCooldownActive = if (cooldownUntil > 0L) (cooldownUntil > now) else (status == "cooldown" && cooldownRemaining > 0)
            val isDailyLock = status == "daily_locked" || status == "dailyLocked" || sessions >= limit

            if (isCooldownActive || isDailyLock) {
                // Instant kick to home and show overlay blocker immediately (even when swiped away)
                performGlobalAction(GLOBAL_ACTION_HOME)
                val rem = if (cooldownUntil > now) ((cooldownUntil - now) / 1000).toInt() else cooldownRemaining
                showBlockerOverlay(isDailyLock = isDailyLock, cooldownRemaining = rem)
                return
            }
        }

        RefocusForegroundService.onForegroundPackageChanged(this, activePkg)
    }

    fun getVisibleProtectedApp(context: Context): String? {
        return try {
            windows.firstNotNullOfOrNull { win ->
                if (win.type != android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION) return@firstNotNullOfOrNull null
                val winPkg = win.root?.packageName?.toString() ?: return@firstNotNullOfOrNull null
                if (RefocusForegroundService.isProtectedApp(context, winPkg)) winPkg else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun isBlockedWebsiteOpen(prefs: SharedPreferences): Boolean {
        val blocked = getBlockedWebsites(prefs)
        if (blocked.isEmpty()) return false
        val roots = try {
            windows.filter { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
                .mapNotNull { it.root }
                .filter { BROWSER_PACKAGES.contains(it.packageName?.toString()) }
        } catch (_: Exception) {
            emptyList()
        }
        val candidates = if (roots.isNotEmpty()) roots else listOfNotNull(rootInActiveWindow)
        return candidates.any { root ->
            val urlText = findUrlBarText(root, 0)?.trim()?.lowercase() ?: return@any false
            val host = urlText.removePrefix("https://").removePrefix("http://")
                .substringBefore('/').substringBefore('?').substringBefore(':')
            blocked.any { domain -> host == domain || host.endsWith(".$domain") }
        }
    }

    private fun getBlockedWebsites(prefs: SharedPreferences): List<String> {
        val raw = prefs.getString("flutter.refocus_blocked_websites", null) ?: return emptyList()
        return try {
            val clean = when {
                raw.startsWith("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!") ->
                    raw.substring("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!".length)
                raw.startsWith("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu") ->
                    raw.substring("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu".length)
                else -> raw
            }
            val arr = org.json.JSONArray(clean)
            (0 until arr.length()).map { arr.getString(it).trim().lowercase() }.filter { it.isNotEmpty() }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun findUrlBarText(node: android.view.accessibility.AccessibilityNodeInfo, depth: Int): String? {
        if (depth > 8) return null
        val id = node.viewIdResourceName ?: ""
        if (node.isEditable || id.contains("url_bar") || id.contains("url")) {
            val text = node.text?.toString()
            if (!text.isNullOrBlank() && text.contains('.')) return text
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val found = findUrlBarText(child, depth + 1)
            if (found != null) return found
        }
        return null
    }

    private fun getSafeLong(prefs: SharedPreferences, key: String): Long {
        return try {
            prefs.getLong(key, 0L)
        } catch (_: Exception) {
            try {
                prefs.getInt(key, 0).toLong()
            } catch (_: Exception) {
                0L
            }
        }
    }

    private fun getSafeInt(prefs: SharedPreferences, key: String, defValue: Int = 0): Int {
        return try {
            prefs.getInt(key, defValue)
        } catch (_: Exception) {
            try {
                prefs.getLong(key, defValue.toLong()).toInt()
            } catch (_: Exception) {
                defValue
            }
        }
    }

    fun isOverlayVisible(): Boolean = activeOverlayView != null

    private fun showBlockerOverlay(isDailyLock: Boolean, cooldownRemaining: Int) {
        if (activeOverlayView != null || RefocusForegroundService.instance?.isOverlayVisible() == true) {
            return
        }
        val now = System.currentTimeMillis()
        if (now - lastBlockerShownAt < 6_000L) return
        lastBlockerShownAt = now
        val prefs = applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        handler.post {
            if (activeOverlayView != null) return@post
            dismissOverlay()
            val ctx = ContextThemeWrapper(this, android.R.style.Theme_DeviceDefault_NoActionBar)
            val density = resources.displayMetrics.density
            val lp = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                PixelFormat.TRANSLUCENT
            ).apply { gravity = Gravity.CENTER }

            val pad = (24 * density).toInt()
            val root = LinearLayout(ctx).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setBackgroundColor(Color.parseColor("#E60F1117"))
                setPadding(pad, pad, pad, pad)
                setOnTouchListener { _, _ -> true }
            }

            val cardBg = GradientDrawable().apply {
                setColor(Color.parseColor("#1A1D27"))
                cornerRadius = 20 * density
                setStroke((1.5 * density).toInt(), Color.parseColor("#2A2E3A"))
            }
            val card = LinearLayout(ctx).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                background = cardBg
                setPadding((28 * density).toInt(), (32 * density).toInt(), (28 * density).toInt(), (32 * density).toInt())
            }

            val formattedRemaining = String.format("%02d:%02d", cooldownRemaining / 60, cooldownRemaining % 60)
            val title = RefocusI18n.blockerTitle(prefs, isDailyLock)
            val message = RefocusI18n.blockerMessage(
                prefs,
                isDailyLock,
                if (isDailyLock) null else formattedRemaining,
            )

            val titleView = TextView(ctx).apply {
                text = title
                setTextColor(Color.parseColor("#F0F6FC"))
                textSize = 20f
                gravity = Gravity.CENTER
                setTypeface(null, Typeface.BOLD)
            }
            val msgView = TextView(ctx).apply {
                text = message
                setTextColor(Color.parseColor("#8B949E"))
                textSize = 14f
                gravity = Gravity.CENTER
                setPadding(0, (14 * density).toInt(), 0, (20 * density).toInt())
            }
            val countView = TextView(ctx).apply {
                text = RefocusI18n.blockerCountdown(prefs, 5)
                setTextColor(Color.parseColor("#58A6FF"))
                textSize = 15f
                gravity = Gravity.CENTER
                setTypeface(null, Typeface.BOLD)
                setPadding(0, 0, 0, (24 * density).toInt())
            }
            val exitBtn = Button(ctx).apply {
                text = RefocusI18n.exitNow(prefs)
                setTextColor(Color.parseColor("#F0F6FC"))
                background = GradientDrawable().apply {
                    setColor(Color.parseColor("#2A2E3A"))
                    cornerRadius = 12 * density
                }
                isAllCaps = false
                setOnClickListener {
                    dismissOverlay()
                    performGlobalAction(GLOBAL_ACTION_HOME)
                }
            }

            card.addView(titleView)
            card.addView(msgView)
            card.addView(countView)
            card.addView(exitBtn)
            root.addView(card)

            try {
                wm.addView(root, lp)
                activeOverlayView = root

                var remaining = 5
                val dismiss = object : Runnable {
                    override fun run() {
                        remaining--
                        if (remaining > 0) {
                            countView.text = RefocusI18n.blockerCountdown(prefs, remaining)
                            handler.postDelayed(this, 1000)
                        } else {
                            dismissOverlay()
                            performGlobalAction(GLOBAL_ACTION_HOME)
                        }
                    }
                }
                overlayDismissRunnable = dismiss
                handler.postDelayed(dismiss, 1000)
            } catch (e: Exception) {
                Log.e(TAG, "showBlockerOverlay failed: ${e.message}")
                dismissOverlay()
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
        }
    }

    private fun dismissOverlay() {
        overlayDismissRunnable?.let { handler.removeCallbacks(it) }
        overlayDismissRunnable = null
        activeOverlayView?.let {
            try {
                if (it.isAttachedToWindow) wm.removeView(it)
            } catch (e: Exception) {
                Log.w(TAG, "dismissOverlay error: ${e.message}")
            }
            activeOverlayView = null
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "RefocusAccessibilityService interrupted")
    }

    override fun onDestroy() {
        super.onDestroy()
        dismissOverlay()
        if (instance == this) instance = null
        currentForegroundPackage = null
    }
}
