import 'package:flutter/material.dart';

import 'vn_lunar_calendar.dart';

/// Kieu hieu ung trang tri tren ban do MAIN.
enum HolidayParticles {
  /// Tuyet roi (Noel).
  snow,

  /// Hoa mai vang + hoa dao hong roi (Tet).
  blossoms,

  /// Giay kim tuyen nhieu mau (Tet duong lich).
  confetti,

  /// Long den bay len (Trung thu).
  lanterns,

  /// Sao vang + giay do (le quoc gia).
  stars,

  /// Canh hoa hong roi (8/3, 20/10).
  petals,
}

/// Day trang tri treo o mep tren ban do.
enum HolidayGarland {
  /// Day bong den nhap nhay (Noel, nam moi).
  bulbs,

  /// Den long do treo 2 goc (Tet, Trung thu).
  lanterns,

  /// Day co duoi nheo do - vang (le quoc gia).
  flags,

  none,
}

/// Trang phuc mascot (painter mascot tu ve, xem `MascotOutfit`).
enum HolidayOutfit { santa, partyHat, tet, lantern, flag, flower }

/// Cac ngay le Viet Nam (+ Noel) co giao dien rieng.
///
/// Them ngay le moi: them 1 gia tri o day + 1 nhanh trong
/// [VnHolidayCalendar._match]. Giao dien (mau / hat / trang phuc) doc tu enum
/// nay nen khong phai sua o cho khac.
enum VnHoliday {
  tet(
    label: 'Happy Lunar New Year',
    viName: 'Chúc Mừng Năm Mới',
    greeting: 'Happy Lunar New Year! Wishing everyone a prosperous year.',
    primary: Color(0xFFE53935),
    secondary: Color(0xFFFFC940),
    icon: Icons.local_florist_rounded,
    particles: HolidayParticles.blossoms,
    garland: HolidayGarland.lanterns,
    outfit: HolidayOutfit.tet,
  ),
  midAutumn(
    label: 'Mid-Autumn Festival',
    viName: 'Tết Trung Thu',
    greeting: 'Happy Mid-Autumn Festival!',
    primary: Color(0xFFFF8F00),
    secondary: Color(0xFFFFD54F),
    icon: Icons.nightlight_round,
    particles: HolidayParticles.lanterns,
    garland: HolidayGarland.lanterns,
    outfit: HolidayOutfit.lantern,
  ),
  hungKings(
    label: 'Hung Kings Commemoration',
    viName: 'Giỗ Tổ Hùng Vương',
    greeting: 'Hung Kings Commemoration Day.',
    primary: Color(0xFFE53935),
    secondary: Color(0xFFFFD600),
    icon: Icons.account_balance_rounded,
    particles: HolidayParticles.stars,
    garland: HolidayGarland.flags,
    outfit: HolidayOutfit.flag,
  ),
  reunification(
    label: 'Reunification & Labour Day',
    viName: 'Mừng 30/4 – 1/5',
    greeting: 'Happy Reunification Day & Labour Day!',
    primary: Color(0xFFE53935),
    secondary: Color(0xFFFFD600),
    icon: Icons.flag_rounded,
    particles: HolidayParticles.stars,
    garland: HolidayGarland.flags,
    outfit: HolidayOutfit.flag,
  ),
  nationalDay(
    label: 'National Day',
    viName: 'Mừng Quốc Khánh 2/9',
    greeting: 'Happy National Day!',
    primary: Color(0xFFE53935),
    secondary: Color(0xFFFFD600),
    icon: Icons.flag_rounded,
    particles: HolidayParticles.stars,
    garland: HolidayGarland.flags,
    outfit: HolidayOutfit.flag,
  ),
  womensDay(
    label: "Happy Women's Day",
    viName: 'Mừng Quốc tế Phụ nữ 8/3',
    greeting: "Happy International Women's Day!",
    primary: Color(0xFFEC407A),
    secondary: Color(0xFFF8BBD0),
    icon: Icons.local_florist_rounded,
    particles: HolidayParticles.petals,
    garland: HolidayGarland.none,
    outfit: HolidayOutfit.flower,
  ),
  vnWomensDay(
    label: "Vietnamese Women's Day",
    viName: 'Mừng ngày Phụ nữ Việt Nam 20/10',
    greeting: "Happy Vietnamese Women's Day!",
    primary: Color(0xFFEC407A),
    secondary: Color(0xFFF8BBD0),
    icon: Icons.local_florist_rounded,
    particles: HolidayParticles.petals,
    garland: HolidayGarland.none,
    outfit: HolidayOutfit.flower,
  ),
  newYear(
    label: 'Happy New Year',
    viName: 'Chúc Mừng Năm Mới',
    greeting: 'Happy New Year!',
    primary: Color(0xFFFFC940),
    secondary: Color(0xFF38BDF8),
    icon: Icons.celebration_rounded,
    particles: HolidayParticles.confetti,
    garland: HolidayGarland.bulbs,
    outfit: HolidayOutfit.partyHat,
  ),
  christmas(
    label: 'Merry Christmas',
    viName: 'Giáng Sinh An Lành',
    greeting: 'Merry Christmas!',
    primary: Color(0xFFE53935),
    secondary: Color(0xFF43A047),
    icon: Icons.ac_unit_rounded,
    particles: HolidayParticles.snow,
    garland: HolidayGarland.bulbs,
    outfit: HolidayOutfit.santa,
  );

  const VnHoliday({
    required this.label,
    required this.viName,
    required this.greeting,
    required this.primary,
    required this.secondary,
    required this.icon,
    required this.particles,
    required this.garland,
    required this.outfit,
  });

