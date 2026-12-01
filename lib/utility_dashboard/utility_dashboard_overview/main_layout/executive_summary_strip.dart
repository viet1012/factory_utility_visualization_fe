import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../signal_health/controllers/signal_health_matrix_controller.dart';
import '../providers/monthly_summary_store.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';

/// Dong "chu y" cho lanh dao: CHI neu van de, binh thuong thi im lang.
///
/// 📅 December 2026 · day 1 of 31 │ ● FAC A water 29.7 °C — near 31 °C limit
///                                 ● 7 NG registers ›            (data delayed)
///
/// So lieu binh thuong (kWh, USD, nhiet do TB...) da co o KPI / ban do nen
/// khong lap lai o day.
class ExecutiveSummaryStrip extends StatelessWidget {
  static const double height = 28;

  /// Dien tang hon muc nay so voi cung ky thang truoc -> canh bao.
  static const double elecRiseAlertPercent = 10;

  /// Du lieu cu hon muc nay -> "Data delayed".
  static const Duration staleAfter = Duration(minutes: 10);

  final String site;
  final String monthKey;
  final VoidCallback onOpenAlarms;

  const ExecutiveSummaryStrip({
    super.key,
    required this.site,
    required this.monthKey,
    required this.onOpenAlarms,
  });

  @override
  Widget build(BuildContext context) {
    final summaries = context.watch<MonthlySummaryStore>();
    final series = context.watch<OverviewSeriesStore>();
    final ng = context.select<SignalHealthMatrixController, ({bool hasData, int ng, int total})>(
      (c) => (hasData: c.hasData, ng: c.totalNgRegister, total: c.totalRegister),
    );

    final issues = <_Issue>[];

    // ---- Nuoc: fac gan / vuot nguong ----
    final water = minuteSeriesByFactory(series.minute('KVH')?.water ?? const []);
    const limit = UtilityLimits.waterTemp;
    for (final f in FactoryId.values) {
      final pts = water[f];
      if (pts == null || pts.isEmpty) continue;
      final now = pts.last.y;
      if (now > limit) {
        issues.add(
          _Issue(
            color: Ucs.limit,
            text: '${f.label} water ${now.toStringAsFixed(1)} °C — over ${limit.toStringAsFixed(0)} °C limit',
          ),
        );
      } else if (now >= limit - UtilityLimits.waterNearBand) {
        issues.add(
          _Issue(
            color: Ucs.warn,
            text: '${f.label} water ${now.toStringAsFixed(1)} °C — near ${limit.toStringAsFixed(0)} °C limit',
          ),
        );
      }
    }

    // ---- Dien: tang manh so voi cung ky ----
    final cmp = sameDaysComparison(
      current: dailyGridValues(series.daily(site, monthKey)),
      previous: dailyGridValues(series.daily(site, prevMonthKey(monthKey))),
      month: monthKey,
      sum: true,
    );
    final pct = cmp?.percent;
    if (pct != null && pct >= elecRiseAlertPercent) {
      issues.add(
        _Issue(
          color: Ucs.warn,
          text: 'Electricity +${pct.toStringAsFixed(1)}% vs same ${cmp!.days} days last month',
        ),
      );
    }

    // ---- NG register (bam -> ALARMS) ----
    if (ng.hasData && ng.ng > 0) {
      issues.add(
        _Issue(
          color: Ucs.warn,
          text: '${ng.ng} NG register${ng.ng == 1 ? '' : 's'}'
              '${ng.total > 0 ? ' of ${NumberFormat('#,##0').format(ng.total)}' : ''}',
          onTap: onOpenAlarms,
        ),
      );
    }

    // ---- Do moi du lieu: chi hien khi tre ----
    final updated = [
      series.lastFetchedAt,
      summaries.fetchedAtOf(site, monthKey),
    ].whereType<DateTime>().fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final stale = updated != null && DateTime.now().difference(updated) > staleAfter;

    return SizedBox(
      height: height,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined, size: 14, color: Ucs.text),
          const SizedBox(width: 8),
          Text(periodLabel(monthKey), style: Ucs.t13(w: FontWeight.w600)),
          Container(
            width: 1,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            color: Ucs.border,
          ),
          Expanded(
            child: issues.isEmpty
                ? const _Issue(color: Ucs.good, text: 'All utilities normal')
                : Row(
                    children: [
                      for (var i = 0; i < issues.length; i++) ...[
                        if (i > 0) const SizedBox(width: 24),
                        Flexible(child: issues[i]),
                      ],
                    ],
                  ),
          ),
          if (stale) ...[
            const SizedBox(width: 16),
            Text(
              'Data delayed · last update ${DateFormat('HH:mm').format(updated)}',
              style: Ucs.t13(color: Ucs.warn),
            ),
          ],
        ],
      ),
    );
  }
}

class _Issue extends StatelessWidget {
  final Color color;
  final String text;
  final VoidCallback? onTap;

  const _Issue({required this.color, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(),
          ),
        ),
        if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 16, color: Ucs.muted),
      ],
    );

    if (onTap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: row),
    );
  }
}
