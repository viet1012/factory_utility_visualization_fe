import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../signal_health/controllers/signal_health_matrix_controller.dart';
import '../providers/monthly_summary_store.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';
import 'utility_limits_store.dart';
import '../../shared/motion/motion_controller.dart';

/// Thanh "chu y" cho lanh dao: CHI neu van de, binh thuong thi 1 chip xanh.
///
/// ┌──────────────────┐ ┌───────────────────────────────────────┐ ┌──────────────────┐        ● LIVE 09:26
/// │ 📅 December 2026 │ │ CRITICAL 🌡 FAC B water 37.8 °C  +6.8 │ │ WARNING ⚠ 6 NG › │
/// │ ▬▬▬▬░░░ Day 3/31 │ └───────────────────────────────────────┘ └──────────────────┘
/// └──────────────────┘
///
/// - Moi van de la 1 chip: nhan muc do (CRITICAL / WARNING) + icon loai +
///   doi tuong + SO NOI BAT (dam, mau) + chi tiet phu nho.
/// - Sap xep: critical truoc. Critical co cham nhap nhay.
/// - Ben phai: trang thai du lieu (LIVE + gio cap nhat, hoac "Data delayed").
///
/// So lieu binh thuong (kWh, USD, nhiet do TB...) da co o KPI / ban do nen
/// khong lap lai o day.
class ExecutiveSummaryStrip extends StatelessWidget {
  static const double height = 36;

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
    final ng = context
        .select<
          SignalHealthMatrixController,
          ({bool hasData, int ng, int total})
        >(
          (c) => (
            hasData: c.hasData,
            ng: c.totalNgRegister,
            total: c.totalRegister,
          ),
        );

    final issues = <_Issue>[];

