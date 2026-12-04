import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// "Smart invert": dao do sang nhung giu sac do (invert + hue-rotate 180 do),
/// co nen tuong phan.
///
/// out = 255 - k * H*c, voi H la ma tran hue-rotate(180deg) chuan CSS (moi
/// hang tong = 1, H*H = I) va k = [kSmartInvertContrast] < 1: dao thang (k = 1)
/// bien chu #E6EDF3 thanh gan den tuyen #0D141A tren nen gan trang -> chu
/// trong rat dam / gat. Voi k = 0.88 chu thanh xam than, nen gan nhu khong doi.
///
/// Vi du: nen #0B0F14 -> #EFF3F7, chu #E6EDF3 -> #2A3036, xam #9AA4B2 ->
/// #68717D, do #F26D6D -> giu do, xanh nuoc #38BDF8 -> xanh dam hon.
// 0.84 -> 0.88: chu dam hon mot chut cho TV (xem xa), van khong den tuyen.
const double kSmartInvertContrast = 0.88;

// H = hue-rotate(180deg)
const List<List<double>> _hue180 = [
  [-0.574, 1.430, 0.144],
  [0.426, 0.430, 0.144],
  [0.426, 1.430, -0.856],
];

List<double> _matrix(double scale, double offset) => <double>[
  for (final row in _hue180) ...[for (final v in row) -scale * v, 0, offset],
  0, 0, 0, 1, 0,
];

/// Bo loc o goc app (che do sang): out = 255 - k * H*c.
final List<double> kSmartInvertMatrix = _matrix(kSmartInvertContrast, 255);

/// Nghich dao cua [kSmartInvertMatrix]: out = 255/k - H*c/k. Dung cho
/// ThemeFilterExempt (ap truoc bo loc goc -> anh / canh giu mau goc; mau qua
/// toi co the bi cat nhe o 255 truoc khi qua bo loc goc).
final List<double> kSmartInvertInverseMatrix = _matrix(
  1 / kSmartInvertContrast,
  255 / kSmartInvertContrast,
);

final ColorFilter _smartInvert = ColorFilter.matrix(kSmartInvertMatrix);
final ColorFilter _smartInvertInverse = ColorFilter.matrix(kSmartInvertInverseMatrix);

/// Ap [kSmartInvertMatrix] (hoac [kSmartInvertInverseMatrix] khi [inverse])
/// cho [child] khi [enabled].
///
/// Khac `ColorFiltered`: khi tat thi ve thang child (khong tao layer offscreen)
/// va bat / tat khong doi cau truc cay widget -> khong mat state cua con.
class SmartInvertFilter extends SingleChildRenderObjectWidget {
  const SmartInvertFilter({
    super.key,
    required this.enabled,
    this.inverse = false,
    super.child,
  });

  final bool enabled;

  /// true = nghich dao cua bo loc goc (ThemeFilterExempt).
  final bool inverse;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderSmartInvert(enabled, inverse: inverse);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSmartInvert renderObject,
  ) {
    renderObject
      ..enabled = enabled
      ..inverse = inverse;
  }
}

class RenderSmartInvert extends RenderProxyBox {
  RenderSmartInvert(this._enabled, {bool inverse = false}) : _inverse = inverse;

  bool _enabled;
  bool _inverse;

  set inverse(bool value) {
    if (value == _inverse) return;
    _inverse = value;
    markNeedsPaint();
  }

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
      _inverse ? _smartInvertInverse : _smartInvert,
      super.paint,
      oldLayer: layer as ColorFilterLayer?,
    );
  }
}
