import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/theme/theme_filter_exempt.dart';
import '../helpers/map_geometry_helper.dart';
import '../models/box_current_info.dart';
import '../models/fac_box_view_data.dart';
import '../models/fac_detail_callbacks.dart';
import '../models/group_frame_types.dart';
import '../models/panel_rank_info.dart';
import '../widgets/group_frame.dart';
import '../widgets/hover_box_panel.dart';
import 'scada_style.dart';

class FacOverlayMap extends StatefulWidget {
  final String facId;

  final List<String> boxIds;

  final Map<String, FacBoxViewData> boxesById;

  // ✅ thêm
  final Map<String, PanelRankInfo> panelRanks;

  /// Dòng điện hiện tại theo box_id upper-case (/api/utility/box-current).
  final Map<String, BoxCurrentInfo> boxCurrents;

  final Map<String, Offset> groupLayout;

  final Map<String, ArrowDirection> directions;

  final Map<String, Color> colors;

  final bool editMode;

  final String? editingBoxId;

  final ValueChanged<String?> onPickEditingBox;

  final UpdateGroupPosition onUpdateGroupPosition;

  /// Yêu cầu hiện 1 box từ bên ngoài (click hàng By panel, bảng current…).
  /// Mỗi lần click tăng [focusSerial] -> map mở box [focusBoxId], đưa vào
  /// giữa khung và nháy sáng (click lại cùng box vẫn chạy lại).
  final String? focusBoxId;
  final int focusSerial;

  /// Box đang mở trên map thay đổi (null = đóng) -> để tô sáng hàng ở list.
  final ValueChanged<String?>? onSelectedBoxChanged;

  /// true: bảng signal nổi trên map (cũ). false: map chỉ chọn + báo ra
  /// ngoài, bảng do cha hiện cạnh map; map vẫn kéo / zoom được.
  final bool inlineDetail;

  const FacOverlayMap({
    super.key,
    required this.facId,
    required this.boxIds,
    required this.boxesById,

    // ✅
    required this.panelRanks,

    this.boxCurrents = const {},

    required this.groupLayout,
    required this.directions,
    required this.colors,
    required this.editMode,
    required this.editingBoxId,
    required this.onPickEditingBox,
    required this.onUpdateGroupPosition,
    this.focusBoxId,
    this.focusSerial = 0,
    this.onSelectedBoxChanged,
    this.inlineDetail = true,
  });

  @override
  State<FacOverlayMap> createState() {
    return _FacOverlayMapState();
  }
}

