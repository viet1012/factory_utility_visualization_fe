import 'package:flutter/material.dart';

import '../../shared/charts/value_format.dart';
import '../../shared/formatters/period_basis_formatter.dart';
import '../../shared/widgets/period_basis_note.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../electricity/widgets/electricity_style.dart';
import '../electric_report/electric_report_screen.dart';
import '../electricity/widgets/power_usage_header.dart' show SegmentToggle;
import 'controller/electric_consumption_controller.dart';
import 'model/electric_consumption.dart';
import 'widgets/consumption_chart.dart';
import 'widgets/consumption_chart_tile.dart';
import 'widgets/consumption_detail_table.dart';
import 'widgets/fy_monthly_card.dart';

/// MONITORING › Elec. consumption: ban web cua sheet "FY26-Sep + Solar1"
/// (ELECTRIC CONSUMPTION DAILY MONITORING). Moi scope (TTL KVH, Fac A&B,
/// Fac C) mot hang gom chart [MWh] va [K$].
class ElectricConsumptionScreen extends StatelessWidget {
  final ElectricConsumptionController controller;

  const ElectricConsumptionScreen({super.key, required this.controller});

  static const double _gap = 10;

  /// Du rong thi MWh | K$ dat canh nhau nhu Excel.
  static const double _sideBySideBreakpoint = 1200;
  static const double _chartHeight = 320;

  @override
  Widget build(BuildContext context) {
    // Cung font / so tabular voi man Overview.
    return UcsTypography(child: _content());
  }

