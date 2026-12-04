import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/protection_notifier.dart';
import '../services/platform_service.dart';
import '../services/translation_service.dart';
import '../theme.dart';

/// Protected Apps screen: select and toggle protected apps (PRD FR-01).
/// Queries real installed applications from Android via PlatformService,
/// with fallback presets for testing/development.
class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key});

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> {
  List<AppInfo> _installedApps = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchInstalledApps();
  }

  Future<void> _fetchInstalledApps() async {
    setState(() => _loading = true);
    final apps = await PlatformService.getInstalledApps();
    if (mounted) {
      setState(() {
        _installedApps = apps;
        _loading = false;
      });
    }
  }

  void _showAddAppDialog(BuildContext context) async {
    final controller = TextEditingController();
    final tr = context.read<TranslationService>();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          tr.t('add_protected_app'),
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: tr.t('app_name_hint'),
            hintStyle: TextStyle(color: AppColors.textSecondary.withAlpha(150)),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: AppColors.textSecondary.withAlpha(100),
              ),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.accentIdle),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              tr.t('cancel'),
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentIdle,
            ),
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                context.read<ProtectionNotifier>().setAppProtected(name, true);
              }
              Navigator.pop(ctx);
            },
            child: Text(tr.t('add'), style: TextStyle(color: AppColors.background)),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<ProtectionNotifier>();
    final tr = context.watch<TranslationService>();
    final protectedApps = notifier.protectedApps;

    // Show installed apps, but also keep manually-added protected entries visible
    // when they are not represented by the installed apps list. Without this,
    // a custom distraction app can be added but not toggled off later.
    final List<({String title, String subtitle, String key})> items;
    if (_installedApps.isNotEmpty) {
      final installedItems = _installedApps.map((a) {
        return (title: a.appName, subtitle: a.packageName, key: a.packageName);
      }).toList();
      final manualOnlyItems = protectedApps
          .where(
            (name) => !_installedApps.any(
              (a) =>
                  notifier.refersToSameApp(name, a.packageName) ||
                  notifier.refersToSameApp(name, a.appName),
            ),
          )
          .map((name) {
            return (title: name, subtitle: tr.t('manually_added'), key: name);
          });
      items = [...installedItems, ...manualOnlyItems];
    } else {
      items = protectedApps.map((name) {
        return (title: name, subtitle: tr.t('manually_added'), key: name);
      }).toList();
    }
    final bool isEmpty = items.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          tr.t('protected_apps_title'),
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: tr.t('refresh_installed_apps'),
            onPressed: _fetchInstalledApps,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: tr.t('add_custom_app'),
            onPressed: () => _showAddAppDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              tr.t('apps_description'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accentIdle,
                    ),
                  )
                : isEmpty
                ? _EmptyState(onRetry: _fetchInstalledApps)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      // Match either package name or display name in protected set
                      final isProtected =
                          notifier.isAppProtected(item.key) ||
                          notifier.isAppProtected(item.title);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: SwitchListTile(
                            title: Text(
                              item.title,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              item.subtitle,
                              style: TextStyle(
                                color: AppColors.textSecondary.withAlpha(180),
                                fontSize: 12,
                              ),
                            ),
                            value: isProtected,
                            activeThumbColor: AppColors.accentIdle,
                            inactiveTrackColor: AppColors.surface,
                            onChanged: (value) {
                              // Use the switch's intended next value instead of
                              // a blind toggle so an already-protected app can
                              // always be returned to a normal app reliably.
                              notifier.setAppProtected(
                                item.key,
                                value,
                                displayName: item.title,
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              tr.t('apps_currently_protected', {'count': protectedApps.length}),
              style: TextStyle(
                color: AppColors.textSecondary.withAlpha(150),
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationService>();
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apps_outlined,
              size: 56,
              color: AppColors.textSecondary.withAlpha(100),
            ),
            const SizedBox(height: 20),
            Text(
              tr.t('no_apps_found'),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr.t('no_apps_found_message'),
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentIdle,
                side: BorderSide(color: AppColors.accentIdle.withAlpha(100)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(tr.t('retry')),
            ),
          ],
        ),
      ),
    );
  }
}
