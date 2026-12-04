import 'package:factory_utility_visualization/utility_dashboard/shared/theme/smart_invert_filter.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _apply(List<double> m, List<int> rgb, {bool clamp = true}) {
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

List<int> _root(List<int> rgb, {bool clamp = true}) =>
    _apply(kSmartInvertMatrix, rgb, clamp: clamp);

List<int> _inverse(List<int> rgb, {bool clamp = true}) =>
    _apply(kSmartInvertInverseMatrix, rgb, clamp: clamp);

void main() {
  test('nen toi cua app -> nen sang, chu sang -> xam than (khong den tuyen)', () {
    final bg = _root([0x0B, 0x0F, 0x14]);
    for (final c in bg) {
      expect(c, greaterThan(0xEA));
    }

    final text = _root([0xE6, 0xED, 0xF3]);
    for (final c in text) {
      // dao thang se ra ~0x0D..0x1A; nen tuong phan -> xam than
      expect(c, inInclusiveRange(0x24, 0x48));
    }
  });

  test('mau xam chi dao do sang (co nen tuong phan)', () {
    for (final g in [0, 64, 128, 200, 255]) {
      final expected = 255 - kSmartInvertContrast * g;
      expect(_root([g, g, g]), everyElement(closeTo(expected, 1)));
    }
  });

  test('nghich dao + bo loc goc = mau goc (ThemeFilterExempt)', () {
    for (final c in [
      [0x0B, 0x0F, 0x14],
      [0x14, 0x1A, 0x21],
      [0x9A, 0xA4, 0xB2],
      [0x60, 0x80, 0x70],
    ]) {
      // ThemeFilterExempt ap nghich dao truoc, bo loc goc ap sau
      final back = _root(_inverse(c, clamp: false), clamp: false);
      for (var i = 0; i < 3; i++) {
        expect(back[i], closeTo(c[i], 1));
      }
    }
  });

  test('accent giu sac: do van do, xanh nuoc van xanh', () {
    final red = _root([0xF2, 0x6D, 0x6D]);
    expect(red[0], greaterThan(red[1] + 60));
    final water = _root([0x38, 0xBD, 0xF8]);
    expect(water[2], greaterThan(water[0] + 80));
  });
}
