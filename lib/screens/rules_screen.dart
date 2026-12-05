import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../domain/focus_notifier.dart';
import '../domain/protection_notifier.dart';
import '../domain/protection_state.dart';
import '../services/advanced_features_service.dart';
import '../services/backup_service.dart';
import '../services/translation_service.dart';
import '../theme.dart';

/// Rules screen: configure trigger, daily limit, cooldown, language, and advanced features.
/// PRD FR-02, FR-03; ROADMAP Phase 1, Phase 5 (Community/i18n), Phase 6 (Advanced Features).
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  late ProtectionSettings _draft;
  bool _draftInitialized = false;

  @override
  void initState() {
    super.initState();
    _draft = const ProtectionSettings();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_draftInitialized) {
      _draft = context.read<ProtectionNotifier>().settings;
      _draftInitialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationService>();
    final advanced = context.watch<AdvancedFeaturesService>();
    final socialMinutes = (advanced.categoryRules['Social'] ?? 0) ~/ 60;
    final gamesMinutes = (advanced.categoryRules['Games'] ?? 0) ~/ 60;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          tr.t('rules'),
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: advanced.categoryRules.entries.map((entry) {
              final selected = advanced.activeCategory == entry.key;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Center(
                      child: Text(
                        _categoryLabel(context, entry.key),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    selected: selected,
                    selectedColor: AppColors.accentIdle,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected
                          ? AppColors.background
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    showCheckmark: false,
                    onSelected: (_) async {
                      final protection = context.read<ProtectionNotifier>();
                      await advanced.selectCategory(entry.key);
                      final updated = _draft.copyWith(triggerSeconds: entry.value);
                      protection.updateSettings(updated);
                      if (mounted) {
                        setState(() => _draft = updated);
                      }
                    },
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          _RuleSlider(
            label: tr.t('trigger_duration'),
            sublabel: _fmtMinutes(_draft.triggerSeconds),
            value: _draft.triggerSeconds.toDouble(),
            min: 60,
            max: 60 * 60,
            divisions: 59,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(triggerSeconds: v.round()),
            ),
          ),
          const SizedBox(height: 24),
          _RuleSlider(
            label: tr.t('daily_limit'),
            sublabel: '${_draft.dailySessionLimit} ${tr.sessionWord(_draft.dailySessionLimit)}',
            value: _draft.dailySessionLimit.toDouble(),
            min: 1,
            max: 20,
            divisions: 19,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(dailySessionLimit: v.round()),
            ),
          ),
          const SizedBox(height: 24),
          _RuleSlider(
            label: tr.t('cooldown_duration'),
            sublabel: _fmtMinutes(_draft.cooldownSeconds),
            value: _draft.cooldownSeconds.toDouble(),
            min: 60,
            max: 60 * 60,
            divisions: 59,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(cooldownSeconds: v.round()),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentIdle,
              foregroundColor: AppColors.background,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              context.read<ProtectionNotifier>().updateSettings(_draft);
              advanced.setCategoryLimit(
                advanced.activeCategory,
                _draft.triggerSeconds,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(tr.t('rules_saved')),
                  backgroundColor: AppColors.surface,
                ),
              );
            },
            child: Text(
              tr.t('save_rules'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),

          const SizedBox(height: 36),
          Text(
            tr.t('preferences_advanced'),
            style: TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),

          // ── Language Selector (Phase 5) ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.language, size: 20, color: AppColors.accentIdle),
                    const SizedBox(width: 12),
                    Text(
                      tr.t('language'),
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                DropdownButton<String>(
                  value: tr.locale,
                  dropdownColor: AppColors.surface,
                  underline: const SizedBox.shrink(),
                  icon: Icon(
                    Icons.arrow_drop_down,
                    color: AppColors.textSecondary,
                  ),
                  style: TextStyle(
                    color: AppColors.accentIdle,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    DropdownMenuItem(value: 'en', child: Text(tr.t('english'))),
                    DropdownMenuItem(
                      value: 'id',
                      child: Text(tr.t('indonesian')),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) tr.setLocale(val);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Encrypted Backup & Restore (Phase 6) ──
          _SettingsTile(
            icon: Icons.security,
            title: tr.t('backup_restore_title'),
            subtitle: tr.t('backup_restore_subtitle'),
            onTap: () => _showBackupDialog(context),
          ),

          const SizedBox(height: 12),

          // ── Website Blocking (Phase 6) ──
          _SettingsTile(
            icon: Icons.block,
            title: tr.t('website_blocking'),
            subtitle: tr.t('website_blocking_subtitle', {'count': advanced.blockedWebsites.length}),
            onTap: () => _showWebsiteBlockingDialog(context, advanced),
          ),

          const SizedBox(height: 12),

          // ── Category Rules (Phase 6) ──
          _SettingsTile(
            icon: Icons.category_outlined,
            title: tr.t('category_rules'),
            subtitle: tr.t('category_rules_subtitle', {'social': socialMinutes, 'games': gamesMinutes}),
            onTap: () => _showCategoryDialog(context, advanced),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _showBackupDialog(BuildContext context) async {
    final passCtrl = TextEditingController();
    final tr = context.read<TranslationService>();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          tr.t('encrypted_backup'),
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr.t('backup_description'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passCtrl,
              obscureText: true,
              style: TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: tr.t('passphrase'),
                labelStyle: TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              tr.t('cancel'),
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () async {
              if (passCtrl.text.trim().isEmpty) return;
              final backup = await BackupService.createEncryptedBackup(
                passCtrl.text.trim(),
              );
              await Clipboard.setData(ClipboardData(text: backup));
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      tr.t('backup_copied'),
                    ),
                    backgroundColor: AppColors.surface,
                  ),
                );
              }
            },
            child: Text(
              tr.t('export'),
              style: TextStyle(color: AppColors.accentIdle),
            ),
          ),
          TextButton(
            onPressed: () async {
              if (passCtrl.text.trim().isEmpty) return;
              final protection = context.read<ProtectionNotifier>();
              final focus = context.read<FocusNotifier>();
              final translation = context.read<TranslationService>();
              final advanced = context.read<AdvancedFeaturesService>();

              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text == null) return;
              final ok = await BackupService.restoreFromBackup(
                data!.text!,
                passCtrl.text.trim(),
              );
              if (ok) {
                await protection.reloadAllFromStorage();
                await focus.reloadFromStorage();
                await translation.reloadFromStorage();
                await advanced.reloadFromStorage();
                if (mounted) {
                  _draft = protection.settings;
                }
              }
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? tr.t('backup_restored')
                          : tr.t('backup_restore_failed'),
                    ),
                    backgroundColor: AppColors.surface,
                  ),
                );
              }
            },
            child: Text(
              tr.t('restore_from_clipboard'),
              style: TextStyle(color: AppColors.accentDistracting),
            ),
          ),
        ],
      ),
    );
    passCtrl.dispose();
  }

  void _showWebsiteBlockingDialog(
    BuildContext context,
    AdvancedFeaturesService service,
  ) async {
    final tr = context.read<TranslationService>();
    final siteCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            tr.t('blocked_websites'),
            style: TextStyle(color: AppColors.textPrimary),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: siteCtrl,
                        style: TextStyle(color: AppColors.textPrimary),
                        decoration: InputDecoration(
                          hintText: tr.t('website_hint'),
                          hintStyle: TextStyle(
                            color: AppColors.textSecondary.withAlpha(120),
                          ),
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.add_circle, color: AppColors.accentIdle),
                      onPressed: () async {
                        if (siteCtrl.text.trim().isNotEmpty) {
                          await service.addBlockedWebsite(siteCtrl.text.trim());
                          siteCtrl.clear();
                          setDlgState(() {});
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 160,
                  child: ListView.builder(
                    itemCount: service.blockedWebsites.length,
                    itemBuilder: (_, i) {
                      final domain = service.blockedWebsites[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          domain,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                        trailing: IconButton(
                          icon: Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.accentDistracting,
                          ),
                          onPressed: () async {
                            await service.removeBlockedWebsite(domain);
                            setDlgState(() {});
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                tr.t('close'),
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
    siteCtrl.dispose();
  }

  void _showCategoryDialog(
    BuildContext context,
    AdvancedFeaturesService service,
  ) {
    final tr = context.read<TranslationService>();
    final protection = context.read<ProtectionNotifier>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          tr.t('per_category_rules'),
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: service.categoryRules.entries.map((entry) {
            final isSelected = service.activeCategory == entry.key;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isSelected
                    ? AppColors.accentIdle
                    : AppColors.textSecondary,
              ),
              title: Text(
                _categoryLabel(context, entry.key),
                style: TextStyle(
                  color: isSelected
                      ? AppColors.accentIdle
                      : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              trailing: Text(
                '${entry.value ~/ 60} m',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              onTap: () async {
                await service.selectCategory(entry.key);
                final updated = _draft.copyWith(triggerSeconds: entry.value);
                protection.updateSettings(updated);
                if (mounted) {
                  setState(() => _draft = updated);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              tr.t('close'),
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtMinutes(int seconds) {
    return context.read<TranslationService>().formatMinutesLabel(seconds);
  }

  String _categoryLabel(BuildContext context, String key) {
    final tr = context.read<TranslationService>();
    switch (key) {
      case 'Social':
        return tr.t('category_social');
      case 'Entertainment':
        return tr.t('category_entertainment');
      case 'Games':
        return tr.t('category_games');
      default:
        return key;
    }
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.accentIdle),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _RuleSlider extends StatelessWidget {
  const _RuleSlider({
    required this.label,
    required this.sublabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String sublabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              Text(
                sublabel,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.accentIdle,
              thumbColor: AppColors.accentIdle,
              inactiveTrackColor: AppColors.accentIdle.withAlpha(40),
              overlayColor: AppColors.accentIdle.withAlpha(30),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
