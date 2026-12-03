import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import 'controller/power_usage_controller.dart';
import 'model/power_usage.dart';
import 'widgets/electricity_style.dart';
import 'widgets/factory_cards.dart';
import 'widgets/power_kpi_strip.dart';
import 'widgets/power_usage_header.dart';
import 'widgets/purpose_table_card.dart';
import 'widgets/supply_mix_card.dart';
import 'widgets/top_meters_card.dart';

/// MONITORING › Electricity (Live), bo cuc kieu bao cao Overview:
///
/// ```
/// ⚡ Power usage  ● LIVE                               [Day|Week|Month]
/// [ Energy ] [ Cost ] [ Month forecast ] [ Solar coverage ]
/// [ Change by purpose (bang chinh)        ] [ By factory       ]
/// [                                       ] [ Period vs period ]
/// [ Energy supply mix                                          ]
/// ```
class ElectricityScreen extends StatelessWidget {
  final PowerUsageController controller;
  final OpenMeterCallback? onOpenMeter;

  const ElectricityScreen({
    super.key,
    required this.controller,
    this.onOpenMeter,
  });

  static const double _gap = Ucs.gap;
  static const double _wideBreakpoint = 900;

  /// Duoi muc nay bo cuc 1 trang qua chat -> giu chieu cao nay va cuon.
  static const double _minFitHeight = 600;

  @override
  Widget build(BuildContext context) {
    // Cung font / so tabular voi man Overview.
    return UcsTypography(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final data = controller.data;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PowerUsageHeader(controller: controller),
              const SizedBox(height: 6),
              // Thanh tai mong (2px) khi dang lam moi: giu data cu, khong nhay.
              SizedBox(
                height: 2,
                child: controller.loading && data != null
                    ? const LinearProgressIndicator(
                        minHeight: 2,
                        backgroundColor: Colors.transparent,
                        color: Ucs.elec,
                      )
                    : null,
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
      ),
    );
  }

  Widget _body(PowerUsageResponse? data) {
    if (data == null) {
      if (controller.error != null && !controller.loading) {
        return _ErrorView(
          message: controller.error!,
          onRetry: controller.retry,
        );
      }
      return LayoutBuilder(
        builder: (context, box) {
          const skeleton = UcsShimmer(child: _Skeleton());
          if (box.maxHeight >= _minFitHeight) return skeleton;
          return const SingleChildScrollView(
            physics: NeverScrollableScrollPhysics(),
            child: SizedBox(height: _minFitHeight, child: skeleton),
          );
        },
      );
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: controller.loading ? .6 : 1,
      child: IgnorePointer(
        ignoring: controller.loading,
        child: LayoutBuilder(
          builder: (context, box) {
            // Man hep (tablet doc...): xep chong va cuon nhu cu.
            if (box.maxWidth < _wideBreakpoint) return _stacked(data);

            // Man desktop / TV: tat ca nam gon trong 1 trang, khong cuon.
            // Man qua thap thi giu chieu cao toi thieu va cuon (khong tran).
            final fit = _fitPage(data);
            if (box.maxHeight >= _minFitHeight) return fit;
            return SingleChildScrollView(
              child: SizedBox(height: _minFitHeight, child: fit),
            );
          },
        ),
      ),
    );
  }

