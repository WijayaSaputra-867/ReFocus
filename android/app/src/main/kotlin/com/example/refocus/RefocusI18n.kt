package com.example.refocus

import android.content.SharedPreferences

object RefocusI18n {
    private const val K_LANG = "flutter.app_language"

    private fun isIndonesian(prefs: SharedPreferences): Boolean {
        return prefs.getString(K_LANG, "en") == "id"
    }

    fun blockerTitle(prefs: SharedPreferences, isDailyLock: Boolean): String {
        return if (isDailyLock) {
            if (isIndonesian(prefs)) "Batas Harian Tercapai" else "Daily Limit Reached"
        } else {
            if (isIndonesian(prefs)) "Waktunya Istirahat" else "Time for a Break"
        }
    }

    fun blockerMessage(
        prefs: SharedPreferences,
        isDailyLock: Boolean,
        cooldownRemaining: String? = null,
    ): String {
        if (isDailyLock) {
            return if (isIndonesian(prefs)) {
                "Jatah sesi harian Anda sudah habis. Kembali lagi besok."
            } else {
                "Your daily session allowance has been used up. Come back tomorrow."
            }
        }
        return if (!cooldownRemaining.isNullOrBlank()) {
            if (isIndonesian(prefs)) {
                "Aplikasi sedang dalam masa jeda. Waktu istirahat tersisa: $cooldownRemaining."
            } else {
                "This app is in cooldown. Break time remaining: $cooldownRemaining."
            }
        } else {
            if (isIndonesian(prefs)) {
                "Waktu buka aplikasi sudah habis. Tarik napas sejenak."
            } else {
                "Your time in this app is up. Take a short breath."
            }
        }
    }

    fun blockerCountdown(prefs: SharedPreferences, seconds: Int): String {
        return if (isIndonesian(prefs)) {
            "Menutup dalam $seconds detik..."
        } else {
            "Closing in $seconds seconds..."
        }
    }

    fun exitNow(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Keluar Sekarang" else "Exit Now"
    }

    fun alertChannelName(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Peringatan & Blokir Refocus" else "Refocus Alerts & Blocking"
    }

    fun alertChannelDescription(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) {
            "Notifikasi muncul saat batas waktu habis atau aplikasi diblokir"
        } else {
            "Notifications shown when your time is up or an app is blocked"
        }
    }

    fun infoChannelName(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Notifikasi Selesai Refocus" else "Refocus Completion Notifications"
    }

    fun infoChannelDescription(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) {
            "Notifikasi saat waktu jeda atau cooldown telah selesai"
        } else {
            "Notifications when a break or cooldown has finished"
        }
    }

    fun serviceChannelName(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Layanan Proteksi Refocus" else "Refocus Protection Service"
    }

    fun serviceChannelDescription(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) {
            "Notifikasi tenang untuk menjaga Refocus tetap aktif di latar belakang"
        } else {
            "A quiet notification that keeps Refocus active in the background"
        }
    }

    fun appFallback(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Aplikasi Distraksi" else "Distracting App"
    }

    fun foregroundIdleText(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) {
            "Proteksi aktif di latar belakang"
        } else {
            "Protection is active in the background"
        }
    }

    fun cooldownNotificationText(prefs: SharedPreferences, remaining: String): String {
        return if (isIndonesian(prefs)) {
            "Cooldown tersisa: $remaining"
        } else {
            "Cooldown remaining: $remaining"
        }
    }

    fun cooldownNotificationTitle(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Refocus • Jeda Istirahat" else "Refocus • Break Time"
    }

    fun pausedSessionText(prefs: SharedPreferences, elapsed: String, trigger: String): String {
        return if (isIndonesian(prefs)) {
            "Sesi dijeda: $elapsed / $trigger"
        } else {
            "Session paused: $elapsed / $trigger"
        }
    }

    fun runningSessionText(prefs: SharedPreferences, elapsed: String, trigger: String): String {
        return if (isIndonesian(prefs)) {
            "Sesi berjalan: $elapsed / $trigger"
        } else {
            "Session running: $elapsed / $trigger"
        }
    }

    fun dailyLimitProgressText(prefs: SharedPreferences, used: Int, limit: Int): String {
        return if (isIndonesian(prefs)) {
            "Batas harian tercapai ($used/$limit)"
        } else {
            "Daily limit reached ($used/$limit)"
        }
    }

    fun sessionFinishedProgressText(prefs: SharedPreferences, used: Int, limit: Int): String {
        return if (isIndonesian(prefs)) {
            "Proteksi aktif di latar belakang (Sesi $used/$limit selesai)"
        } else {
            "Protection is active in the background (Session $used/$limit completed)"
        }
    }

    fun dailyLimitFinishedTitle(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Batas Harian Tercapai" else "Daily Limit Reached"
    }

    fun dailyLimitFinishedMessage(prefs: SharedPreferences, limit: Int): String {
        return if (isIndonesian(prefs)) {
            "Jatah sesi fokus hari ini ($limit sesi) telah habis. Kembali lagi besok."
        } else {
            "Today's focus session allowance ($limit sessions) has been used up. Come back tomorrow."
        }
    }

    fun breakFinishedTitle(prefs: SharedPreferences): String {
        return if (isIndonesian(prefs)) "Waktu Istirahat Selesai" else "Break Finished"
    }

    fun breakFinishedMessage(prefs: SharedPreferences, used: Int, limit: Int): String {
        return if (isIndonesian(prefs)) {
            "Jeda istirahat selesai. Sesi $used dari $limit selesai digunakan."
        } else {
            "Your break is over. Session $used of $limit has been completed."
        }
    }
}
