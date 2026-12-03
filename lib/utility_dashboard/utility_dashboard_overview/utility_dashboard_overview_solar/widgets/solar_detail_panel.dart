import 'package:flutter/material.dart';

import '../../main_layout/ucs_tokens.dart';

/// Khung panel dung chung cho cac section cua Solar Detail - cung kieu card
/// cua Overview (nen surface, vien manh, khong bong) + tieu de bao cao:
/// vach mau nho ben trai, chu t15 trang, phan sau dau "•" mau xam.
///
/// Luu y: [child] duoc dat truc tiep trong mot [Column], nen caller van
/// phai tu boc [Expanded] giong nhu code cu.
class SolarDetailPanel extends StatelessWidget {
  final String title;

  /// Mau vach nhan ben trai tieu de (chu tieu de luon trang).
  final Color titleColor;

  final Widget child;

  /// Dieu khien dat ben phai tieu de (tuy chon).
  final Widget? trailing;

  const SolarDetailPanel({
    super.key,
    required this.title,
    required this.titleColor,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    // "MONTHLY ENERGY TREND • DEC 2026" -> "Monthly energy trend" + "Dec 2026".
    final parts = title.split('•');
    final main = _sentence(parts.first.trim());
    final sub = parts.length > 1 ? _titleCase(parts.sublist(1).join('•').trim()) : null;

    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: solarPanelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 30,
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: titleColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: main, style: Ucs.t15()),
                        if (sub != null)
                          TextSpan(
                            text: '  ·  $sub',
                            style: Ucs.t13(color: Ucs.muted),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
          ),

          const SizedBox(height: 8),

          child,
        ],
      ),
    );
  }

  /// "HOURLY SOLAR BY FACILITY" -> "Hourly solar by facility" (giu CO₂, KVH).
  static String _sentence(String s) {
    if (s.isEmpty || s != s.toUpperCase()) return s;
    final words = s.toLowerCase().split(' ');
    return [
      for (final (i, w) in words.indexed)
        if (_keepUpper.contains(w.toUpperCase()))
          w.toUpperCase()
        else if (i == 0 && w.isNotEmpty)
          w[0].toUpperCase() + w.substring(1)
        else
          w,
    ].join(' ');
  }

  /// "DEC 2026" -> "Dec 2026".
  static String _titleCase(String s) => s
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  static const Set<String> _keepUpper = {'KVH', 'CO₂', 'EVN', 'KWH', 'MWH'};
}

/// Decoration dung chung cho panel va cac o KPI (= card Overview).
BoxDecoration solarPanelDecoration() => Ucs.card();