  /// Nhan ngan (tieng Anh, giong UI app) cho chip tren header.
  final String label;

  /// Ten tieng Viet (tooltip).
  final String viName;

  /// Loi chuc mascot noi o dau bong thoai.
  final String greeting;

  final Color primary;
  final Color secondary;
  final IconData icon;
  final HolidayParticles particles;
  final HolidayGarland garland;
  final HolidayOutfit outfit;

  /// Mau chip tren header: KHONG dung do (de nham voi canh bao / alarm cua
  /// dashboard). Le co mau chinh do -> dung mau phu (xanh la / vang).
  Color get badgeColor => switch (this) {
    christmas => const Color(0xFF4CAF50),
    tet || hungKings || reunification || nationalDay => secondary,
    _ => primary,
  };

  /// "UCS_HOLIDAY=tet" / "?holiday=christmas" -> enum; "off" / "none" ->
  /// [VnHolidayCalendar.off]; khong khop -> null (= theo lich).
  static Object? parse(String? raw) {
    final key = (raw ?? '').trim().toLowerCase();
    if (key.isEmpty) return null;
    if (key == 'off' || key == 'none') return VnHolidayCalendar.off;
    for (final h in values) {
      if (h.name.toLowerCase() == key) return h;
    }
    return null;
  }
}

/// Chon ngay le dang dien ra theo lich (duong + am).
///
/// Cua so hien thi (bao gom ca 2 dau):
/// - Tet Nguyen Dan: 23 thang Chap (ong Cong ong Tao) -> mung 10 thang Gieng (AL)
/// - Trung thu: 10/8 -> 15/8 (AL)
/// - Gio To Hung Vuong: 9/3 -> 10/3 (AL)
/// - 30/4 - 1/5: 28/4 -> 1/5
/// - Quoc khanh: 31/8 -> 2/9
/// - 8/3: 7/3 -> 8/3; 20/10: 19/10 -> 20/10
/// - Noel: 1/12 -> 27/12; Tet duong lich: 28/12 -> 3/1
///
/// Trung nhau thi uu tien theo thu tu trong [VnHoliday] (Tet truoc).
///
/// Xem truoc giao dien 1 ngay le bat ky (khong can doi gio may):
/// - Web: them `?holiday=tet` vao URL (`?holiday=off` de tat).
/// - Build: `--dart-define=UCS_HOLIDAY=midAutumn`.
abstract final class VnHolidayCalendar {
  /// Gia tri override "tat trang tri".
  static const Object off = _Off();

  /// Test / debug: dat de ep ngay le (VnHoliday) hoac [off]; null = theo lich.
  static Object? debugOverride;

  static const String _define = String.fromEnvironment('UCS_HOLIDAY');

  static Object? _urlOverride() {
    try {
      return VnHoliday.parse(Uri.base.queryParameters['holiday']);
    } catch (_) {
      return null;
    }
  }

  static DateTime? _cachedDay;
  static VnHoliday? _cachedHoliday;

  /// Ngay le hom nay (da ap override), null = ngay thuong.
  static VnHoliday? current([DateTime? now]) {
    final forced = debugOverride ?? VnHoliday.parse(_define) ?? _urlOverride();
    if (forced is VnHoliday) return forced;
    if (identical(forced, off)) return null;

    final n = now ?? DateTime.now();
    final day = DateTime(n.year, n.month, n.day);
    if (day != _cachedDay) {
      _cachedDay = day;
      _cachedHoliday = holidayOn(day);
    }
    return _cachedHoliday;
  }

  /// Ngay le cua [date] theo lich (khong ap override).
  static VnHoliday? holidayOn(DateTime date) {
    final lunar = VnLunarCalendar.fromSolar(date);
    for (final h in VnHoliday.values) {
      if (_match(h, date, lunar)) return h;
    }
    return null;
  }

  /// Nam am lich cua Tet dang toi / dang dien ra (thang Chap -> nam sau).
  static int tetLunarYear(DateTime date) {
    final lunar = VnLunarCalendar.fromSolar(date);
    return lunar.month == 12 ? lunar.year + 1 : lunar.year;
  }

  static bool _inSolar(DateTime d, (int, int) from, (int, int) to) {
    final v = d.month * 100 + d.day;
    final a = from.$1 * 100 + from.$2;
    final b = to.$1 * 100 + to.$2;
    // cua so vat qua nam moi (vd. 28/12 -> 3/1)
    return a <= b ? v >= a && v <= b : v >= a || v <= b;
  }

  static bool _match(VnHoliday h, DateTime d, LunarDate l) => switch (h) {
    VnHoliday.tet =>
      !l.leap && ((l.month == 12 && l.day >= 23) || (l.month == 1 && l.day <= 10)),
    VnHoliday.midAutumn => !l.leap && l.month == 8 && l.day >= 10 && l.day <= 15,
    VnHoliday.hungKings => !l.leap && l.month == 3 && l.day >= 9 && l.day <= 10,
    VnHoliday.reunification => _inSolar(d, (4, 28), (5, 1)),
    VnHoliday.nationalDay => _inSolar(d, (8, 31), (9, 2)),
    VnHoliday.womensDay => _inSolar(d, (3, 7), (3, 8)),
    VnHoliday.vnWomensDay => _inSolar(d, (10, 19), (10, 20)),
    VnHoliday.newYear => _inSolar(d, (12, 28), (1, 3)),
    VnHoliday.christmas => _inSolar(d, (12, 1), (12, 27)),
  };
}

class _Off {
  const _Off();
}
