import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

/// Popup bang tin hieu tren ban do - token Ucs (dong bo Overview).
class PanelStyle {
  static const panelBg = Color(0xF2141A21); // Ucs.surface, hoi trong
  static const headerBg = Color(0xFF1A212A);
  static const accent = Ucs.water;

  static const double scadaW = 72;
  static const double plcW = 78;
  static const double valueW = 140;
  static const double timeW = 92;
  static const double gap = 12;

  static final radius = BorderRadius.circular(Ucs.radiusCard);

  static final panelDecoration = BoxDecoration(
    color: panelBg,
    borderRadius: radius,
    border: Border.all(color: Ucs.border),
    boxShadow: const [
      BoxShadow(
        color: Color(0x99000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );
}

class TextStyles {
  static final header = Ucs.t11(
    w: FontWeight.w600,
  ).copyWith(fontSize: 13, letterSpacing: .4);

  static final cell = Ucs.t15(w: FontWeight.w500).copyWith(height: 1.0);

  static final value = Ucs.t15(color: PanelStyle.accent).copyWith(height: 1.0);
}
