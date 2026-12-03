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

/// Co cau nguon theo khung gio: 1 thanh ty trong mong (khong chu tren
/// thanh) + bang chu giai ben duoi (ty trong lon, MWh / don gia / USD nho).
class SupplyMixCard extends StatelessWidget {
  final PowerUsageResponse data;

  const SupplyMixCard({super.key, required this.data});

  static const double _gap = 12;
  static const double _minItemWidth = 180;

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
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, box) {
                    final n = math.max(1, bands.length);
                    var cols = n;
                    while (cols > 1 &&
                        (box.maxWidth - _gap * (cols - 1)) / cols <
                            _minItemWidth) {
                      cols--;
                    }
                    final width = (box.maxWidth - _gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: _gap,
                      runSpacing: _gap,
                      children: [
                        for (final band in bands)
                          SizedBox(
                            width: width,
                            child: _BandItem(band: band),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }
}

/// Thanh ty trong, khe 2px giua cac doan; tooltip tung doan.
class _MixBar extends StatelessWidget {
  final List<PowerSupplyBand> bands;

  const _MixBar({required this.bands});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            for (final (i, band) in bands.indexed)
              Expanded(
                // Doan rat nho van thay duoc (>= 0.5%).
                flex: math.max(5, ((band.sharePct ?? 0) * 10).round()),
                child: Tooltip(
                  message: '${band.label}  ${fmtPct(band.sharePct)}',
                  waitDuration: const Duration(milliseconds: 200),
                  child: Container(
                    margin: EdgeInsets.only(
                      right: i == bands.length - 1 ? 0 : 2,
                    ),
                    color: supplyColor(band.type),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// `▌ HIGH-PEAK
///  ▌ 18.4%   2.1 MWh
///  ▌ @ $0.1234 = $259.12`
class _BandItem extends StatelessWidget {
  final PowerSupplyBand band;

  const _BandItem({required this.band});

  @override
  Widget build(BuildContext context) {
    final color = supplyColor(band.type);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 3,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  band.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: electricityCaps(),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(fmtPct(band.sharePct), style: Ucs.t18()),
                      const SizedBox(width: 8),
                      Text(
                        '${fmtMwh(band.kwh)} MWh',
                        style: Ucs.t13(color: Ucs.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  // rate / usd null (gio khong co gia) -> kMissingValue.
                  '@ ${fmtRate(band.rate)}  =  ${fmtUsd(band.usd)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