    // ---- Nuoc: fac gan / vuot nguong ----
    UtilityLimitsStore.watchOf(context);
    final water = minuteSeriesByFactory(
      series.minute('KVH')?.water ?? const [],
    );
    for (final f in FactoryId.values) {
      final pts = water[f];
      if (pts == null || pts.isEmpty) continue;
      // Nguong rieng cua fac (BE), khong co -> nguong KVH.
      final limit = UtilityLimits.primary(UtilityKind.water, f.facId)!;
      final now = pts.last.y;
      final diff = now - limit;
      if (now > limit) {
        issues.add(
          _Issue(
            severity: _Severity.critical,
            icon: Icons.thermostat_rounded,
            subject: '${f.label} water',
            value: '${now.toStringAsFixed(1)} °C',
            detail:
                '+${diff.toStringAsFixed(1)} over ${UtilityLimits.text(limit)} °C limit',
          ),
        );
      } else if (now >= limit - UtilityLimits.waterNearBandOf(f.facId)) {
        // Van DUOI nguong nhung da vao vung "gan nguong" (near band cua BE):
        // ghi ro la sap cham nguong, khong phai loi.
        issues.add(
          _Issue(
            severity: _Severity.nearLimit,
            icon: Icons.thermostat_rounded,
            subject: '${f.label} water',
            value: '${now.toStringAsFixed(1)} °C',
            detail:
                '${(-diff).toStringAsFixed(1)} °C to the '
                '${UtilityLimits.text(limit)} °C limit',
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
          severity: _Severity.warning,
          icon: Icons.bolt_rounded,
          subject: 'Electricity',
          value: '+${pct.toStringAsFixed(1)}%',
          detail: 'vs same ${cmp!.days} days last month',
        ),
      );
    }

    // ---- NG register (bam -> ALARMS) ----
    if (ng.hasData && ng.ng > 0) {
      issues.add(
        _Issue(
          severity: _Severity.warning,
          icon: Icons.sensors_off_rounded,
          subject: 'Signal',
          value: '${ng.ng} NG',
          detail: ng.total > 0
              ? 'of ${NumberFormat('#,##0').format(ng.total)} registers'
              : 'registers',
          onTap: onOpenAlarms,
        ),
      );
    }

    // Critical truoc.
    issues.sort((a, b) => a.severity.index.compareTo(b.severity.index));

    // ---- Do moi du lieu ----
    final updated =
        [series.lastFetchedAt, summaries.fetchedAtOf(site, monthKey)]
            .whereType<DateTime>()
            .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final stale =
        updated != null && DateTime.now().difference(updated) > staleAfter;

    return SizedBox(
      height: height,
      child: Row(
        children: [
          _PeriodChip(monthKey: monthKey),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: issues.isEmpty
                    ? const _AllNormalChip(key: ValueKey('ok'))
                    : Row(
                        key: ValueKey(
                          issues.map((i) => '${i.subject}${i.severity}').join(),
                        ),
                        children: [
                          for (var i = 0; i < issues.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Flexible(child: issues[i]),
                          ],
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _FreshnessBadge(updated: updated, stale: stale),
        ],
      ),
    );
  }
}

// ============================================================
// PERIOD
// ============================================================

/// "December 2026" + thanh tien do thang mảnh + "Day 3 / 31".
class _PeriodChip extends StatelessWidget {
  final String monthKey;

  const _PeriodChip({required this.monthKey});

  @override
  Widget build(BuildContext context) {
    final m = monthOfKey(monthKey);
    final days = DateTime(m.year, m.month + 1, 0).day;
    final now = DateTime.now();
    final current = monthKeyOf(now) == monthKey;
    final day = current ? now.day : days;
    final progress = (day / days).clamp(0.0, 1.0);

    return Tooltip(
      message: periodLabel(monthKey),
      child: Container(
        height: ExecutiveSummaryStrip.height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Ucs.surface,
          borderRadius: BorderRadius.circular(Ucs.radiusControl),
          border: Border.all(color: Ucs.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_month_rounded,
              size: 16,
              color: Ucs.muted,
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(m),
                  style: Ucs.t13(w: FontWeight.w600).copyWith(height: 1.1),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 64,
                      height: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: Ucs.border,
                          color: Ucs.text.withValues(alpha: .7),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      current ? 'Day $day / $days' : 'Full month',
                      style: Ucs.t11().copyWith(height: 1),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// ISSUE CHIPS
// ============================================================

enum _Severity {
  critical('CRITICAL', Ucs.limit),
  warning('WARNING', Ucs.warn),

  /// Chua vuot nguong, chi sap cham (vung near band) - nhan ro nghia.
  nearLimit('NEAR LIMIT', Ucs.warn);

  const _Severity(this.label, this.color);

  final String label;
  final Color color;
}

/// Chip van de: [CRITICAL] 🌡 FAC B water  37.8 °C  +6.8 over 31 °C limit ›
class _Issue extends StatelessWidget {
  final _Severity severity;
  final IconData icon;
  final String subject;

  /// So can nhan manh (dam, mau theo muc do).
  final String value;
  final String detail;
  final VoidCallback? onTap;

  const _Issue({
    required this.severity,
    required this.icon,
    required this.subject,
    required this.value,
    required this.detail,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = severity.color;
    final critical = severity == _Severity.critical;

    final chip = Container(
      height: ExecutiveSummaryStrip.height,
      padding: const EdgeInsets.only(left: 4, right: 12),
      decoration: BoxDecoration(
        // Nen nhat cung mau + vien trai dam: nhin la biet muc do.
        gradient: LinearGradient(
          colors: [
            c.withValues(alpha: critical ? .20 : .13),
            c.withValues(alpha: .04),
          ],
        ),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: c.withValues(alpha: critical ? .55 : .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Nhan muc do.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (critical) ...[
                  const _PulseDot(color: Ucs.bg, size: 6),
                  const SizedBox(width: 5),
                ],
                Text(
                  severity.label,
                  style: Ucs.t11(
                    color: Ucs.bg,
                    w: FontWeight.w800,
                  ).copyWith(letterSpacing: .8, height: 1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(icon, size: 17, color: c),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: subject,
                    style: Ucs.t13(color: Ucs.text),
                  ),
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: value,
                    style: Ucs.t15(color: c, w: FontWeight.w700),
                  ),
                  TextSpan(
                    text: '  $detail',
                    style: Ucs.t13(color: Ucs.muted),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: c),
          ],
        ],
      ),
    );

    if (onTap == null) return chip;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: chip),
    );
  }
}

class _AllNormalChip extends StatelessWidget {
  const _AllNormalChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: ExecutiveSummaryStrip.height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Ucs.good.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.good.withValues(alpha: .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_rounded, size: 17, color: Ucs.good),
          const SizedBox(width: 8),
          Text(
            'All utilities normal',
            style: Ucs.t13(color: Ucs.good, w: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// FRESHNESS
// ============================================================

/// Ben phai: "● LIVE · 09:26" (cham xanh nhip) hoac "Data delayed · 09:10".
class _FreshnessBadge extends StatelessWidget {
  final DateTime? updated;
  final bool stale;

  const _FreshnessBadge({required this.updated, required this.stale});

  @override
  Widget build(BuildContext context) {
    final u = updated;
    final time = u == null ? '—' : DateFormat('HH:mm').format(u);
    final color = stale ? Ucs.warn : Ucs.good;

    return Tooltip(
      message: u == null
          ? 'Waiting for data'
          : 'Last data update ${DateFormat('HH:mm:ss').format(u)}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stale)
            Icon(Icons.schedule_rounded, size: 15, color: color)
          else
            _PulseDot(color: color, size: 8),
          const SizedBox(width: 8),
          Text(
            stale ? 'DATA DELAYED' : 'LIVE',
            style: Ucs.t11(
              color: color,
              w: FontWeight.w700,
            ).copyWith(letterSpacing: 1),
          ),
          const SizedBox(width: 6),
          Text(time, style: Ucs.t13(color: Ucs.muted)),
        ],
      ),
    );
  }
}

/// Cham tron nhip (vong toa ra + mo dan) - dau hieu "dang song" / khan cap.
class _PulseDot extends StatefulWidget {
  final Color color;
  final double size;

  const _PulseDot({required this.color, required this.size});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin, AmbientMotion {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    // Motion Reduced: cham tinh (khong nhip).
    bindAmbient(_c, restValue: 1);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: s,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = Curves.easeOut.transform(_c.value);
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                // Vong toa.
                Container(
                  width: s * (1 + t * 1.4),
                  height: s * (1 + t * 1.4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: (1 - t) * .45),
                  ),
                ),
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
