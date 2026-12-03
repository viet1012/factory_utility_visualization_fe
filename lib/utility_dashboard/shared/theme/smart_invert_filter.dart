import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// "Smart invert": dao do sang nhung giu sac do (invert + hue-rotate 180 do).
///
/// out = 255 - H*c, voi H la ma tran hue-rotate(180deg) chuan CSS. Moi hang
/// cua H co tong = 1 nen mau xam chi bi dao sang/toi; H*H = I nen bo loc la
/// nghich dao cua chinh no (ap 2 lan = mau goc, tru phan bi cat o 0 / 255).
///
/// Vi du: nen #0B0F14 -> #EDF1F6, chu #E6EDF3 -> #0D141A, do #F26D6D ->
/// #DE5959, xanh nuoc #38BDF8 -> #0072AD (accent tu dong dam hon tren nen
/// sang).
const List<double> kSmartInvertMatrix = <double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0, //
];

const ColorFilter _smartInvert = ColorFilter.matrix(kSmartInvertMatrix);

/// Ap [kSmartInvertMatrix] cho [child] khi [enabled].
///
/// Khac `ColorFiltered`: khi tat thi ve thang child (khong tao layer offscreen)
/// va bat / tat khong doi cau truc cay widget -> khong mat state cua con.
class SmartInvertFilter extends SingleChildRenderObjectWidget {
  const SmartInvertFilter({super.key, required this.enabled, super.child});

  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderSmartInvert(enabled);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSmartInvert renderObject,
  ) {
    renderObject.enabled = enabled;
  }
}

class RenderSmartInvert extends RenderProxyBox {
  RenderSmartInvert(this._enabled);

  bool _enabled;

  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _enabled && child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_enabled || child == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }

    layer = context.pushColorFilter(
      offset,
      _smartInvert,
      super.paint,
      oldLayer: layer as ColorFilterLayer?,
    );
  }
}