  Widget _content() {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final data = controller.data;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(controller: controller),
            const SizedBox(height: 6),
            SizedBox(
              height: 3,
              child: ValueListenableBuilder<bool>(
                valueListenable: controller.refreshing,
                builder: (context, refreshing, _) => refreshing && data != null
                    ? const LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor: Colors.transparent,
                        color: ElectricityColors.facB,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            if (data != null && controller.error != null)
              _InlineError(
                message: controller.error!,
                onRetry: controller.retry,
              ),
            const SizedBox(height: 6),
            Expanded(child: _body(data)),
          ],
        );
      },
    );
  }

  Widget _body(ElectricConsumptionResponse? data) {
    // Report: tu tai so lieu cua ky dang chon (dung chung nut ‹ thang ›).
    if (controller.view == ConsumptionView.report) {
      return ElectricReportScreen(
        month: controller.isViewingCurrent ? null : controller.month,
      );
    }
    if (data == null) {
      if (controller.error != null && !controller.loading) {
        return _ErrorView(
          message: controller.error!,
          onRetry: controller.retry,
        );
      }
      return const _Skeleton();
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: controller.loading ? .5 : 1,
      child: IgnorePointer(
        ignoring: controller.loading,
        child: LayoutBuilder(
          builder: (context, box) {
            final sideBySide = box.maxWidth >= _sideBySideBreakpoint;

            if (controller.view == ConsumptionView.charts) {
              return _ChartsGrid(
                data: data,
                box: box,
                showValues: controller.showValues,
                onShowValuesChanged: controller.setShowValues,
              );
            }

            return ListView(
              children: [
                _TariffBar(data: data),
                if (_DataNotes.hasNotes(data)) ...[
                  const SizedBox(height: 6),
                  _DataNotes(data: data),
                ],
                const SizedBox(height: _gap),
                // Bang theo thang ca nam tai chinh (nhu bao cao Electric saving PJ).
                FyMonthlyCard(
                  data: controller.fyMonthly,
                  loading: controller.fyLoading,
                  error: controller.fyError,
                  onRetry: controller.loadFyMonthly,
                ),
                const SizedBox(height: _gap),
                if (data.scopes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(
                      child: Text(
                        'No scopes returned for this bill period',
                        style: TextStyle(color: ConsumptionColors.subtle),
                      ),
                    ),
                  ),
                for (final scope in data.scopes) ...[
                  _ScopeSection(
                    data: data,
                    scope: scope,
                    billDays: data.billPeriod.days,
                    tariffAvailable: data.tariffAvailable,
                    partialDate: data.partialDate,
                    partialUntil: data.partialUntil,
                    sideBySide: sideBySide,
                    chartHeight: _chartHeight,
                    showDetail: controller.showDetail,
                    showValues: controller.showValues,
                    onShowValuesChanged: controller.setShowValues,
                    unitPrices: data.unitPrices,
                    billLabel: data.billPeriod.label.isEmpty
                        ? data.month
                        : data.billPeriod.label,
                  ),
                  const SizedBox(height: _gap),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

// ============================================================
// HEADER
// ============================================================

class _Header extends StatelessWidget {
  final ElectricConsumptionController controller;

  const _Header({required this.controller});

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _subtitle() {
    final data = controller.data;
    if (data == null) return 'F2 · TTL KVH, Fac A&B, Fac C';

    final period = data.billPeriod.label.isEmpty
        ? data.month
        : data.billPeriod.label;
    return 'F2 · Bill period $period · ${_dataUntilText(data)}';
  }

  /// `dataUntil` la moc ket thuc: 00:00 duoc coi la het ngay truoc.
  static String _dataUntilText(ElectricConsumptionResponse data) {
    final until = PlantTime.tryParse(data.dataUntil);
    final from = PlantTime.tryParse(data.billPeriod.from);
    if (until == null) return 'no data yet';
    if (from != null && !until.date.isAfter(from.date) && until.isMidnight) {
      return 'no data yet';
    }
    if (until.isMidnight) {
      final last = until.date.subtract(const Duration(days: 1));
      return 'data through ${PlantTime.formatDate(last)}';
    }
    return 'data until ${PlantTime.formatDate(until.date)} '
        '${PlantTime.formatHour(until.hour)}';
  }

  @override
  Widget build(BuildContext context) {
    final month = controller.month;
    final monthText = '${_months[month.month - 1]} ${month.year}';

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Tieu de bao cao: cung co / dam voi tieu de man Overview. Khong
            // icon dien (tab Electricity ben tren da co).
            Text(
              controller.view == ConsumptionView.report
                  ? 'Electric consumption · Report'
                  : 'Electric consumption · Daily monitoring',
              style: Ucs.t24(),
            ),
            const SizedBox(height: 4),
            // Subtitle giu nguyen + icon ⓘ: ky hoa don khac thang duong lich
            // cua SUMMARY / Solar.
            PeriodBasisNote(
              text: _subtitle(),
              tooltip: PeriodBasisFormatter.billPeriodScreenHint(month),
              style: Ucs.t13(color: Ucs.muted),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentToggle<ConsumptionView>(
              values: ConsumptionView.values,
              selected: controller.view,
              labelOf: (v) => v.label,
              onChanged: controller.setView,
            ),
            const SizedBox(width: 8),
            // Bang chi tiet chi co o Overview.
            if (controller.view == ConsumptionView.overview) ...[
              _DetailToggle(
                selected: controller.showDetail,
                onTap: controller.toggleDetail,
              ),
              const SizedBox(width: 12),
            ] else
              const SizedBox(width: 4),
            // Report luon lay 24 ky cho chart Monthly -> an History.
            if (controller.view != ConsumptionView.report) ...[
              const Text(
                'History',
                style: TextStyle(color: ConsumptionColors.subtle, fontSize: 13),
              ),
              const SizedBox(width: 6),
              SegmentToggle<int>(
                values: ElectricConsumptionController.historyOptions,
                selected: controller.months,
                labelOf: (m) => '${m}M',
                onChanged: controller.setMonths,
              ),
              const SizedBox(width: 12),
            ],
            _MonthNavigator(
              text: monthText,
              onPrev: () => controller.shiftMonth(-1),
              onNext: controller.canGoNext
                  ? () => controller.shiftMonth(1)
                  : null,
            ),
            if (!controller.isViewingCurrent) ...[
              const SizedBox(width: 6),
              TextButton(
                onPressed: controller.goToCurrent,
                child: const Text('Current'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Bat / tat bang chi tiet (nhu bang so duoi chart cua Excel).
class _DetailToggle extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;

  const _DetailToggle({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? Ucs.elec : ConsumptionColors.subtle;
    return Tooltip(
      message: selected ? 'Hide detail tables' : 'Show detail tables',
      child: Material(
        color: selected
            ? Ucs.elec.withValues(alpha: .12)
            : ElectricityColors.track,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected
                ? Ucs.elec.withValues(alpha: .5)
                : ElectricityColors.cardBorder,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.table_chart_outlined, size: 15, color: color),
                const SizedBox(width: 6),
                Text(
                  'Detail',
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthNavigator extends StatelessWidget {
  final String text;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  const _MonthNavigator({
    required this.text,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, VoidCallback? onTap, String tooltip) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        iconSize: 18,
        color: ElectricityColors.text,
        // Nut bi khoa giu mau mo de doc ra la khong bam duoc.
        disabledColor: ElectricityColors.textFaint,
        icon: Icon(icon),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: ElectricityColors.track,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: ElectricityColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(Icons.chevron_left, onPrev, 'Previous bill period'),
          SizedBox(
            width: 76,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ElectricityColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          arrow(Icons.chevron_right, onNext, 'Next bill period'),
        ],
      ),
    );
  }
}

// ============================================================
// TARIFF
// ============================================================

class _TariffBar extends StatelessWidget {
  final ElectricConsumptionResponse data;

  const _TariffBar({required this.data});

  @override
  Widget build(BuildContext context) {
    final prices = data.unitPrices;

    if (!data.tariffAvailable || prices == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ElectricityColors.up.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ElectricityColors.up.withValues(alpha: .4)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: ElectricityColors.up),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tariff (F2_Utility_Cost_Master) not available for this bill '
                'period: time-of-use split and K\$ are hidden, totals only.',
                style: TextStyle(color: ElectricityColors.up, fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: Ucs.card(),
      child: Wrap(
        spacing: 24,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Nhan kieu bao cao: chu hoa nho + ngay hieu luc.
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'UNIT PRICE  \$/kWh',
                  style: Ucs.t11(
                    color: Ucs.muted,
                    w: FontWeight.w600,
                  ).copyWith(letterSpacing: .8),
                ),
                if (PlantTime.tryParse(prices.effectiveFrom) case final from?)
                  TextSpan(
                    text:
                        '   from ${PlantTime.formatDate(from.date)}, ${from.year}',
                    style: Ucs.t13(color: Ucs.muted),
                  ),
              ],
            ),
          ),
          _PriceGroup(
            title: 'Grid',
            normal: prices.gridNormal,
            highPeak: prices.gridHighPeak,
            lowPeak: prices.gridLowPeak,
          ),
          _PriceGroup(
            title: 'Solar',
            normal: prices.solarNormal,
            highPeak: prices.solarHighPeak,
            lowPeak: prices.solarLowPeak,
          ),
        ],
      ),
    );
  }
}

class _PriceGroup extends StatelessWidget {
  final String title;
  final double? normal;
  final double? highPeak;
  final double? lowPeak;

  const _PriceGroup({
    required this.title,
    required this.normal,
    required this.highPeak,
    required this.lowPeak,
  });

  @override
  Widget build(BuildContext context) {
    Widget item(String label, Color color, double? value) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Text('$label ', style: Ucs.t13(color: Ucs.muted)),
          Text(
            formatValue(value, decimals: 4),
            style: Ucs.t13(w: FontWeight.w600),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: Ucs.t13(w: FontWeight.w600)),
        const SizedBox(width: 10),
        item('Normal', ConsumptionColors.normal, normal),
        const SizedBox(width: 12),
        item('High-peak', ConsumptionColors.highPeak, highPeak),
        const SizedBox(width: 12),
        item('Low-peak', ConsumptionColors.lowPeak, lowPeak),
      ],
    );
  }
}

// ============================================================
// SCOPE (TTL KVH / Fac A&B / Fac C)
// ============================================================

/// Che do Charts: chi chart, moi scope mot hang `MWh | K$` nhu vung chart
/// cua Excel. Du cao thi vua khit man hinh; khong du thi cuon (moi o toi
/// thieu [_minTile]). Moi chart co nut ⤢ de xem lon.
class _ChartsGrid extends StatelessWidget {
  final ElectricConsumptionResponse data;
  final BoxConstraints box;
  final bool showValues;
  final ValueChanged<bool> onShowValuesChanged;

  const _ChartsGrid({
    required this.data,
    required this.box,
    required this.showValues,
    required this.onShowValuesChanged,
  });

  static const double _gap = 10;
  static const double _minTile = 260;
  static const double _twoColumnBreakpoint = 1000;

  @override
  Widget build(BuildContext context) {
    final scopes = data.scopes;
    if (scopes.isEmpty) {
      return const Center(
        child: Text(
          'No scopes returned for this bill period',
          style: TextStyle(color: ConsumptionColors.subtle),
        ),
      );
    }

    final twoColumns = box.maxWidth >= _twoColumnBreakpoint;
    final rows = twoColumns ? scopes.length : scopes.length * 2;
    final fit = (box.maxHeight - _gap * (rows - 1)) / rows;
    final tileHeight = fit > _minTile ? fit : _minTile;

    Widget tile(ConsumptionScope scope, ConsumptionUnit unit) => Container(
      height: tileHeight,
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 8),
      decoration: BoxDecoration(
        color: ElectricityColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ElectricityColors.cardBorder),
      ),
      child: ConsumptionChartTile(
        data: data,
        scope: scope,
        unit: unit,
        title: scopeShortName(scope),
        showValues: showValues,
        onShowValuesChanged: onShowValuesChanged,
      ),
    );

    return ListView(
      children: [
        for (final (index, scope) in scopes.indexed) ...[
          if (index > 0) const SizedBox(height: _gap),
          if (twoColumns)
            Row(
              children: [
                Expanded(child: tile(scope, ConsumptionUnit.mwh)),
                const SizedBox(width: _gap),
                Expanded(child: tile(scope, ConsumptionUnit.kusd)),
              ],
            )
          else ...[
            tile(scope, ConsumptionUnit.mwh),
            const SizedBox(height: _gap),
            tile(scope, ConsumptionUnit.kusd),
          ],
        ],
      ],
    );
  }
}

class _ScopeSection extends StatelessWidget {
  final ElectricConsumptionResponse data;
  final ConsumptionScope scope;
  final int billDays;
  final bool tariffAvailable;
  final String? partialDate;
  final String? partialUntil;
  final bool sideBySide;
  final double chartHeight;
  final bool showDetail;
  final bool showValues;
  final ValueChanged<bool> onShowValuesChanged;
  final UnitPrices? unitPrices;
  final String billLabel;

  const _ScopeSection({
    required this.data,
    required this.scope,
    required this.billDays,
    required this.tariffAvailable,
    required this.partialDate,
    required this.partialUntil,
    required this.sideBySide,
    required this.chartHeight,
    required this.showDetail,
    required this.showValues,
    required this.onShowValuesChanged,
    required this.unitPrices,
    required this.billLabel,
  });

  /// Bang so lieu nhu Excel: MWh roi K$, cuon ngang cung nhau.
  Widget _detail() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelTitle(
          title: 'Detail',
          subtitle: 'daily MWh & K\$ by time-of-use band · $billLabel',
        ),
        const SizedBox(height: 8),
        _SyncedDetailTables(
          scope: scope,
          tariffAvailable: tariffAvailable,
          unitPrices: unitPrices,
          billLabel: billLabel,
          partialDate: partialDate,
          minCoveragePct: data.minCoveragePct,
        ),
      ],
    );
  }

  /// `Consumption · MWh  ⤢` + chart; ⤢ mo chart lon.
  Widget _chart(ConsumptionUnit unit) {
    return ConsumptionChartTile(
      data: data,
      scope: scope,
      unit: unit,
      chartHeight: chartHeight,
      showValues: showValues,
      onShowValuesChanged: onShowValuesChanged,
    );
  }

  /// `19 full days + 4 partial (today until 10:00) / 31 days`.
  String _progressText() {
    final full = scope.fullDays(partialDate).length;
    final partialDays = scope.partialDays(partialDate);
    final todayPartial =
        partialUntil != null && partialDays.any((p) => p.key == partialDate);
    final partial = switch (partialDays.length) {
      0 => '',
      1 when todayPartial => ' + today until $partialUntil',
      final n when todayPartial => ' + $n partial (today until $partialUntil)',
      final n => ' + $n partial',
    };
    return '$full full days$partial / $billDays days';
  }

  /// Tooltip cua pill "N meters missing data".
  String _meterIssuesTooltip() {
    String line(MeterIssue m) {
      final parts = [
        m.fac.isEmpty ? m.meter : '${m.meter} (${m.fac})',
        if (m.missingHours != null) '${m.missingHours} h',
        if (formatPlantDateTime(m.lastDataAt) case final last?) 'last $last',
      ];
      return '  ${parts.join(' · ')}';
    }

    final major = scope.majorIssues;
    final minor = scope.minorIssues;
    return [
      if (major.isNotEmpty) ...[
        'MAJOR · whole day without data or ≥ 24 h missing (${major.length}):',
        for (final m in major) line(m),
      ],
      if (major.isNotEmpty && minor.isNotEmpty) '',
      if (minor.isNotEmpty) ...[
        'MINOR · a few hours missing (${minor.length}):',
        for (final m in minor) line(m),
      ],
      '',
      'Totals and averages exclude these hours; affected days are marked '
          'incomplete.',
    ].join('\n');
  }

  int get _majorCount => scope.majorIssues.length;
  int get _minorCount => scope.minorIssues.length;

  /// Ky truoc backend tra 0 (chua co du lieu).
  int get _noDataMonths => scope.monthly.where((p) => p.isNoData).length;

  @override
  Widget build(BuildContext context) {
    final mwh = _chart(ConsumptionUnit.mwh);
    final kusd = _chart(ConsumptionUnit.kusd);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: Ucs.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Tieu de muc bao cao: vach amber + ten scope chu trang (18).
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 4,
                    height: 20,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: ConsumptionColors.titleAccent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(scope.name, style: Ucs.t18()),
                ],
              ),
              _Pill(text: _progressText()),
              // Pill cam chi dem MAJOR; MINOR gop thanh chu mo canh do.
              if (_majorCount > 0)
                _WarnPill(
                  text:
                      '$_majorCount '
                      'meter${_majorCount == 1 ? '' : 's'} '
                      'missing data',
                  tooltip: _meterIssuesTooltip(),
                ),
              if (_minorCount > 0)
                Tooltip(
                  message: _meterIssuesTooltip(),
                  waitDuration: const Duration(milliseconds: 200),
                  child: Text(
                    '${_majorCount > 0 ? '· ' : ''}$_minorCount minor '
                    'gap${_minorCount == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: ConsumptionColors.muted,
                      fontSize: 13,
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.dotted,
                      decorationColor: ConsumptionColors.muted,
                    ),
                  ),
                ),
              if (scope.priceMissing)
                const _WarnPill(
                  text: r'Some hours have no tariff – K$ partial',
                ),
              if (_noDataMonths > 0)
                Text(
                  '$_noDataMonths of ${scope.monthly.length} past periods '
                  'without data (hidden)',
                  style: const TextStyle(
                    color: ConsumptionColors.muted,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _KpiRow(
            scope: scope,
            partialDate: partialDate,
            tariffAvailable: tariffAvailable,
          ),
          const SizedBox(height: 16),
          if (sideBySide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: mwh),
                const SizedBox(width: 20),
                Expanded(child: kusd),
              ],
            )
          else ...[
            mwh,
            const SizedBox(height: 16),
            kusd,
          ],
          if (showDetail) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: ElectricityColors.cardBorder),
            const SizedBox(height: 12),
            _detail(),
          ],
        ],
      ),
    );
  }
}

