import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

/// Tu khoa tim kiem hien tai cua Signal monitor, truyen xuong cay widget
/// (cot dieu huong, bang device, bang Filter results) de to sang cho khop
/// ma khong phai them tham so cho tung DataGridSource.
class CatalogSearchQuery extends InheritedWidget {
  /// Da trim + lowercase (giong cach loc o man hinh).
  final String query;

  const CatalogSearchQuery({super.key, required this.query, required super.child});

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatalogSearchQuery>()?.query ?? '';

  @override
  bool updateShouldNotify(CatalogSearchQuery oldWidget) => oldWidget.query != query;
}

/// Text to sang moi doan khop tu khoa (khong phan biet hoa thuong): nen
/// amber mo + chu dam, giu nguyen style goc cho phan con lai.
class HighlightedText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final int maxLines;

  const HighlightedText(this.text, {super.key, required this.style, this.maxLines = 1});

  @override
  Widget build(BuildContext context) {
    final query = CatalogSearchQuery.of(context);
    if (query.isEmpty || text.isEmpty) {
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style);
    }

    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;

    while (true) {
      final i = lower.indexOf(query, start);
      if (i < 0) break;
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(
        TextSpan(
          text: text.substring(i, i + query.length),
          style: TextStyle(
            backgroundColor: Ucs.elec.withValues(alpha: .28),
            color: Ucs.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = i + query.length;
    }

    if (spans.isEmpty) {
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style);
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));

    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Boc o PLC: bam de copy dia chi (vd "D200") - tien khi do / cau hinh PLC.
class CopyOnTap extends StatelessWidget {
  final String value;
  final Widget child;

  const CopyOnTap({super.key, required this.value, required this.child});

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return child;

    return Tooltip(
      message: 'Click to copy $value',
      child: MouseRegion(
        cursor: SystemMouseCursors.copy,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: value));
            if (!context.mounted) return;
            ScaffoldMessenger.maybeOf(context)
              ?..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  width: 260,
                  duration: const Duration(milliseconds: 1400),
                  backgroundColor: Ucs.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Ucs.radiusControl),
                    side: const BorderSide(color: Ucs.border),
                  ),
                  content: Row(
                    children: [
                      const Icon(Icons.check_rounded, size: 16, color: Ucs.good),
                      const SizedBox(width: 8),
                      Text('Copied ', style: Ucs.t13(color: Ucs.muted)),
                      Text(value, style: Ucs.t13(w: FontWeight.w600)),
                    ],
                  ),
                ),
              );
          },
          child: child,
        ),
      ),
    );
  }
}
