import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/focus_notifier.dart';
import '../domain/protection_notifier.dart';
import '../services/translation_service.dart';
import '../theme.dart';

/// Stats screen — Phase 3: full local statistics.
/// Shows today's summary, weekly bar chart, and resisted sessions.
/// No external chart library needed; bars drawn with CustomPaint.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<ProtectionNotifier>();
    final focus = context.watch<FocusNotifier>();
    final tr = context.watch<TranslationService>();
    final snap = notifier.snap;
    final settings = notifier.settings;
    final weeklyLog = notifier.getWeeklyLog();
    final remaining = (settings.dailySessionLimit - snap.sessionsToday).clamp(
      0,
      99,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          tr.t('statistics_title'),
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // ── Today ──────────────────────────────────────────────────────────
          _SectionLabel(text: tr.t('today')),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BigStat(
                  icon: Icons.timer_outlined,
                  color: AppColors.accentDistracting,
                  label: tr.t('distraction'),
                  value: _fmtDuration(context, snap.totalDistractionSecondsToday),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BigStat(
                  icon: Icons.repeat_outlined,
                  color: AppColors.accentIdle,
                  label: tr.t('sessions'),
                  value: '${snap.sessionsToday}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BigStat(
                  icon: Icons.hourglass_bottom_outlined,
                  color: AppColors.textSecondary,
                  label: tr.t('remaining'),
                  value: '$remaining',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BigStat(
                  icon: Icons.self_improvement_outlined,
                  color: AppColors.accentCooldown,
                  label: tr.t('resisted'),
                  value: '${snap.resistedToday}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BigStat(
                  icon: Icons.timer_outlined,
                  color: AppColors.accentCooldown,
                  label: tr.t('focus_done'),
                  value: '${focus.completedToday}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BigStat(
                  icon: Icons.pending_actions_outlined,
                  color: AppColors.textSecondary,
                  label: tr.t('focus_preset'),
                  value: '${focus.durationMinutes}m',
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // ── Weekly chart ───────────────────────────────────────────────────
          _SectionLabel(text: tr.t('this_week_distraction_time')),
          const SizedBox(height: 16),
          weeklyLog.isEmpty ? _EmptyChart() : _WeeklyBarChart(log: weeklyLog),

          const SizedBox(height: 32),

          // ── Weekly summary table ───────────────────────────────────────────
          if (weeklyLog.isNotEmpty) ...[
            _SectionLabel(text: tr.t('daily_breakdown')),
            const SizedBox(height: 12),
            ...weeklyLog.reversed.map((day) => _DayRow(day: day)),
          ],
        ],
      ),
    );
  }

  static String _fmtDuration(BuildContext context, int s) {
    return context.read<TranslationService>().formatDurationCompact(s);
  }
}

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      color: AppColors.textSecondary,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.2,
    ),
  );
}

// ── Big stat card ─────────────────────────────────────────────────────────────

class _BigStat extends StatelessWidget {
  const _BigStat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ── Weekly bar chart ──────────────────────────────────────────────────────────

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({required this.log});
  final List<Map<String, dynamic>> log;

  @override
  Widget build(BuildContext context) {
    final maxSeconds = log
        .map((e) => (e['distractionSeconds'] as int? ?? 0))
        .fold(0, (a, b) => a > b ? a : b);

    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: log.map((day) {
                final secs = (day['distractionSeconds'] as int? ?? 0);
                final fraction = maxSeconds > 0 ? secs / maxSeconds : 0.0;
                final label = _shortDate(context, day['date'] as String? ?? '');
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (secs > 0)
                          Text(
                            _fmt(context, secs),
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 9,
                            ),
                          ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          height: (fraction * 72).clamp(4, 72),
                          decoration: BoxDecoration(
                            color: AppColors.accentDistracting.withAlpha(
                              fraction > 0 ? 200 : 50,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  String _shortDate(BuildContext context, String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    try {
      final dt = DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
      return context.read<TranslationService>().weekdayShort(dt.weekday);
    } catch (_) {
      return parts[2];
    }
  }

  String _fmt(BuildContext context, int s) {
    return context.read<TranslationService>().formatDurationCompact(s);
  }
}

// ── Empty chart placeholder ───────────────────────────────────────────────────

class _EmptyChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Text(
          context.watch<TranslationService>().t('empty_chart_message'),
          style: TextStyle(
            color: AppColors.textSecondary.withAlpha(150),
            fontSize: 12,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

// ── Day row ───────────────────────────────────────────────────────────────────

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});
  final Map<String, dynamic> day;

  @override
  Widget build(BuildContext context) {
    final secs = day['distractionSeconds'] as int? ?? 0;
    final sessions = day['sessions'] as int? ?? 0;
    final resisted = day['resisted'] as int? ?? 0;
    final date = day['date'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              _fmtDate(context, date),
              style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
            ),
          ),
          _MiniStat(label: _fmtDuration(context, secs), icon: Icons.timer_outlined),
          const SizedBox(width: 12),
          _MiniStat(
            label: '$sessions ${context.watch<TranslationService>().sessionWord(sessions)}',
            icon: Icons.repeat_outlined,
          ),
          const SizedBox(width: 12),
          _MiniStat(
            label: context.watch<TranslationService>().t('resisted_count', {'count': resisted}),
            icon: Icons.self_improvement_outlined,
          ),
        ],
      ),
    );
  }

  String _fmtDate(BuildContext context, String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    final m = int.tryParse(parts[1]) ?? 0;
    return '${context.read<TranslationService>().monthShort(m)} ${parts[2]}';
  }

  String _fmtDuration(BuildContext context, int s) {
    return context.read<TranslationService>().formatDurationCompact(s);
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}