/// "Consumption · MWh".
class _PanelTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _PanelTitle({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: title, style: Ucs.t15()),
          TextSpan(
            text: '   $subtitle',
            style: Ucs.t13(color: Ucs.muted),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;

  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: ElectricityColors.track,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ElectricityColors.cardBorder),
      ),
      child: Text(
        text,
        style: const TextStyle(color: ConsumptionColors.subtle, fontSize: 11),
      ),
    );
  }
}

/// Pill canh bao (mau cam), co tooltip khi [tooltip] != null.
class _WarnPill extends StatelessWidget {
  final String text;
  final String? tooltip;

  const _WarnPill({required this.text, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: ElectricityColors.up.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ElectricityColors.up.withValues(alpha: .5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 13,
            color: ElectricityColors.up,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(color: ElectricityColors.up, fontSize: 11),
          ),
        ],
      ),
    );

    if (tooltip == null) return pill;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 200),
      child: pill,
    );
  }
}

/// Ghi chu nguon du lieu: lich su tu ngay nao, meter bi loai, nguong ngay du.
class _DataNotes extends StatelessWidget {
  final ElectricConsumptionResponse data;

  const _DataNotes({required this.data});

  static bool hasNotes(ElectricConsumptionResponse data) =>
      data.historyStartDate != null ||
      data.excludedMeters.isNotEmpty ||
      data.minCoveragePct != null;

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const TextStyle _style = TextStyle(
    color: ConsumptionColors.muted,
    fontSize: 11,
  );

