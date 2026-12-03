import 'package:factory_utility_visualization/utility_dashboard/shared/theme/smart_invert_filter.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _apply(List<int> rgb, {bool clamp = true}) {
  final m = kSmartInvertMatrix;
  return [
    for (var row = 0; row < 3; row++)
      () {
        final v = m[row * 5] * rgb[0] +
            m[row * 5 + 1] * rgb[1] +
            m[row * 5 + 2] * rgb[2] +
            m[row * 5 + 4];
        final r = v.round();
        return clamp ? r.clamp(0, 255) : r;
      }(),
  ];
}

void main() {
  test('nen toi cua app -> nen sang, chu sang -> chu toi', () {
    expect(_apply([0x0B, 0x0F, 0x14]), [0xED, 0xF1, 0xF6]);
    expect(_apply([0xE6, 0xED, 0xF3]), [0x0D, 0x14, 0x1A]);
  });

  test('mau xam chi dao do sang', () {
    for (final g in [0, 64, 128, 200, 255]) {
      expect(_apply([g, g, g]), everyElement(closeTo(255 - g, 1)));
    }
  });

  test('ap 2 lan = mau goc (ThemeFilterExempt) khi khong bi cat', () {
    for (final c in [
      [0x0B, 0x0F, 0x14],
      [0x14, 0x1A, 0x21],
      [0x9A, 0xA4, 0xB2],
      [0x60, 0x80, 0x70],
    ]) {
      final back = _apply(_apply(c, clamp: false), clamp: false);
      for (var i = 0; i < 3; i++) {
        expect(back[i], closeTo(c[i], 1));
      }
    }
  });

  test('accent giu sac: do van do, xanh nuoc van xanh', () {
    final red = _apply([0xF2, 0x6D, 0x6D]);
    expect(red[0], greaterThan(red[1] + 80));
    final water = _apply([0x38, 0xBD, 0xF8]);
    expect(water[2], greaterThan(water[0] + 100));
  });
}
