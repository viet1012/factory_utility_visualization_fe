// Tach vien phat sang cyan khoi anh ban do:
//   <out>_base.png    : anh goc, sac cyan (vien + anh hat len tuong) khu ve
//                       xam theo do sang -> trung tinh
//   <out>_glow.png    : mat na trang, alpha = CHI vien dam (bao hoa cao)
//   <out>_preview.png : xem thu vien to cam
//
// Dung cho ban do Overview (factory_map_panel.dart -> _mapVariant):
//   <out>_base.png -> assets/images/SPC2_AM[_night]_neutral.png
//   <out>_glow.png -> assets/images/SPC2_AM[_night]_glow.png
//
// Chay (trong tool/map_glow_split, package rieng, khong dung pubspec app):
//   dart pub get --offline
//   dart run bin/split.dart ../../assets/images/SPC2_AM.png out/day [sMin]
//   dart run bin/split.dart ../../assets/images/SPC2_AM_night.png out/night
// sMin (mac dinh 0.34): bao hoa toi thieu cua VIEN; giam -> vien day hon
// nhung de an vao tuong nhuom xanh, tang -> chi con duong sang dam nhat.
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

void main(List<String> args) {
  final src = img.decodePng(File(args[0]).readAsBytesSync())!;
  final base = img.Image(width: src.width, height: src.height);
  final glow = img.Image(width: src.width, height: src.height, numChannels: 4);
  final preview = img.Image(width: src.width, height: src.height);
  final sMin = args.length > 2 ? double.parse(args[2]) : 0.34;
  var glowPx = 0;

  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final r = p.r / 255, g = p.g / 255, b = p.b / 255;
      final mx = math.max(r, math.max(g, b));
      final mn = math.min(r, math.min(g, b));
      final v = mx;
      final s = mx == 0 ? 0.0 : (mx - mn) / mx;
      double h = 0;
      if (mx != mn) {
        if (mx == r) {
          h = 60 * (((g - b) / (mx - mn)) % 6);
        } else if (mx == g) {
          h = 60 * (((b - r) / (mx - mn)) + 2);
        } else {
          h = 60 * (((r - g) / (mx - mn)) + 4);
        }
      }
      if (h < 0) h += 360;

      final hueW = _clamp01(1 - ((h - 188).abs() - 18) / 10);
      // khu mau: rong (ca anh cyan hat len tuong)
      final remove =
          hueW * _clamp01((s - 0.14) / 0.22) * _clamp01((v - 0.26) / 0.30);
      // vien: chi phan bao hoa cao (duong sang dam), khong lay tuong nhat
      final line =
          hueW * _clamp01((s - sMin) / 0.22) * _clamp01((v - 0.40) / 0.30);

      final luma = 0.299 * r + 0.587 * g + 0.114 * b;
      double mix(double c) => c * (1 - remove) + luma * remove;
      final br = mix(r), bg = mix(g), bb = mix(b);
      base.setPixelRgb(
        x,
        y,
        (br * 255).round(),
        (bg * 255).round(),
        (bb * 255).round(),
      );

      final a = (line * v * 255).round().clamp(0, 255);
      if (a > 8) glowPx++;
      glow.setPixelRgba(x, y, 255, 255, 255, a);

      final t = a / 255;
      preview.setPixelRgb(
        x,
        y,
        ((br * (1 - t) + 1.0 * t) * 255).round(),
        ((bg * (1 - t) + 0.71 * t) * 255).round(),
        ((bb * (1 - t) + 0.27 * t) * 255).round(),
      );
    }
  }

  File('${args[1]}_base.png').parent.createSync(recursive: true);
  File('${args[1]}_base.png').writeAsBytesSync(img.encodePng(base, level: 9));
  File('${args[1]}_glow.png').writeAsBytesSync(img.encodePng(glow, level: 9));
  File('${args[1]}_preview.png').writeAsBytesSync(img.encodePng(preview));
  stdout.writeln('${src.width}x${src.height}, glow px: $glowPx');
}
