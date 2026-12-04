import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight, local-first translation system.
/// Keeps Flutter UI and Android native layer on the same locale through the
/// shared preference key [app_language] / Android's [flutter.app_language].
class TranslationService extends ChangeNotifier {
  static const String _prefKey = 'app_language';
  String _locale = 'en';

  String get locale => _locale;
  bool get isIndonesian => _locale == 'id';

  static final Map<String, Map<String, String>> _strings = {
    'en': {
      'app_title': 'Refocus',
      'tagline': 'Take back your attention.',
      'home': 'Home',
      'apps': 'Apps',
      'rules': 'Rules',
      'stats': 'Stats',
      'permissions': 'Permissions',
      'focus': 'Focus',

      'protection_on': 'PROTECTION ON',
      'protection_off': 'PROTECTION OFF',
      'protection_enabled': 'Protection enabled',
      'protection_disabled': 'Protection disabled',
      'status_paused': 'SESSION PAUSED',
      'status_distracting': 'DISTRACTING',
      'status_cooldown': 'COOLING DOWN',
      'status_daily_limit': 'DAILY LIMIT REACHED',
      'all_clear': 'All clear',
      'tap_to_enable_protection': 'Tap below to enable protection',
      'resets_at_midnight': 'Resets at midnight',
      'paused_remaining': 'Session paused • Remaining allowance: {time}',
      'cooldown_under_minute': 'Cooldown starts in under a minute…',
      'minutes_until_cooldown': '{minutes} min until cooldown kicks in.',
      'cooldown_support_message': 'Take a breath. Refocus. The urge will pass.',
      'daily_limit_support_message':
          "You've hit today's limit. Great job resisting — see you tomorrow.",
      'sessions_today': 'Sessions today',
      'focus_in_progress_tap': 'Focus in progress — tap to view',
      'start_focus_session': 'Start a focus session',

      'permission_required_title': 'Permissions needed',
      'permission_required_message':
          'Usage Access and Display Over Other Apps are required for the blocker to work.',
      'grant_permission': 'Grant access',
      'test_blocker_title': 'Refocus Blocker Test',
      'test_blocker_preview_message':
          'This is a blocker preview when your app time limit is reached.',
      'test_blocker_ok_message': 'Overlay blocker is active and working properly!',
      'test_blocker_fail_message':
          'Failed to show blocker. Check overlay permission in settings.',
      'test_blocker': 'Test blocker',

      'protected_apps_title': 'Protected Apps',
      'add_protected_app': 'Add Protected App',
      'app_name_hint': 'e.g. Netflix or package name',
      'cancel': 'Cancel',
      'add': 'Add',
      'manually_added': 'Manually added',
      'refresh_installed_apps': 'Refresh installed apps',
      'add_custom_app': 'Add custom app',
      'apps_description':
          'Selected apps count toward your distraction timer across all switches.',
      'apps_currently_protected': '{count} apps currently protected.',
      'no_apps_found': 'No apps found',
      'no_apps_found_message':
          'Usage Access permission is required to list installed apps. Grant it in the Permissions tab, then tap Refresh.',
      'retry': 'Retry',

      'trigger_duration': 'Trigger duration',
      'daily_limit': 'Daily session limit',
      'cooldown_duration': 'Cooldown duration',
      'save_rules': 'Save rules',
      'rules_saved': 'Rules saved.',
      'language': 'Language',
      'preferences_advanced': 'Preferences & Advanced',
      'english': 'English',
      'indonesian': 'Indonesian',
      'backup_restore_title': 'Encrypted Backup & Restore',
      'backup_restore_subtitle': 'Local-first encrypted export and restore',
      'website_blocking': 'Website Blocking',
      'website_blocking_subtitle': '{count} domains in blocklist',
      'category_rules': 'Category Rules',
      'category_rules_subtitle': 'Social ({social}m), Games ({games}m)',
      'encrypted_backup': 'Encrypted Backup',
      'backup_description':
          'Your data stays 100% on your device. Export or import an encrypted backup with a local passphrase.',
      'passphrase': 'Passphrase',
      'export': 'Export',
      'restore_from_clipboard': 'Restore from clipboard',
      'backup_copied': 'Encrypted backup copied to clipboard!',
      'backup_restored': 'Backup restored successfully!',
      'backup_restore_failed': 'Failed to restore: invalid passphrase or data.',
      'blocked_websites': 'Blocked Websites',
      'website_hint': 'e.g. twitter.com',
      'close': 'Close',
      'per_category_rules': 'Per-Category Rules',

      'permissions_title': 'Permissions',
      'refresh_status': 'Refresh status',
      'required': 'Required',
      'usage_access_title': 'Usage Access',
      'usage_access_description':
          'Lets Refocus see which app is in the foreground so it can track time spent in distracting apps. No data leaves your device.',
      'overlay_title': 'Display Over Other Apps',
      'overlay_description':
          'Displays the 5-second countdown blocker over distracting apps when your session ends or cooldown is active, then closes them.',
      'notifications_title': 'Notifications',
      'notifications_description':
          'Sends heads-up alert notifications when your social media session time is up and keeps background protection alive.',
      'battery_title': 'Unrestricted Battery',
      'battery_description':
          'Prevents Android from killing Refocus in the background. Without this, the protection engine may stop after the screen turns off.',
      'accessibility_title': 'Accessibility Service (Instant Detection)',
      'accessibility_description':
          'Provides instant 0-second detection when opening distraction apps and enforces blocking immediately without OS delays.',
      'privacy_commitment': 'Privacy commitment',
      'privacy_commitment_text':
          'Refocus is fully local-first. Permission data, usage statistics, and app lists never leave your device. There are no accounts, no analytics, and no cloud sync.',
      'open_settings': 'Open Settings',
      'granted': 'Granted',
      'missing': 'Missing',

      'statistics_title': 'Statistics',
      'today': 'Today',
      'distraction': 'Distraction',
      'sessions': 'Sessions',
      'remaining': 'Remaining',
      'resisted': 'Resisted',
      'focus_done': 'Focus done',
      'focus_preset': 'Focus preset',
      'this_week_distraction_time': 'This week — distraction time',
      'daily_breakdown': 'Daily breakdown',
      'empty_chart_message':
          'Data will appear after your first distraction session.',
      'resisted_count': '{count} resisted',

      'focus_mode': 'Focus Mode',
      'cancel_focus': 'Cancel Focus',
      'start_focus': 'Start Focus',
      'focus_none_today': 'No focus sessions today yet',
      'focus_completed_today': '{count} {sessionWord} completed today',
      'focus_remaining': 'remaining',
      'focus_label': 'focus',
      'no_protected_apps': 'No apps are currently protected.',
      'protected_apps_monitored':
          '{count} protected {appWord} will be monitored during focus.',
      'focus_complete': 'Focus complete!',
      'focused_for_minutes': 'You stayed focused for {minutes} minutes.',
      'sessions_today_short': '{count} {sessionWord} today',
      'start_another': 'Start another',
      'done': 'Done',

      'onboarding_badge_concept': 'CONCEPT',
      'onboarding_title_concept': 'Take back your attention.',
      'onboarding_subtitle_concept':
          'Switching between TikTok, Instagram, and games bypasses per-app timers. Refocus counts your distraction globally as one continuous session.',
      'onboarding_highlight_concept':
          'Continuous distraction timer · Controlled friction · You set the rules',
      'onboarding_badge_privacy': 'PRIVACY FIRST',
      'onboarding_title_privacy': 'Your data stays on your device.',
      'onboarding_subtitle_privacy':
          'Refocus requires no account, uses no cloud servers, has no analytics, and contains no ads. 100% local-first and open-source.',
      'onboarding_highlight_privacy':
          'Zero telemetry · Offline by design · Fully auditable code',
      'onboarding_badge_permissions': 'TRANSPARENT PERMISSIONS',
      'onboarding_title_permissions': 'Permissions explained plainly.',
      'onboarding_subtitle_permissions':
          'Tap "Grant Permissions" to set up Usage Access, Overlay, and Battery Optimization — all required for Refocus to work properly.',
      'onboarding_highlight_permissions':
          'Reads: foreground package name only.\nNever reads: messages, passwords, or screen contents.',
      'skip': 'Skip',
      'grant_permissions': 'Grant Permissions',
      'get_started': 'Get Started',
      'next': 'Next',

      'dev_exit_app': 'DEV: Exit app',
      'dev_open_tiktok': 'DEV: Open TikTok',
      'dev_cycle': 'Cycle',
      'category_social': 'Social',
      'category_entertainment': 'Entertainment',
      'category_games': 'Games',
    },
    'id': {
      'app_title': 'Refocus',
      'tagline': 'Kembalikan fokus dan perhatianmu.',
      'home': 'Beranda',
      'apps': 'Aplikasi',
      'rules': 'Aturan',
      'stats': 'Statistik',
      'permissions': 'Izin',
      'focus': 'Fokus',

      'protection_on': 'PROTEKSI AKTIF',
      'protection_off': 'PROTEKSI NONAKTIF',
      'protection_enabled': 'Proteksi aktif',
      'protection_disabled': 'Proteksi nonaktif',
      'status_paused': 'SESI DIJEDA',
      'status_distracting': 'TERALIHKAN',
      'status_cooldown': 'SEDANG JEDA',
      'status_daily_limit': 'BATAS HARIAN TERCAPAI',
      'all_clear': 'Aman',
      'tap_to_enable_protection': 'Ketuk di bawah untuk mengaktifkan proteksi',
      'resets_at_midnight': 'Direset pada tengah malam',
      'paused_remaining': 'Sesi dijeda • Sisa jatah: {time}',
      'cooldown_under_minute': 'Cooldown dimulai kurang dari satu menit lagi…',
      'minutes_until_cooldown': '{minutes} mnt lagi sebelum cooldown dimulai.',
      'cooldown_support_message': 'Tarik napas. Fokus lagi. Dorongan ini akan berlalu.',
      'daily_limit_support_message':
          'Kamu sudah mencapai batas hari ini. Kerja bagus menahan diri — sampai jumpa besok.',
      'sessions_today': 'Sesi hari ini',
      'focus_in_progress_tap': 'Fokus sedang berjalan — ketuk untuk melihat',
      'start_focus_session': 'Mulai sesi fokus',

      'permission_required_title': 'Izin diperlukan',
      'permission_required_message':
          'Akses Penggunaan dan Tampilkan di Atas Aplikasi Lain dibutuhkan agar blocker berfungsi.',
      'grant_permission': 'Beri izin',
      'test_blocker_title': 'Tes Blocker Refocus',
      'test_blocker_preview_message':
          'Ini adalah pratinjau blocker saat batas waktu aplikasi tercapai.',
      'test_blocker_ok_message': 'Overlay blocker aktif dan berfungsi normal!',
      'test_blocker_fail_message':
          'Gagal menampilkan blocker. Periksa izin overlay di pengaturan.',
      'test_blocker': 'Tes blocker',

      'protected_apps_title': 'Aplikasi Distraksi',
      'add_protected_app': 'Tambah Aplikasi Distraksi',
      'app_name_hint': 'mis. Netflix atau nama paket',
      'cancel': 'Batal',
      'add': 'Tambah',
      'manually_added': 'Ditambahkan manual',
      'refresh_installed_apps': 'Muat ulang aplikasi terpasang',
      'add_custom_app': 'Tambah aplikasi kustom',
      'apps_description':
          'Aplikasi yang dipilih akan dihitung ke timer distraksi saat berpindah antar aplikasi.',
      'apps_currently_protected': '{count} aplikasi sedang diproteksi.',
      'no_apps_found': 'Tidak ada aplikasi ditemukan',
      'no_apps_found_message':
          'Izin Akses Penggunaan diperlukan untuk menampilkan aplikasi terpasang. Berikan izin di tab Izin, lalu ketuk Muat Ulang.',
      'retry': 'Coba lagi',

      'trigger_duration': 'Durasi pemicu',
      'daily_limit': 'Batas sesi harian',
      'cooldown_duration': 'Durasi cooldown',
      'save_rules': 'Simpan aturan',
      'rules_saved': 'Aturan berhasil disimpan.',
      'language': 'Bahasa',
      'preferences_advanced': 'Preferensi & Lanjutan',
      'english': 'Inggris',
      'indonesian': 'Bahasa Indonesia',
      'backup_restore_title': 'Cadangan & Pemulihan Terenkripsi',
      'backup_restore_subtitle':
          'Ekspor dan pemulihan terenkripsi yang sepenuhnya lokal',
      'website_blocking': 'Pemblokiran Situs Web',
      'website_blocking_subtitle': '{count} domain dalam daftar blokir',
      'category_rules': 'Aturan Kategori',
      'category_rules_subtitle': 'Sosial ({social}m), Game ({games}m)',
      'encrypted_backup': 'Cadangan Terenkripsi',
      'backup_description':
          'Datamu tetap 100% di perangkat. Ekspor atau impor cadangan terenkripsi dengan frasa sandi lokal.',
      'passphrase': 'Frasa sandi',
      'export': 'Ekspor',
      'restore_from_clipboard': 'Pulihkan dari clipboard',
      'backup_copied': 'Cadangan terenkripsi disalin ke clipboard!',
      'backup_restored': 'Cadangan berhasil dipulihkan!',
      'backup_restore_failed':
          'Gagal memulihkan: frasa sandi atau data tidak valid.',
      'blocked_websites': 'Situs Web yang Diblokir',
      'website_hint': 'mis. twitter.com',
      'close': 'Tutup',
      'per_category_rules': 'Aturan per Kategori',

      'permissions_title': 'Izin',
      'refresh_status': 'Muat ulang status',
      'required': 'Wajib',
      'usage_access_title': 'Akses Penggunaan',
      'usage_access_description':
          'Memungkinkan Refocus melihat aplikasi mana yang sedang berada di depan agar waktu pada aplikasi distraksi bisa dihitung. Tidak ada data yang keluar dari perangkatmu.',
      'overlay_title': 'Tampilkan di Atas Aplikasi Lain',
      'overlay_description':
          'Menampilkan blocker hitung mundur 5 detik di atas aplikasi distraksi saat sesi berakhir atau cooldown aktif, lalu menutupnya.',
      'notifications_title': 'Notifikasi',
      'notifications_description':
          'Mengirim notifikasi peringatan saat waktu sesi media sosial habis dan menjaga proteksi latar belakang tetap aktif.',
      'battery_title': 'Baterai Tanpa Batasan',
      'battery_description':
          'Mencegah Android menghentikan Refocus di latar belakang. Tanpa ini, mesin proteksi bisa berhenti setelah layar mati.',
      'accessibility_title': 'Layanan Aksesibilitas (Deteksi Instan)',
      'accessibility_description':
          'Memberikan deteksi instan 0 detik saat aplikasi distraksi dibuka dan menegakkan pemblokiran seketika tanpa jeda OS.',
      'privacy_commitment': 'Komitmen privasi',
      'privacy_commitment_text':
          'Refocus sepenuhnya lokal-first. Data izin, statistik penggunaan, dan daftar aplikasi tidak pernah keluar dari perangkatmu. Tidak ada akun, analitik, atau sinkronisasi cloud.',
      'open_settings': 'Buka Pengaturan',
      'granted': 'Diizinkan',
      'missing': 'Belum ada',

      'statistics_title': 'Statistik',
      'today': 'Hari ini',
      'distraction': 'Distraksi',
      'sessions': 'Sesi',
      'remaining': 'Tersisa',
      'resisted': 'Berhasil ditahan',
      'focus_done': 'Fokus selesai',
      'focus_preset': 'Preset fokus',
      'this_week_distraction_time': 'Minggu ini — waktu distraksi',
      'daily_breakdown': 'Rincian harian',
      'empty_chart_message':
          'Data akan muncul setelah sesi distraksi pertamamu.',
      'resisted_count': '{count} berhasil ditahan',

      'focus_mode': 'Mode Fokus',
      'cancel_focus': 'Batalkan Fokus',
      'start_focus': 'Mulai Fokus',
      'focus_none_today': 'Belum ada sesi fokus hari ini',
      'focus_completed_today': '{count} {sessionWord} selesai hari ini',
      'focus_remaining': 'tersisa',
      'focus_label': 'fokus',
      'no_protected_apps': 'Belum ada aplikasi yang diproteksi.',
      'protected_apps_monitored':
          '{count} aplikasi distraksi akan dipantau selama fokus.',
      'focus_complete': 'Fokus selesai!',
      'focused_for_minutes': 'Kamu tetap fokus selama {minutes} menit.',
      'sessions_today_short': '{count} {sessionWord} hari ini',
      'start_another': 'Mulai lagi',
      'done': 'Selesai',

      'onboarding_badge_concept': 'KONSEP',
      'onboarding_title_concept': 'Kembalikan perhatianmu.',
      'onboarding_subtitle_concept':
          'Berpindah antara TikTok, Instagram, dan game bisa melewati timer per aplikasi. Refocus menghitung distraksi secara global sebagai satu sesi berkelanjutan.',
      'onboarding_highlight_concept':
          'Timer distraksi berkelanjutan · Friksi terkontrol · Aturan kamu sendiri',
      'onboarding_badge_privacy': 'PRIVASI UTAMA',
      'onboarding_title_privacy': 'Datamu tetap di perangkatmu.',
      'onboarding_subtitle_privacy':
          'Refocus tidak memerlukan akun, tidak menggunakan server cloud, tidak memiliki analitik, dan tidak menampilkan iklan. 100% lokal-first dan open-source.',
      'onboarding_highlight_privacy':
          'Tanpa telemetri · Offline sejak awal · Kode sepenuhnya dapat diaudit',
      'onboarding_badge_permissions': 'IZIN YANG JELAS',
      'onboarding_title_permissions': 'Izin dijelaskan dengan sederhana.',
      'onboarding_subtitle_permissions':
          'Ketuk "Beri Izin" untuk menyiapkan Akses Penggunaan, Overlay, dan Optimasi Baterai — semuanya diperlukan agar Refocus berfungsi dengan baik.',
      'onboarding_highlight_permissions':
          'Membaca: nama paket aplikasi yang sedang di depan saja.\nTidak pernah membaca: pesan, kata sandi, atau isi layar.',
      'skip': 'Lewati',
      'grant_permissions': 'Beri Izin',
      'get_started': 'Mulai',
      'next': 'Lanjut',

      'dev_exit_app': 'DEV: Keluar app',
      'dev_open_tiktok': 'DEV: Buka TikTok',
      'dev_cycle': 'Siklus',
      'category_social': 'Sosial',
      'category_entertainment': 'Hiburan',
      'category_games': 'Game',
    },
  };