  /// ```
  /// [ Energy ] [ Cost ] [ Forecast ] [ Solar ]          <- co dinh
  /// [ Change by purpose (lap day)  ] [ By factory       ]
  /// [                              ] [ Period vs period ] <- lap day
  /// [ Energy supply mix            ] [                  ]
  /// ```
  Widget _fitPage(PowerUsageResponse data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PowerKpiStrip(data: data),
        const SizedBox(height: _gap),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 66,
                // Bang purpose cao theo noi dung (toi da 62% cot, mo chi tiet
                // thi tu cuon); cho du con lai danh cho Top meters -> khong
                // con khoang trong do dong bi gian ra.
                child: CustomMultiChildLayout(
                  delegate: _LeftColumnLayout(gap: _gap),
                  children: [
                    LayoutId(
                      id: _LeftSlot.purpose,
                      child: PurposeTableCard(
                        data: data,
                        period: controller.period,
                        onOpenMeter: onOpenMeter,
                        expand: true,
                      ),
                    ),
                    LayoutId(
                      id: _LeftSlot.supply,
                      child: SupplyMixCard(data: data),
                    ),
                    LayoutId(
                      id: _LeftSlot.top,
                      // Delegate cho cao 0 khi khong du cho -> khong ve gi.
                      child: LayoutBuilder(
                        builder: (context, box) =>
                            box.maxHeight < TopMetersCard.minUsefulHeight
                            ? const SizedBox.shrink()
                            : TopMetersCard(
                                data: data,
                                expand: true,
                                onOpenMeter: onOpenMeter,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: _gap),
              Expanded(
                flex: 34,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FactoryDonutCard(data: data),
                    const SizedBox(height: _gap),
                    Expanded(
                      child: PeriodCompareCard(data: data, expand: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stacked(PowerUsageResponse data) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PowerKpiStrip(data: data),
          const SizedBox(height: _gap),
          PurposeTableCard(
            data: data,
            period: controller.period,
            onOpenMeter: onOpenMeter,
          ),
          const SizedBox(height: _gap),
          FactoryDonutCard(data: data),
          const SizedBox(height: _gap),
          PeriodCompareCard(data: data),
          const SizedBox(height: _gap),
          SupplyMixCard(data: data),
          const SizedBox(height: _gap),
          TopMetersCard(data: data, onOpenMeter: onOpenMeter),
          const SizedBox(height: _gap),
        ],
      ),
    );
  }
}

// ============================================================
// LEFT COLUMN LAYOUT
// ============================================================

enum _LeftSlot { purpose, supply, top }

/// Cot trai bo cuc 1 trang, tu tren xuong:
/// 1. Supply mix: do truoc (cao theo noi dung, dat duoi bang purpose).
/// 2. Bang purpose: cao theo noi dung, toi da phan con lai (tru supply) va
///    toi da [purposeShare] cot khi con cho cho Top meters; mo chi tiet
///    dai thi bang tu cuon ben trong.
/// 3. Top meters: lap day phan con lai; thap hon minUsefulHeight thi an.
/// -> khong tran o man thap, khong con khoang trong o man cao.
class _LeftColumnLayout extends MultiChildLayoutDelegate {
  final double gap;

  _LeftColumnLayout({required this.gap});

  static const double purposeShare = .62;

  @override
  void performLayout(Size size) {
    final w = size.width;
    final h = size.height;

    final supply = layoutChild(_LeftSlot.supply, BoxConstraints.tightFor(width: w));

    // Cho toi da cho bang purpose: khong de supply bi day ra ngoai.
    final roomForPurpose = math.max(0.0, h - supply.height - gap);
    final cap = math.min(roomForPurpose, math.max(h * purposeShare, 0.0));
    final purpose = layoutChild(
      _LeftSlot.purpose,
      BoxConstraints(minWidth: w, maxWidth: w, maxHeight: cap),
    );

    final rest = math.max(0.0, h - purpose.height - gap - supply.height - gap);
    final showTop = rest >= TopMetersCard.minUsefulHeight;
    layoutChild(
      _LeftSlot.top,
      BoxConstraints.tightFor(width: w, height: showTop ? rest : 0),
    );

    positionChild(_LeftSlot.purpose, Offset.zero);
    positionChild(_LeftSlot.supply, Offset(0, purpose.height + gap));
    positionChild(
      _LeftSlot.top,
      Offset(0, showTop ? purpose.height + gap + supply.height + gap : h),
    );
  }

  @override
  bool shouldRelayout(covariant _LeftColumnLayout old) => old.gap != gap;
}

// ============================================================
// STATES
// ============================================================

/// Khung xuong dung bo cuc that (KPI / bang + cot phai / supply mix) de
/// khi co data noi dung "roi dung cho", khong nhay layout.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  static const double _gap = Ucs.gap;

  @override
  Widget build(BuildContext context) {
    Widget block({double? height}) =>
        UcsSkeleton(height: height ?? double.infinity, radius: Ucs.radiusCard);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: PowerKpiStrip.tileHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: _gap),
                Expanded(child: block()),
              ],
            ],
          ),
        ),
        const SizedBox(height: _gap),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 66,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: block()),
                    const SizedBox(height: _gap),
                    block(height: 130),
                  ],
                ),
              ),
              const SizedBox(width: _gap),
              Expanded(
                flex: 34,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    block(height: 190),
                    const SizedBox(height: _gap),
                    Expanded(child: block()),
                  ],
                ),
              ),
            ],
          ),
        ),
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
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        decoration: Ucs.card(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: ElectricityColors.up.withValues(alpha: .12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: ElectricityColors.up,
                size: 20,
              ),
            ),
            const SizedBox(height: 12),
            Text('Could not load power usage', style: Ucs.t15()),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(color: Ucs.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Ucs.text,
                side: const BorderSide(color: Ucs.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Ucs.radiusControl),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loi khi lam moi (van con data cu): 1 dong canh bao gon tren noi dung.
class _InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      decoration: BoxDecoration(
        color: ElectricityColors.up.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: ElectricityColors.up.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: ElectricityColors.up,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing last loaded data  ·  $message',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(color: ElectricityColors.up),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