  /// Tooltip cua "N meter(s) excluded": meter nao, va luong dien bi loai
  /// theo tung ky (lay tu scope tong KVH) de biet anh huong toi so lieu.
  String _excludedTooltip() {
    final total = data.scopes.firstWhere(
      (s) => s.includesSolar,
      orElse: () => data.scopes.first,
    );

    final perPeriod = <String>[
      for (final p in total.monthly)
        if ((p.excludedMwh ?? 0) > 0)
          '${_monthName(p.key)} ${ConsumptionFormat.fixed(p.excludedMwh, 1)}',
    ];
    var thisPeriod = 0.0;
    for (final p in total.daily) {
      thisPeriod += p.excludedMwh ?? 0;
    }

    return [
      'Left out of every total (unreliable readings):',
      '  ${data.excludedMeters.join(', ')}',
      '',
      'Energy removed by data checks (${scopeShortName(total)}, MWh):',
      if (perPeriod.isNotEmpty) '  ${perPeriod.join('  ·  ')}',
      '  This period: ${thisPeriod > 0 ? ConsumptionFormat.fixed(thisPeriod, 1) : 'none'}',
    ].join('\n');
  }

  static String _monthName(String key) {
    final month = parseBillMonth(key);
    return month == null ? key : _monthNames[month.month - 1];
  }

