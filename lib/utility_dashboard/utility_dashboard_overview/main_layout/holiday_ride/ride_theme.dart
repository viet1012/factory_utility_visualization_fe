part of '../holiday_ride.dart';

// ============================================================
// CHU DE THEO NGAY LE: thu cuoi, qua, vet bui, no, the, bang ron
// ============================================================

/// Hat bui roi lai sau thu cuoi.
enum _TrailShape {
  /// Bui sao vang / trang / xanh bang (Noel).
  sparkle,

  /// Hoa mai 5 canh + kim tuyen vang (Tet).
  blossom,

  /// Dom lua am toa sang (Trung thu).
  glow,

  /// Sao vang + giay do (le quoc gia).
  star,

  /// Canh hong + tim nho (8/3, 20/10).
  petal,

  /// Tia lua nhieu mau phut ra sau (Tet Duong lich).
  spark,
}

/// Qua tha xuong mai.
enum _Payload { gift, liXi, mooncake, star, bouquet, shell }

/// Trang tri tren mep the so lieu.
enum _TagCap { snow, blossom, moon, stars, hearts, fireworks }

@immutable
class _RideTheme {
  const _RideTheme({
    required this.mount,
    required this.payload,
    required this.trail,
    required this.trailColors,
    required this.burstColors,
    required this.accent,
    required this.dust,
    required this.tagHeader,
    required this.tagBorder,
    required this.tagIcon,
    required this.tagIconColor,
    required this.cap,
    required this.bannerColors,
    required this.bannerBorder,
    required this.bannerLead,
    required this.bannerTrail,
    required this.bannerTrailColor,
    required this.banner,
    required this.greeting,
    this.fireworks = false,
  });

  final _RideMount mount;
  final _Payload payload;
  final _TrailShape trail;
  final List<Color> trailColors;

  /// Kim tuyen bung ra khi qua cham mai / mau phao hoa.
  final List<Color> burstColors;

  /// Mau sang chu dao: day buoc the, lap lanh, vung sang duoi bung.
  final Color accent;

  /// Bui toe duoi chan mascot luc nhay len / xuong.
  final Color dust;

  /// true: qua cham mai = chum phao hoa (Tet Duong lich).
  final bool fireworks;

  final List<Color> tagHeader;
  final Color tagBorder;
  final IconData tagIcon;
  final Color tagIconColor;
  final _TagCap cap;

  final List<Color> bannerColors;
  final Color bannerBorder;
  final IconData bannerLead, bannerTrail;
  final Color bannerTrailColor;

  /// Chu tren bang ron (sau gio); `{year}` = nam moi.
  final String banner;

  /// Loi chao mascot sau khi giao xong.
  final String greeting;

  String bannerFor(DateTime start) {
    // 31/12 -> chuc mung nam SAU
    final year = start.month == 12 ? start.year + 1 : start.year;
    return banner.replaceAll('{year}', '$year');
  }

  static _RideTheme of(VnHoliday h) => switch (h) {
    VnHoliday.christmas => _christmas,
    VnHoliday.tet => _tet,
    VnHoliday.midAutumn => _midAutumn,
    VnHoliday.hungKings ||
    VnHoliday.reunification ||
    VnHoliday.nationalDay => _national,
    VnHoliday.womensDay || VnHoliday.vnWomensDay => _women,
    VnHoliday.newYear => _newYear,
  };

  static const _gold = Color(0xFFFFD54F);

  static const _christmas = _RideTheme(
    mount: _ReindeerMount(),
    payload: _Payload.gift,
    trail: _TrailShape.sparkle,
    trailColors: [_gold, _gold, Colors.white, Color(0xFFB3E5FC)],
    burstColors: [
      Color(0xFFE53935),
      Color(0xFF43A047),
      Color(0xFFFFC940),
      Color(0xFFFFFFFF),
      Color(0xFF42A5F5),
    ],
    accent: _gold,
    dust: Colors.white,
    tagHeader: [Color(0xFFE53935), Color(0xFFB71C1C)],
    tagBorder: _gold,
    tagIcon: Icons.card_giftcard_rounded,
    tagIconColor: Color(0xFFFFE082),
    cap: _TagCap.snow,
    bannerColors: [Color(0xFFB71C1C), Color(0xFFE53935), Color(0xFFB71C1C)],
    bannerBorder: _gold,
    bannerLead: Icons.ac_unit_rounded,
    bannerTrail: Icons.card_giftcard_rounded,
    bannerTrailColor: Color(0xFFFFE082),
    banner: 'Energy delivery!',
    greeting: 'Ho ho ho! Energy figures delivered to every factory.',
  );

  static const _tet = _RideTheme(
    mount: _CarpMount(),
    payload: _Payload.liXi,
    trail: _TrailShape.blossom,
    trailColors: [Color(0xFFFFD740), Color(0xFFFFC107), _gold, Colors.white],
    burstColors: [
      Color(0xFFFFD740),
      Color(0xFFE53935),
      Color(0xFFFFF59D),
      Color(0xFFFFB300),
      Color(0xFFFFFFFF),
    ],
    accent: _gold,
    dust: Color(0xFFFFE082),
    tagHeader: [Color(0xFFD32F2F), Color(0xFF8E1B1B)],
    tagBorder: _gold,
    tagIcon: Icons.local_florist_rounded,
    tagIconColor: Color(0xFFFFD740),
    cap: _TagCap.blossom,
    bannerColors: [Color(0xFF8E1B1B), Color(0xFFD32F2F), Color(0xFF8E1B1B)],
    bannerBorder: _gold,
    bannerLead: Icons.local_florist_rounded,
    bannerTrail: Icons.redeem_rounded,
    bannerTrailColor: Color(0xFFFFD740),
    banner: 'Lucky energy envelopes!',
    greeting: 'Happy Lunar New Year! Lucky energy envelopes delivered.',
  );

