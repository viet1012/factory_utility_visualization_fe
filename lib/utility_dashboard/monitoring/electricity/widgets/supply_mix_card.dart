import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/widgets/price_missing_icon.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';

Color supplyColor(PowerSupplyBandType type) => switch (type) {
  PowerSupplyBandType.highPeak => ElectricityColors.highPeak,
  PowerSupplyBandType.normal => ElectricityColors.normal,
  PowerSupplyBandType.lowPeak => ElectricityColors.lowPeak,
  PowerSupplyBandType.solar => ElectricityColors.solar,
  // khong co gia / band chua biet: xam
  PowerSupplyBandType.unpriced => ElectricityColors.other,
  PowerSupplyBandType.unknown => ElectricityColors.other,
};

/// Cơ cấu nguồn theo khung giờ: thanh tỷ trọng (% ghi trên thanh) + mỗi
/// khung 1 dòng: tên | MWh | đơn giá | USD.
class SupplyMixCard extends StatelessWidget {
  final PowerUsageResponse data;

  const SupplyMixCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final bands = data.supplyMix
        .where((b) => (b.sharePct ?? 0) > 0)
        .toList(growable: false);
    final solar = data.solarBand;
    final total = data.total;

    final summary = data.supplyMix.isEmpty
        ? null
        : 'Blended ${fmtRate(total.blendedRate)} / kWh  ·  '
              'Total ${fmtUsd(total.usd)}';

    return ElectricityCard(
      title: 'Energy supply mix',
      subtitle: 'by time-of-use band',
      accent: Ucs.solar,
      trailing: summary == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(children: emphasizeNumbers(summary)),
                  maxLines: 1,
                ),
                PriceMissingIcon(visible: total.priceMissing),
                // Ghi chu gia solar: dua vao tooltip -> card gon 1 dong.
                if (solar != null)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Tooltip(
                      message: 'Cost includes solar purchased at 83% of tariff',
                      waitDuration: Duration(milliseconds: 200),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: Ucs.muted,
                      ),
                    ),
                  ),
              ],
            ),
      child: data.supplyMix.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: Ucs.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Tariff bands not configured',
                    style: Ucs.t13(color: Ucs.muted),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MixBar(bands: bands),
                const SizedBox(height: 8),
                for (final band in bands) _BandRow(band: band),
              ],
            ),
    );
  }
}

/// Thanh tỷ trọng dày, % ghi trong đoạn đủ rộng; tooltip từng đoạn.
class _MixBar extends StatelessWidget {
  final List<PowerSupplyBand> bands;

  const _MixBar({required this.bands});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 22,
        child: Row(
          children: [
            for (final (i, band) in bands.indexed)
              Expanded(
                // Doan rat nho van thay duoc (>= 0.5%).
                flex: math.max(5, ((band.sharePct ?? 0) * 10).round()),
                child: Tooltip(
                  message:
                      '${band.label}  ${fmtPct(band.sharePct)}\n'
                      '${fmtMwh(band.kwh)} MWh  @ ${fmtRate(band.rate)}  '
                      '= ${fmtUsd(band.usd)}',
                  waitDuration: const Duration(milliseconds: 200),
                  child: Container(
                    margin: EdgeInsets.only(
                      right: i == bands.length - 1 ? 0 : 2,
                    ),
                    color: supplyColor(band.type),
                    alignment: Alignment.center,
                    child: LayoutBuilder(
                      builder: (context, c) => c.maxWidth < 30
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: Text(
                                  fmtPct(band.sharePct),
                                  style: Ucs.t13(
                                    color: Ucs.bg,
                                    w: FontWeight.w800,
                                  ).copyWith(height: 1),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 1 dòng gọn: ■ High-peak ........ 2.7 MWh   @ $0.1384   $370.55
class _BandRow extends StatelessWidget {
  final PowerSupplyBand band;

  const _BandRow({required this.band});

  @override
  Widget build(BuildContext context) {
    final color = supplyColor(band.type);
    const tabular = [FontFeature.tabularFigures()];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(width: 10, height: 10, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              band.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(color: color, w: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              '${fmtMwh(band.kwh)} MWh',
              textAlign: TextAlign.right,
              style: Ucs.t13(
                w: FontWeight.w600,
              ).copyWith(fontFeatures: tabular),
            ),
          ),
          SizedBox(
            width: 78,
            child: Text(
              // rate / usd null (gio khong co gia) -> kMissingValue.
              '@ ${fmtRate(band.rate)}',
              textAlign: TextAlign.right,
              style: Ucs.t11(color: Ucs.muted).copyWith(fontFeatures: tabular),
            ),
          ),
          SizedBox(
            width: 76,
            child: Text(
              fmtUsd(band.usd),
              textAlign: TextAlign.right,
              style: Ucs.t13(
                w: FontWeight.w700,
              ).copyWith(fontFeatures: tabular),
            ),
          ),
        ],
      ),
    );
  }
}