  @override
  Widget build(BuildContext context) {
    final start = PlantTime.tryParse(data.historyStartDate);
    final notes = [
      if (start != null)
        'History from ${PlantTime.formatDate(start.date)}, ${start.year}',
      if (data.minCoveragePct != null)
        'Full day = coverage ≥ ${formatValue(data.minCoveragePct, decimals: 0)}%',
    ];
    final excluded = data.excludedMeters.length;

    return Row(
      children: [
        const Icon(
          Icons.info_outline,
          size: 14,
          color: ConsumptionColors.muted,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            notes.join('  ·  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style,
          ),
        ),
        // Meter bi loai: chi ghi so luong; re chuot xem meter nao va bi loai
        // bao nhieu MWh moi ky (co y nghia thay vi chi liet ke ma meter).
        if (excluded > 0 && data.scopes.isNotEmpty) ...[
          if (notes.isNotEmpty) const Text('  ·  ', style: _style),
          Tooltip(
            message: _excludedTooltip(),
            waitDuration: const Duration(milliseconds: 200),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$excluded meter${excluded == 1 ? '' : 's'} excluded',
                  style: _style.copyWith(
                    color: ConsumptionColors.subtle,
                    decoration: TextDecoration.underline,
                    decorationStyle: TextDecorationStyle.dotted,
                    decorationColor: ConsumptionColors.muted,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  Icons.help_outline_rounded,
                  size: 13,
                  color: ConsumptionColors.muted,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Hang chi so cua scope: tong ky den nay, trung binh / ngay (so voi ky
/// truoc), chi phi / ngay, ty trong gio cao diem va solar.
class _KpiRow extends StatelessWidget {
  final ConsumptionScope scope;
  final String? partialDate;
  final bool tariffAvailable;

  const _KpiRow({
    required this.scope,
    required this.partialDate,
    required this.tariffAvailable,
  });

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Ky truoc gan nhat co du lieu (de so sanh trung binh / ngay).
  ConsumptionPoint? get _previous {
    for (final p in scope.monthly.reversed) {
      if (p.hasData) return p;
    }
    return null;
  }

  static double? _changePct(double? now, double? before) {
    if (now == null || before == null || before == 0) return null;
    return (now - before) / before * 100;
  }

  static double? _share(double? part, double? whole) {
    if (part == null || whole == null || whole == 0) return null;
    return part / whole * 100;
  }

  /// Trung binh / ngay chi dien luoi, cung tap ngay du nhu "Avg / day".
  double? _gridOnlyAverage() {
    if (scope.hasOfficial) return scope.dailyAverageMwh?.totalElectricity;
    var sum = 0.0;
    var count = 0;
    for (final p in scope.fullDays(partialDate)) {
      final value = p.valuesOf(ConsumptionUnit.mwh)?.totalElectricity;
      if (value == null) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  @override
  Widget build(BuildContext context) {
    final totalMwh = scope.dailyTotalMwh;
    final avgMwh = scope.fullDayAverage(ConsumptionUnit.mwh, partialDate);
    final avgKusd = scope.fullDayAverage(ConsumptionUnit.kusd, partialDate);

    final previous = _previous;
    final prevMonth = parseBillMonth(previous?.key);
    final vsText = prevMonth == null
        ? null
        : 'vs ${_monthNames[prevMonth.month - 1]} avg';
    final prevMwh = scope.headlineOf(previous?.valuesOf(ConsumptionUnit.mwh));
    final prevKusd = scope.headlineOf(previous?.valuesOf(ConsumptionUnit.kusd));

    Widget? delta(double? now, double? before) {
      final pct = _changePct(now, before);
      if (pct == null || vsText == null) return null;
      return ChangeBadge(changePct: pct, suffix: vsText, fontSize: 13);
    }

    final highPeakShare = _share(
      totalMwh?.highPeak,
      totalMwh?.totalElectricity,
    );
    final solarShare = _share(totalMwh?.solar, totalMwh?.total);

    // KVH: so tong gom solar -> ghi ro so chi dien luoi (Total Electricity).
    final solar = scope.includesSolar;
    String mwhText(double? v, int decimals) =>
        '${ConsumptionFormat.fixed(v, decimals)} MWh';
    final totalDecimals = ConsumptionFormat.total(ConsumptionUnit.mwh);
    final valueDecimals = ConsumptionFormat.value(ConsumptionUnit.mwh);

    final totalTooltip = solar
        ? 'Grid + solar energy, period to date\n'
              'Grid only (Total Electricity): '
              '${mwhText(totalMwh?.totalElectricity, totalDecimals)}'
        : null;
    final avgTooltip = solar
        ? 'Average over complete days only, grid + solar\n'
              'Grid only (Total Electricity): '
              '${mwhText(_gridOnlyAverage(), valueDecimals)} / day'
        : 'Average over complete days only';

    // Uoc tinh MWh thieu do meter MAJOR (BE: estimatedMissingMwh).
    final missingMwh = scope.estimatedMissingMwh;
    final majorCount = scope.majorIssues.length;
    final missingNote = missingMwh == null || missingMwh <= 0
        ? null
        : '≈ ${ConsumptionFormat.fixed(missingMwh, missingMwh < 10 ? 1 : 0)} '
              'MWh missing'
              '${majorCount > 0 ? ' ($majorCount meter${majorCount == 1 ? '' : 's'})' : ''}';

    final tiles = <Widget>[
      _KpiTile(
        label: 'Period to date',
        labelSuffix: solar ? 'incl. solar' : null,
        tooltip: totalTooltip,
        value: ConsumptionFormat.fixed(
          scope.headlineOf(totalMwh),
          totalDecimals,
        ),
        unit: 'MWh',
        footer: tariffAvailable
            ? Text(
                '${ConsumptionFormat.fixed(scope.headlineOf(scope.dailyTotalKusd), ConsumptionFormat.total(ConsumptionUnit.kusd))} K\$',
                style: _KpiTile.footerStyle,
              )
            : null,
        note: missingNote,
        noteTooltip: missingNote == null
            ? null
            : 'Estimate of grid energy not recorded because of meters with '
                  'a whole day without data or ≥ 24 h missing: each meter\'s '
                  'average kWh per recorded hour this period × its missing '
                  'hours. Not included in the totals.',
      ),
      _KpiTile(
        label: 'Avg / day',
        labelSuffix: solar ? 'incl. solar' : null,
        tooltip: avgTooltip,
        value: ConsumptionFormat.fixed(avgMwh, valueDecimals),
        unit: 'MWh',
        footer: delta(avgMwh, prevMwh),
      ),
      if (tariffAvailable)
        _KpiTile(
          label: 'Cost / day',
          tooltip: 'Average over complete days only',
          value: ConsumptionFormat.fixed(
            avgKusd,
            ConsumptionFormat.value(ConsumptionUnit.kusd),
          ),
          unit: 'K\$',
          footer: delta(avgKusd, prevKusd),
        ),
      if (tariffAvailable)
        _KpiTile(
          label: 'High-peak share',
          tooltip: 'High-peak energy / grid energy, period to date',
          value: formatValue(highPeakShare, decimals: 0),
          unit: '%',
          footer: const Text('of grid energy', style: _KpiTile.footerStyle),
          share: highPeakShare,
          shareColor: ConsumptionColors.highPeak,
        ),
      if (scope.includesSolar)
        _KpiTile(
          label: 'Solar share',
          tooltip: 'Solar energy / total energy, period to date',
          value: formatValue(solarShare, decimals: 0),
          unit: '%',
          footer: const Text('of total energy', style: _KpiTile.footerStyle),
          share: solarShare,
          shareColor: ConsumptionColors.solar,
        ),
    ];

    // Dan ngang het chieu rong (thay vi don ben trai): du rong thi 1 hang,
    // cac o cao bang nhau; hep thi chia 2–3 cot.
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 10.0;
        if (box.maxWidth >= tiles.length * 190) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, tile) in tiles.indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(child: tile),
                ],
              ],
            ),
          );
        }
        final cols = box.maxWidth >= 600 ? 3 : 2;
        final width = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

/// O KPI gon chieu cao: nhan o tren, gia tri lon va ghi chu / so sanh nam
/// NGANG cung mot dong; o ty trong co them thanh % mong ben duoi.
class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Widget? footer;
  final String? tooltip;

  /// 0–100: ve thanh ty trong (null: khong ve).
  final double? share;
  final Color? shareColor;

  /// Hau to nho, mo sau nhan (vd `incl. solar`).
  final String? labelSuffix;

  /// Dong ghi chu mo duoi gia tri (vd `≈ 12 MWh missing (3 meters)`);
  /// [noteTooltip] duoc noi vao tooltip cua o.
  final String? note;
  final String? noteTooltip;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.unit,
    this.footer,
    this.tooltip,
    this.share,
    this.shareColor,
    this.labelSuffix,
    this.note,
    this.noteTooltip,
  });

  static const TextStyle footerStyle = TextStyle(
    color: Ucs.muted,
    fontSize: 13,
  );

  @override
  Widget build(BuildContext context) {
    final parts = [?tooltip, if (note != null) ?noteTooltip];
    final message = parts.isEmpty ? null : parts.join('\n\n');

    // Giong the KPI Overview: nen toi hon card, nhan chu hoa nho, so lon
    // net mảnh (w500) - doc nhu bang tong hop bao cao.
    final tile = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusCard - 2),
        border: Border.all(color: Ucs.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: label.toUpperCase(),
                    children: [
                      if (labelSuffix != null)
                        TextSpan(
                          text: '  $labelSuffix',
                          style: Ucs.t11(
                            color: Ucs.chartRef,
                          ).copyWith(letterSpacing: 0),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(
                    color: Ucs.muted,
                    w: FontWeight.w600,
                  ).copyWith(letterSpacing: .8),
                ),
              ),
              if (message != null)
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: ConsumptionColors.muted,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: Ucs.t36().copyWith(fontSize: 30, height: 1.05),
                    ),
                    TextSpan(
                      text: '  $unit',
                      style: Ucs.t13(color: Ucs.muted),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
              if (footer != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: footer,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 5),
            Text(
              note!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ConsumptionColors.muted,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (share != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (share! / 100).clamp(0.0, 1.0),
                minHeight: 6,
                color: shareColor ?? ConsumptionColors.titleAccent,
                backgroundColor: Ucs.border,
              ),
            ),
          ],
        ],
      ),
    );

