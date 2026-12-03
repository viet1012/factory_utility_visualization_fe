import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'ucs_tokens.dart';

/// Vung toa nha tren anh flycam (assets/images/SPC2_AM.png), toa do = ty le
/// (0..1) theo chieu ngang / doc cua ANH (khong phai cua widget), nen giu
/// dung vi tri khi anh bi cat (BoxFit.cover).
///
/// Chinh tay o day: moi diem la Offset(x%, y%) / 100.
/// Do bang luoi pixel tren anh goc 1672×941 (x / 1672, y / 941), bam MEP
/// NGOAI vien trang (parapet) cua 3 mai pin, noi rong ~2px de "om" tron mai.
/// Tuong, mai thiet bi, nha phu, cau noi... bo qua.
const Map<FactoryId, List<Offset>> kFactoryZonePolygons = {
  // FAC B - mai pin giua ben trai.
  FactoryId.b: [
    Offset(0.1998, 0.3316), // (334, 312) goc tren trai
    Offset(0.4246, 0.3305), // (710, 311) goc tren phai
    Offset(0.4187, 0.4623), // (700, 435) goc duoi phai
    Offset(0.1752, 0.4665), // (293, 439) goc duoi trai
  ],

  // FAC A - mai pin lon duoi ben trai.
  FactoryId.a: [
    Offset(0.1627, 0.5069), // (272, 477) goc tren trai
    Offset(0.4181, 0.5058), // (699, 476) goc tren phai
    Offset(0.4085, 0.7109), // (683, 669) goc duoi phai
    Offset(0.1148, 0.7120), // (192, 670) goc duoi trai
  ],

  // FAC C - mai pin toa ben phai: khoi nho nho len o goc tren trai (bac),
  // canh tren cheo xuong phai, canh phai cheo.
  FactoryId.c: [
    Offset(0.6250, 0.4123), // (1045, 388) goc tren trai
    Offset(0.6878, 0.4049), // (1150, 381) khoi nho - goc tren phai
    Offset(0.6926, 0.4410), // (1158, 415) bac xuong
    Offset(0.7207, 0.4378), // (1205, 412)
    Offset(0.8104, 0.4548), // (1355, 428) goc tren phai
    Offset(0.8756, 0.7620), // (1464, 717) goc duoi phai
    Offset(0.6573, 0.7577), // (1099, 713) goc duoi trai
  ],
};

/// Doi nhan so lieu khoi tam mai (ty le theo anh, am = len tren).
/// FAC C: mai cao, tam mai sat footer / mascot -> day nhan len mot chut.
const Map<FactoryId, Offset> kRoofLabelShift = {
  FactoryId.c: Offset(0, -0.05),
};

/// Tam nhan so lieu cua [id]: tam khung mai + [kRoofLabelShift].
Offset roofLabelCenter(FactoryId id, Rect imageRect) {
  final shift = kRoofLabelShift[id] ?? Offset.zero;
  return zonePath(id, imageRect).getBounds().center +
      Offset(shift.dx * imageRect.width, shift.dy * imageRect.height);
}

/// Kich thuoc anh khi chua doc duoc (anh goc 16:9).
const Size kMapImageFallbackSize = Size(1672, 941);

/// Vung anh duoc ve khi `BoxFit.cover` + `Alignment.center` trong [box].
Rect coverRect(Size box, Size image) {
  if (image.isEmpty || box.isEmpty) return Offset.zero & box;
  final scale = math.max(box.width / image.width, box.height / image.height);
  final w = image.width * scale;
  final h = image.height * scale;
  return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
}

/// Polygon cua [id] theo toa do widget.
Path zonePath(FactoryId id, Rect imageRect) {
  final pts = kFactoryZonePolygons[id] ?? const <Offset>[];
  final path = Path();
  for (var i = 0; i < pts.length; i++) {
    final p = Offset(
      imageRect.left + pts[i].dx * imageRect.width,
      imageRect.top + pts[i].dy * imageRect.height,
    );
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}