class _FacOverlayMapState extends State<FacOverlayMap>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();

  late final AnimationController _panController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Animation<Matrix4>? _panAnimation;

  /// Box đang nháy sáng + số lần (đổi số -> chạy lại hiệu ứng).
  String? _pulseBoxId;
  int _pulseSerial = 0;

  /// Kích thước vùng map + vùng ảnh ở lần layout gần nhất (để tính pan).
  Size? _lastContainerSize;
  Rect? _lastImageRect;

  final FocusNode _focusNode = FocusNode();

  Size _imageSize = ScadaStyle.imageFallbackSize;

  bool _imageReady = false;

  /// Box ID đang được click để mở table.
  String? _selectedBoxId;

  String get _imagePath {
    return 'assets/images/'
        '${widget.facId.toLowerCase()}.png';
  }

  /// Khung ngoai (vien, bo goc, tieu de) do _MapCard dam nhan; o day chi
  /// la nen toi phang cho anh mat bang.
  BoxDecoration get _mapDecoration {
    return const BoxDecoration(color: Color(0xFF0B0F14));
  }

  @override
  void initState() {
    super.initState();

    _panController.addListener(() {
      final animation = _panAnimation;
      if (animation != null) {
        _transformController.value = animation.value;
      }
    });

    _loadImageSize();

    if (widget.focusSerial > 0 && widget.focusBoxId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusBox(widget.focusBoxId!);
      });
    }
  }

  @override
  void didUpdateWidget(covariant FacOverlayMap oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.facId != widget.facId) {
      _resetMap();
      _loadImageSize();
      return;
    }

    // focusSerial đổi: focusBoxId != null -> mở box; null -> đóng (nút X).
    if (oldWidget.focusSerial != widget.focusSerial && !widget.editMode) {
      final focusBoxId = widget.focusBoxId;
      if (focusBoxId == null) {
        _closeTable();
      } else {
        _focusBox(focusBoxId);
      }
      return;
    }

    /*
     * Khi chuyển sang edit mode,
     * đóng table đang mở.
     */
    if (widget.editMode && _selectedBoxId != null) {
      _closeTable();
      return;
    }

    /*
     * Nếu dữ liệu refresh làm mất Box ID đang chọn,
     * đóng table.
     */
    final selectedBoxId = _selectedBoxId;

    if (selectedBoxId != null && !widget.boxesById.containsKey(selectedBoxId)) {
      _closeTable();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _panController.dispose();
    _transformController.dispose();

    super.dispose();
  }

  // ============================================================
  // IMAGE
  // ============================================================

  Future<void> _loadImageSize() async {
    final requestedFacId = widget.facId;
    final requestedImagePath = _imagePath;

    final provider = AssetImage(requestedImagePath);

    final completer = Completer<ImageInfo>();

    final stream = provider.resolve(const ImageConfiguration());

    late final ImageStreamListener listener;

    listener = ImageStreamListener(
      (info, _) {
        stream.removeListener(listener);

        if (!completer.isCompleted) {
          completer.complete(info);
        }
      },
      onError: (error, stackTrace) {
        stream.removeListener(listener);

        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    );

    stream.addListener(listener);

    try {
      final info = await completer.future;

      if (!mounted) {
        return;
      }

      if (widget.facId != requestedFacId || _imagePath != requestedImagePath) {
        return;
      }

      setState(() {
        _imageSize = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );

        _imageReady = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      if (widget.facId != requestedFacId) {
        return;
      }

      debugPrint(
        '[FacOverlayMap] '
        'Load image size error: $error',
      );

      setState(() {
        _imageSize = ScadaStyle.imageFallbackSize;

        _imageReady = true;
      });
    }
  }

  void _resetMap() {
    _panController.stop();
    _notifySelected(null);

    setState(() {
      _selectedBoxId = null;
      _pulseBoxId = null;

      _imageReady = false;
      _imageSize = ScadaStyle.imageFallbackSize;

      _transformController.value = Matrix4.identity();
    });
  }

  // ============================================================
  // BOX DATA
  // ============================================================

  FacBoxViewData? _boxOf(String boxId) {
    return widget.boxesById[boxId];
  }

  Offset _boxPosition(String boxId) {
    final savedPosition = widget.groupLayout[boxId];

    if (savedPosition != null) {
      return savedPosition;
    }

    return MapGeometryHelper.autoPlace(widget.boxIds.indexOf(boxId));
  }

  // ============================================================
  // TABLE
  // ============================================================

  void _toggleTable(String boxId) {
    if (widget.editMode) {
      return;
    }

    final box = _boxOf(boxId);

    if (box == null || box.signals.isEmpty) {
      return;
    }

    final next = _selectedBoxId == boxId ? null : boxId;

    setState(() {
      _selectedBoxId = next;
    });

    _notifySelected(next);
  }

  void _closeTable() {
    if (_selectedBoxId == null) {
      return;
    }

    setState(() {
      _selectedBoxId = null;
    });

    _notifySelected(null);
  }

  /// Báo ra ngoài sau frame (có thể đang ở giữa build/didUpdateWidget).
  void _notifySelected(String? boxId) {
    final cb = widget.onSelectedBoxChanged;
    if (cb == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) cb(boxId);
    });
  }

  // ============================================================
  // FOCUS TỪ BÊN NGOÀI (click hàng list / bảng)
  // ============================================================

  String? _resolveBoxId(String boxId) {
    final key = boxId.trim().toUpperCase();
    for (final id in widget.boxIds) {
      if (id.trim().toUpperCase() == key) return id;
    }
    return null;
  }

  void _focusBox(String rawBoxId) {
    final boxId = _resolveBoxId(rawBoxId);
    if (boxId == null) return;

    final box = _boxOf(boxId);
    final hasSignals = box != null && box.signals.isNotEmpty;

    setState(() {
      // Mở luôn bảng live signal của box (nếu có signal).
      _selectedBoxId = hasSignals ? boxId : null;
      _pulseBoxId = boxId;
      _pulseSerial++;
    });

    // Box chưa có signal vẫn nháy + giữ highlight hàng ở list.
    _notifySelected(boxId);
    _panToBox(boxId);
  }

  /// Đang zoom: đưa box vào giữa khung, giữ mức zoom. Không zoom: giữ nguyên.
  void _panToBox(String boxId) {
    final size = _lastContainerSize;
    final imageRect = _lastImageRect;
    if (size == null || imageRect == null) return;

    final current = _transformController.value;
    final scale = current.getMaxScaleOnAxis();
    if (scale <= 1.001) {
      if (current != Matrix4.identity()) _animateTo(Matrix4.identity());
      return;
    }

    final pos = _boxPosition(boxId);
    final point = Offset(
      imageRect.left + pos.dx * imageRect.width,
      imageRect.top + pos.dy * imageRect.height,
    );

    double clampAxis(double t, double extent) {
      final min = extent - extent * scale;
      return t.clamp(min, 0.0);
    }

    final tx = clampAxis(size.width / 2 - point.dx * scale, size.width);
    final ty = clampAxis(size.height / 2 - point.dy * scale, size.height);

    _animateTo(
      Matrix4.identity()
        ..translateByDouble(tx, ty, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
    );
  }

  void _animateTo(Matrix4 target) {
    _panAnimation =
        Matrix4Tween(
          begin: _transformController.value.clone(),
          end: target,
        ).animate(
          CurvedAnimation(parent: _panController, curve: Curves.easeOutCubic),
        );

    _panController.forward(from: 0);
  }

  void _handleMapTap() {
    _focusNode.requestFocus();

    if (!widget.editMode) {
      _closeTable();
    }
  }

  // ============================================================
  // KEYBOARD
  // ============================================================

  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape &&
        _selectedBoxId != null) {
      _closeTable();

      return KeyEventResult.handled;
    }

    if (!widget.editMode) {
      return KeyEventResult.ignored;
    }

    final boxId = widget.editingBoxId;

    if (boxId == null) {
      return KeyEventResult.ignored;
    }

    final direction = _keyboardDirection(event.logicalKey);

    if (direction == Offset.zero) {
      return KeyEventResult.ignored;
    }

    final currentPosition = _boxPosition(boxId);

    final nextPosition = MapGeometryHelper.clampPosition(
      currentPosition + direction * _keyboardStep(),
    );

    /*
     * Callback vẫn dùng tên boxDeviceId
     * vì typedef cũ chưa đổi.
     * Giá trị thực tế là boxId.
     */
    unawaited(
      widget.onUpdateGroupPosition(boxDeviceId: boxId, position: nextPosition),
    );

    return KeyEventResult.handled;
  }

  double _keyboardStep() {
    if (HardwareKeyboard.instance.isAltPressed) {
      return .002;
    }

    if (HardwareKeyboard.instance.isShiftPressed) {
      return .02;
    }

    return .008;
  }

  Offset _keyboardDirection(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowUp) {
      return const Offset(0, -1);
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      return const Offset(0, 1);
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      return const Offset(-1, 0);
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      return const Offset(1, 0);
    }

    return Offset.zero;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _mapDecoration,
      clipBehavior: Clip.hardEdge,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        child: _imageReady ? _buildMapContent() : const _MapImageLoading(),
      ),
    );
  }

  Widget _buildMapContent() {
    return LayoutBuilder(
      key: ValueKey('map-${widget.facId}'),
      builder: (context, constraints) {
        final containerSize = Size(constraints.maxWidth, constraints.maxHeight);

        final imageRect = MapGeometryHelper.containRect(
          containerSize,
          _imageSize,
        );

        final localImageRect = Rect.fromLTWH(
          0,
          0,
          imageRect.width,
          imageRect.height,
        );
        // Bảng nổi che map -> khoá kéo/zoom. Bảng ở ngoài -> không khoá.
        final tableOpened = widget.inlineDetail && _selectedBoxId != null;

        _lastContainerSize = containerSize;
        _lastImageRect = imageRect;

        return Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: (_, event) {
            return _handleKeyEvent(event);
          },
          child: InteractiveViewer(
            transformationController: _transformController,
            minScale: .8,
            maxScale: 5,
            trackpadScrollCausesScale: false,
            panEnabled: !widget.editMode && !tableOpened,
            scaleEnabled: !widget.editMode && !tableOpened,

            child: SizedBox(
              width: containerSize.width,
              height: containerSize.height,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleMapTap,
                    ),
                  ),

                  Positioned.fromRect(
                    rect: imageRect,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleMapTap,
                      child: ThemeFilterExempt(
                        child: Image.asset(
                          _imagePath,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),

                  /*
                   * Overlay chỉ nằm trong vùng ảnh.
                   */
                  Positioned.fromRect(
                    rect: imageRect,
                    child: ClipRect(
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          for (final boxId in _paintOrder())
                            _buildBoxFrame(
                              boxId: boxId,
                              imageRect: localImageRect,
                            ),
                        ],
                      ),
                    ),
                  ),

                  _buildSelectedTable(imageRect),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Box đang chọn / đang nháy vẽ sau cùng để nằm trên các nhãn khác.
  List<String> _paintOrder() {
    final top = {
      if (_pulseBoxId != null) _pulseBoxId!,
      if (_selectedBoxId != null) _selectedBoxId!,
    };
    if (top.isEmpty) return widget.boxIds;

    return [
      ...widget.boxIds.where((id) => !top.contains(id)),
      ...widget.boxIds.where(top.contains),
    ];
  }

  PanelRankInfo? _rankOf(String boxId) {
    return widget.panelRanks[boxId.trim().toUpperCase()];
  }

  // ============================================================
  // BOX FRAME
  // ============================================================

  Widget _buildBoxFrame({required String boxId, required Rect imageRect}) {
    final box = _boxOf(boxId);

    if (box == null) {
      return const SizedBox.shrink();
    }

    final position = _boxPosition(boxId);

    final isTableSelected = _selectedBoxId == boxId;

    // ============================================================
    // RANK TỪ CÙNG DATA VỚI BAR CHART
    // ============================================================

    final rankInfo = _rankOf(boxId);

    final current = widget.boxCurrents[boxId.trim().toUpperCase()];

    return Positioned(
      // Key: thứ tự vẽ đổi (_paintOrder) mà state nhãn không bị tráo.
      key: ValueKey('box-$boxId'),
      left: position.dx * imageRect.width,

      top: position.dy * imageRect.height,

      child: MouseRegion(
        cursor: widget.editMode
            ? SystemMouseCursors.move
            : SystemMouseCursors.click,

        child: _FocusPulse(
          trigger: _pulseBoxId == boxId ? _pulseSerial : 0,
          child: GroupFrame(
            boxDeviceId: box.boxId,

            scadaText: box.scadaText,

            cate: box.primaryCategory,

            // ================================================
            // RANK
            // ================================================
            rank: rankInfo?.rank,

            value: rankInfo?.value,

            unit: rankInfo?.unit,

            boxColor: widget.colors[boxId],

            current: current,

            // Quá dòng định mức (>= alarm_pct): nhãn nhấp nháy đỏ.
            hasAlarm: current?.isAlarm ?? false,

            groupPos01: position,

            parentSize: imageRect.size,

            editMode: widget.editMode,

            isEditing: widget.editMode
                ? widget.editingBoxId == boxId
                : isTableSelected,

            direction: widget.directions[boxId] ?? ArrowDirection.right,

            onTap: () {
              _focusNode.requestFocus();

              if (widget.editMode) {
                widget.onPickEditingBox(boxId);

                return;
              }

              _toggleTable(boxId);
            },

            onDragGroup01: widget.editMode
                ? (newPosition) {
                    return widget.onUpdateGroupPosition(
                      boxDeviceId: boxId,

                      position: newPosition,
                    );
                  }
                : null,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SELECTED TABLE
  // ============================================================

  Widget _buildSelectedTable(Rect imageRect) {
    final boxId = _selectedBoxId;

    if (boxId == null || widget.editMode || !widget.inlineDetail) {
      return const SizedBox.shrink();
    }

    final box = _boxOf(boxId);

    if (box == null || box.signals.isEmpty) {
      return const SizedBox.shrink();
    }

    return HoverBoxPanel(
      /*
       * Header hiển thị Box ID.
       */
      boxId: box.boxId,

      scadaId: box.scadaText,

      imageRect: imageRect,

      pos01: _boxPosition(boxId),

      /*
       * Toàn bộ signal từ các Box Device
       * nằm trong cùng Box ID.
       */
      rows: box.signals,

      category: box.primaryCategory,

      onEnterPanel: () {},
      onExitPanel: () {},
    );
  }
}

// ============================================================
// FOCUS PULSE
//
// Nháy sáng nhãn box 3 lần khi được chọn từ list (trigger đổi, > 0).
// Ngoài lúc chạy hiệu ứng: chỉ trả child, không tốn repaint.
// ============================================================

class _FocusPulse extends StatefulWidget {
  final int trigger;
  final Widget child;

  const _FocusPulse({required this.trigger, required this.child});

  @override
  State<_FocusPulse> createState() => _FocusPulseState();
}

class _FocusPulseState extends State<_FocusPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  static const Color _glow = Color(0xFFFFE082);

  @override
  void initState() {
    super.initState();
    if (widget.trigger > 0) _controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant _FocusPulse oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.trigger > 0 && widget.trigger != oldWidget.trigger) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        final active = _controller.isAnimating && t > 0 && t < 1;

        // 3 nhịp: 0 -> 1 -> 0, tắt dần.
        final wave = active
            ? (1 - (t * 3 % 1 * 2 - 1).abs()) * (1 - t * .5)
            : 0.0;

        // Giữ nguyên cấu trúc cây (không return child trần) để GroupFrame
        // không bị tạo lại state khi hiệu ứng bắt đầu / kết thúc.
        return Transform.scale(
          scale: 1 + .12 * wave,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: wave <= 0
                  ? const []
                  : [
                      BoxShadow(
                        color: _glow.withValues(alpha: .85 * wave),
                        blurRadius: 18 * wave + 2,
                        spreadRadius: 4 * wave,
                      ),
                    ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _MapImageLoading extends StatelessWidget {
  const _MapImageLoading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      key: ValueKey('map-loading'),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