    return message == null
        ? tile
        : Tooltip(
            message: message,
            waitDuration: const Duration(milliseconds: 300),
            child: tile,
          );
  }
}

// ============================================================
// STATES
// ============================================================

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: const [
        SkeletonBox(height: 36),
        SizedBox(height: 10),
        SkeletonBox(height: 340),
        SizedBox(height: 10),
        SkeletonBox(height: 340),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline,
            color: ElectricityColors.up,
            size: 32,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ElectricityColors.text, fontSize: 13),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: ElectricityColors.up,
            size: 16,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: ElectricityColors.up, fontSize: 13),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Bang MWh + K$ chung mot nhom cuon ngang; chi bang tren co `[Today] < >`.
class _SyncedDetailTables extends StatefulWidget {
  final ConsumptionScope scope;
  final bool tariffAvailable;
  final UnitPrices? unitPrices;
  final String billLabel;
  final String? partialDate;
  final double? minCoveragePct;

  const _SyncedDetailTables({
    required this.scope,
    required this.tariffAvailable,
    required this.unitPrices,
    required this.billLabel,
    required this.partialDate,
    required this.minCoveragePct,
  });

  @override
  State<_SyncedDetailTables> createState() => _SyncedDetailTablesState();
}

class _SyncedDetailTablesState extends State<_SyncedDetailTables> {
  final ScrollSyncGroup _group = ScrollSyncGroup();

  Widget _table(ConsumptionUnit unit, {required bool navigation}) =>
      ConsumptionDetailTable(
        scope: widget.scope,
        unit: unit,
        tariffAvailable: widget.tariffAvailable,
        unitPrices: widget.unitPrices,
        billLabel: widget.billLabel,
        partialDate: widget.partialDate,
        minCoveragePct: widget.minCoveragePct,
        scrollGroup: _group,
        showNavigation: navigation,
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _table(ConsumptionUnit.mwh, navigation: true),
        const SizedBox(height: 14),
        _table(ConsumptionUnit.kusd, navigation: false),
      ],
    );
  }
}