  static const _midAutumn = _RideTheme(
    mount: _StarLanternMount(),
    payload: _Payload.mooncake,
    trail: _TrailShape.glow,
    trailColors: [
      Color(0xFFFFB300),
      Color(0xFFFFD54F),
      Color(0xFFFF7043),
      Color(0xFFFFF3E0),
    ],
    burstColors: [
      Color(0xFFFFB300),
      Color(0xFFFF7043),
      Color(0xFFFFE082),
      Color(0xFFFFFFFF),
      Color(0xFFE53935),
    ],
    accent: Color(0xFFFFCA28),
    dust: Color(0xFFFFE0B2),
    tagHeader: [Color(0xFFFB8C00), Color(0xFFE65100)],
    tagBorder: Color(0xFFFFE082),
    tagIcon: Icons.nightlight_round,
    tagIconColor: Color(0xFFFFF8E1),
    cap: _TagCap.moon,
    bannerColors: [Color(0xFFE65100), Color(0xFFFB8C00), Color(0xFFE65100)],
    bannerBorder: Color(0xFFFFE082),
    bannerLead: Icons.nightlight_round,
    bannerTrail: Icons.star_rounded,
    bannerTrailColor: Color(0xFFFFE082),
    banner: 'Mooncake energy delivery!',
    greeting: 'Happy Mid-Autumn! Mooncake energy delivered to every factory.',
  );

  static const _national = _RideTheme(
    mount: _PlaneMount(),
    payload: _Payload.star,
    trail: _TrailShape.star,
    trailColors: [Color(0xFFFFD600), Color(0xFFFFD600), Color(0xFFE53935)],
    burstColors: [
      Color(0xFFFFD600),
      Color(0xFFE53935),
      Color(0xFFFFF59D),
      Color(0xFFFFFFFF),
    ],
    accent: Color(0xFFFFD600),
    dust: Colors.white,
    tagHeader: [Color(0xFFD32F2F), Color(0xFF9A1B1B)],
    tagBorder: Color(0xFFFFD600),
    tagIcon: Icons.flag_rounded,
    tagIconColor: Color(0xFFFFD600),
    cap: _TagCap.stars,
    bannerColors: [Color(0xFF9A1B1B), Color(0xFFD32F2F), Color(0xFF9A1B1B)],
    bannerBorder: Color(0xFFFFD600),
    bannerLead: Icons.flight_rounded,
    bannerTrail: Icons.star_rounded,
    bannerTrailColor: Color(0xFFFFD600),
    banner: 'Energy report from the sky!',
    greeting: 'Energy report delivered from the sky to every factory!',
  );

  static const _women = _RideTheme(
    mount: _BalloonsMount(),
    payload: _Payload.bouquet,
    trail: _TrailShape.petal,
    trailColors: [
      Color(0xFFF48FB1),
      Color(0xFFEC407A),
      Color(0xFFF8BBD0),
      Color(0xFFFFFFFF),
    ],
    burstColors: [
      Color(0xFFEC407A),
      Color(0xFFF48FB1),
      Color(0xFFFFFFFF),
      Color(0xFFCE93D8),
      Color(0xFFFFD54F),
    ],
    accent: Color(0xFFF8BBD0),
    dust: Color(0xFFF8BBD0),
    tagHeader: [Color(0xFFEC407A), Color(0xFFAD1457)],
    tagBorder: Color(0xFFF8BBD0),
    tagIcon: Icons.local_florist_rounded,
    tagIconColor: Color(0xFFFFF0F5),
    cap: _TagCap.hearts,
    bannerColors: [Color(0xFFAD1457), Color(0xFFEC407A), Color(0xFFAD1457)],
    bannerBorder: Color(0xFFF8BBD0),
    bannerLead: Icons.favorite_rounded,
    bannerTrail: Icons.local_florist_rounded,
    bannerTrailColor: Color(0xFFFFF0F5),
    banner: 'Energy bouquets for every factory!',
    greeting: 'Energy bouquets delivered. Happy Women\'s Day!',
  );

  static const _newYear = _RideTheme(
    mount: _RocketMount(),
    payload: _Payload.shell,
    trail: _TrailShape.spark,
    trailColors: [
      Color(0xFFFFC940),
      Color(0xFF38BDF8),
      Color(0xFFFF6E9C),
      Color(0xFF69F0AE),
      Color(0xFFE1A6FF),
    ],
    burstColors: [
      Color(0xFFFFC940),
      Color(0xFF38BDF8),
      Color(0xFFFF6E9C),
      Color(0xFF69F0AE),
      Color(0xFFE1A6FF),
      Color(0xFFFFFFFF),
    ],
    fireworks: true,
    accent: Color(0xFFFFC940),
    dust: Colors.white,
    tagHeader: [Color(0xFF1E6FD9), Color(0xFF0D2B6B)],
    tagBorder: Color(0xFFFFC940),
    tagIcon: Icons.celebration_rounded,
    tagIconColor: Color(0xFFFFE082),
    cap: _TagCap.fireworks,
    bannerColors: [Color(0xFF0D2B6B), Color(0xFF1E6FD9), Color(0xFF0D2B6B)],
    bannerBorder: Color(0xFFFFC940),
    bannerLead: Icons.rocket_launch_rounded,
    bannerTrail: Icons.celebration_rounded,
    bannerTrailColor: Color(0xFFFFE082),
    banner: 'Happy {year}! Energy fireworks!',
    greeting: 'Happy New Year! Energy fireworks for every factory.',
  );
}