  TranslationService._(this._locale);

  static Future<TranslationService> create() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLocale = prefs.getString(_prefKey) ?? 'en';
    return TranslationService._(savedLocale);
  }

  Future<void> setLocale(String langCode) async {
    if (_strings.containsKey(langCode) && _locale != langCode) {
      _locale = langCode;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, langCode);
      notifyListeners();
    }
  }

  Future<void> reloadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLocale = prefs.getString(_prefKey) ?? 'en';
    if (_locale != savedLocale) {
      _locale = savedLocale;
      notifyListeners();
    }
  }

  String t(String key, [Map<String, Object?> vars = const {}]) {
    var value = _strings[_locale]?[key] ?? _strings['en']?[key] ?? key;
    for (final entry in vars.entries) {
      value = value.replaceAll('{${entry.key}}', '${entry.value ?? ''}');
    }
    return value;
  }

  String sessionWord(int count) => isIndonesian ? 'sesi' : (count == 1 ? 'session' : 'sessions');

  String appWord(int count) => isIndonesian ? 'aplikasi distraksi' : (count == 1 ? 'app' : 'apps');

  String formatMinutesLabel(int seconds) {
    final minutes = seconds ~/ 60;
    if (isIndonesian) return '$minutes menit';
    return minutes == 1 ? '1 minute' : '$minutes minutes';
  }

  String weekdayShort(int weekday) {
    const en = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const id = ['', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return (isIndonesian ? id : en)[weekday.clamp(0, 7)];
  }

  String monthShort(int month) {
    const en = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const id = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return (isIndonesian ? id : en)[month.clamp(0, 12)];
  }

  String formatDurationCompact(int seconds) {
    if (seconds == 0) return isIndonesian ? '0 mnt' : '0m';
    if (seconds < 60) return isIndonesian ? '$seconds dtk' : '${seconds}s';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0) {
      return isIndonesian ? '$h jam $m mnt' : '${h}h ${m}m';
    }
    return isIndonesian ? '$m mnt' : '${m}m';
  }
}
