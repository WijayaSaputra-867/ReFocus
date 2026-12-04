import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/platform_service.dart';
import '../services/translation_service.dart';
import '../theme.dart';

/// Permission status screen (Phase 2).
/// Shows usage-stats permission and battery optimization status,
/// with one-tap actions to open the relevant Android settings page.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _hasUsage = false;
  bool _hasBattery = false;
  bool _hasOverlay = false;
  bool _hasNotification = false;
  bool _hasAccessibility = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Re-check after user returns from the Settings app
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final usage = await PlatformService.hasUsagePermission();
    final battery = await PlatformService.hasBatteryOptimizationIgnored();
    final overlay = await PlatformService.hasOverlayPermission();
    final notif = await PlatformService.hasNotificationPermission();
    final accessibility = await PlatformService.hasAccessibilityPermission();
    if (mounted) {
      setState(() {
        _hasUsage = usage;
        _hasBattery = battery;
        _hasOverlay = overlay;
        _hasNotification = notif;
        _hasAccessibility = accessibility;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationService>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          tr.t('permissions_title'),
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: tr.t('refresh_status'),
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.accentIdle),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                _SectionHeader(text: tr.t('required')),
                const SizedBox(height: 12),
                _PermissionCard(
                  icon: Icons.bar_chart_outlined,
                  title: tr.t('usage_access_title'),
                  description: tr.t('usage_access_description'),
                  granted: _hasUsage,
                  onFix: () async {
                    await PlatformService.requestUsagePermission();
                  },
                ),
                const SizedBox(height: 12),
                _PermissionCard(
                  icon: Icons.layers_outlined,
                  title: tr.t('overlay_title'),
                  description: tr.t('overlay_description'),
                  granted: _hasOverlay,
                  onFix: () async {
                    await PlatformService.requestOverlayPermission();
                  },
                  onTest: () async {
                    final shown = await PlatformService.showOverlayBlocker(
                      title: tr.t('test_blocker_title'),
                      message: tr.t('test_blocker_ok_message'),
                      seconds: 5,
                    );
                    if (!shown && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(tr.t('test_blocker_fail_message')),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 12),
                _PermissionCard(
                  icon: Icons.notifications_outlined,
                  title: tr.t('notifications_title'),
                  description: tr.t('notifications_description'),
                  granted: _hasNotification,
                  onFix: () async {
                    await PlatformService.requestNotificationPermission();
                  },
                ),
                const SizedBox(height: 12),
                _PermissionCard(
                  icon: Icons.battery_charging_full_outlined,
                  title: tr.t('battery_title'),
                  description: tr.t('battery_description'),
                  granted: _hasBattery,
                  onFix: () async {
                    await PlatformService.requestIgnoreBatteryOptimization();
                  },
                ),
                const SizedBox(height: 12),
                _PermissionCard(
                  icon: Icons.accessibility_new_outlined,
                  title: tr.t('accessibility_title'),
                  description: tr.t('accessibility_description'),
                  granted: _hasAccessibility,
                  onFix: () async {
                    await PlatformService.requestAccessibilityPermission();
                  },
                ),
                const SizedBox(height: 32),
                _SectionHeader(text: tr.t('privacy_commitment')),
                const SizedBox(height: 12),
                _InfoCard(
                  icon: Icons.lock_outline,
                  text: tr.t('privacy_commitment_text'),
                ),
              ],
            ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }
}

// ── Permission card ───────────────────────────────────────────────────────────

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onFix,
    this.onTest,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final VoidCallback onFix;
  final VoidCallback? onTest;

  @override
  Widget build(BuildContext context) {
    final accent = granted ? AppColors.accentIdle : AppColors.accentDistracting;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withAlpha(50), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              _StatusBadge(granted: granted),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          if (!granted) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentIdle.withAlpha(30),
                  foregroundColor: AppColors.accentIdle,
                  side: BorderSide(color: AppColors.accentIdle.withAlpha(80)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: onFix,
                child: Text(context.watch<TranslationService>().t('open_settings')),
              ),
            ),
          ] else if (onTest != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accentIdle,
                  side: BorderSide(color: AppColors.accentIdle.withAlpha(80)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                onPressed: onTest,
                label: Text(context.watch<TranslationService>().t('test_blocker')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Status badge ──────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.granted});
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final color = granted ? AppColors.accentIdle : AppColors.accentDistracting;
    final label = context.watch<TranslationService>().t(granted ? 'granted' : 'missing');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            granted ? Icons.check_circle_outline : Icons.error_outline,
            color: color,
            size: 13,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Info card ─────────────────────────────────────────────────────────────────

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accentIdle, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
