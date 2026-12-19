import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// Finger / stylus / mouse signature pad that exports PNG bytes in memory so
/// the signature can be encrypted directly with AES-256-GCM.
///
/// * Returns a 1200 x 600 px white-background PNG (always the same size and
///   2:1 shape, on every phone, tablet and orientation), or `null` if the user
///   cancelled.
/// * Nothing is written to disk. All ink points are wiped from memory when the
///   dialog closes.
class SignaturePadDialog extends StatefulWidget {
  const SignaturePadDialog({super.key});

  static Future<Uint8List?> show(BuildContext context) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => const SignaturePadDialog(),
    );
  }

  @override
  State<SignaturePadDialog> createState() => _SignaturePadDialogState();
}

class _SignaturePadDialogState extends State<SignaturePadDialog> {
  /// Pen width as a fraction of the canvas width (about 3.2 px on a 320 px pad).
  /// All ink is stored in "unit space" (x: 0..1, y: 0..0.5), so it scales
  /// perfectly on rotation, resize and export.
  static const double _baseWidth = 3.2 / 320;

  static const int _exportWidth = 1200;
  static const int _exportHeight = 600;

  static const List<_InkOption> _inkOptions = <_InkOption>[
    _InkOption(Color(0xFF0B1220), 'काला', 'Black'),
    _InkOption(Color(0xFF1D4ED8), 'नीला', 'Blue'),
    _InkOption(SaakhColors.accentTealDark, 'हरा-नीला', 'Teal'),
  ];

  final _InkController _ink = _InkController();

  Color _inkColor = _inkOptions.first.color;
  int? _activePointer;
  Duration _lastTime = Duration.zero;
  bool _saving = false;

  @override
  void dispose() {
    _ink.dispose(); // also wipes all stroke points from memory
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Pointer input (Listener = instant ink, no touch-slop delay, stylus aware)
  // ---------------------------------------------------------------------------

  Offset _toUnit(Offset local, double canvasWidth) {
    return Offset(
      (local.dx / canvasWidth).clamp(0.0, 1.0).toDouble(),
      (local.dy / canvasWidth).clamp(0.0, 0.5).toDouble(),
    );
  }

  void _onPointerDown(PointerDownEvent e, double canvasWidth) {
    if (_saving || _activePointer != null) return; // ignore 2nd finger / palm
    if (e.kind == ui.PointerDeviceKind.mouse && e.buttons != kPrimaryButton) {
      return;
    }
    _ink.begin(_toUnit(e.localPosition, canvasWidth), _baseWidth, _inkColor);
    if (_ink.isDrawing) {
      _activePointer = e.pointer;
      _lastTime = e.timeStamp;
    }
  }

  void _onPointerMove(PointerMoveEvent e, double canvasWidth) {
    if (e.pointer != _activePointer) return;
    final Offset? last = _ink.lastPoint;
    if (last == null) return;

    final Offset p = _toUnit(e.localPosition, canvasWidth);
    final double distPx = (p - last).distance * canvasWidth;
    if (distPx < 0.6) return; // skip jitter / duplicate points

    final double dtMs =
        math.max(1.0, (e.timeStamp - _lastTime).inMicroseconds / 1000.0);
    _lastTime = e.timeStamp;

    _ink.extend(p, _targetWidth(e, distPx, dtMs));
  }

  void _onPointerEnd(PointerEvent e) {
    if (e.pointer != _activePointer) return;
    _activePointer = null;
    _ink.end();
  }

  /// Stylus: thicker with pressure. Finger / mouse: thinner when moving fast,
  /// like a real pen.
  double _targetWidth(PointerMoveEvent e, double distPx, double dtMs) {
    final bool stylus = e.kind == ui.PointerDeviceKind.stylus ||
        e.kind == ui.PointerDeviceKind.invertedStylus;
    double factor;
    if (stylus && e.pressureMax > e.pressureMin) {
      final double n = ((e.pressure - e.pressureMin) /
              (e.pressureMax - e.pressureMin))
          .clamp(0.0, 1.0)
          .toDouble();
      factor = 0.6 + 0.8 * n;
    } else {
      final double speed = distPx / dtMs; // px per ms
      final double n = (speed / 2.2).clamp(0.0, 1.0).toDouble();
      factor = 1.25 - 0.65 * n;
    }
    return _baseWidth * factor;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _undo() {
    if (_saving) return;
    if (_ink.undo()) HapticFeedback.selectionClick();
  }

  void _clear() {
    if (_saving || !_ink.hasInk) return;
    HapticFeedback.mediumImpact();
    _ink.clear();
  }

  void _cancel() {
    if (_saving) return;
    Navigator.of(context).pop();
  }

  void _selectInk(Color color) {
    if (color == _inkColor) return;
    HapticFeedback.selectionClick();
    setState(() => _inkColor = color);
  }

  Future<void> _save() async {
    if (_saving || !_ink.canSave) return; // blocks double-tap (double pop crash)
    setState(() => _saving = true);
    try {
      final Uint8List? bytes = await _exportPng();
      if (!mounted) return;
      if (bytes == null) {
        setState(() => _saving = false);
        return;
      }
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(bytes);
    } catch (_) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Uint8List?> _exportPng() async {
    if (!_ink.canSave) return null;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _exportWidth.toDouble(), _exportHeight.toDouble()),
      Paint()..color = Colors.white,
    );
    canvas.save();
    canvas.scale(_exportWidth.toDouble());
    _paintInk(canvas, _ink.strokes);
    canvas.restore();

    final ui.Picture picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(_exportWidth, _exportHeight);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      return Uint8List.sublistView(data);
    } finally {
      // Free native memory (images and pictures are NOT garbage collected fast).
      image?.dispose();
      picture.dispose();
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  String _tr(String hi, String en) {
    return Localizations.localeOf(context).languageCode == 'hi' ? hi : en;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return PopScope(
      canPop: !_saving,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
          const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        },
        child: Focus(
          autofocus: true,
          child: Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.draw_rounded, color: scheme.primary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            l10n.digitalSignatureTitle,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.digitalSignatureHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // The pad shrinks automatically in landscape / small windows
                    // instead of overflowing.
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final double maxW = constraints.maxWidth;
                          final double maxH = constraints.maxHeight.isFinite
                              ? constraints.maxHeight
                              : maxW / 2;
                          final double w =
                              math.min(maxW, math.max(160.0, maxH * 2));
                          return Align(
                            heightFactor: 1,
                            child: _buildPad(w, l10n),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListenableBuilder(
                      listenable: _ink,
                      builder: (context, _) => Row(
                        children: [
                          for (final _InkOption option in _inkOptions)
                            _InkSwatch(
                              color: option.color,
                              selected: option.color == _inkColor,
                              label: _tr(option.hi, option.en),
                              onTap: () => _selectInk(option.color),
                            ),
                          const Spacer(),
                          IconButton(
                            tooltip: _tr('पूर्ववत करें', 'Undo'),
                            onPressed: _ink.hasInk && !_ink.isDrawing && !_saving
                                ? _undo
                                : null,
                            icon: const Icon(Icons.undo_rounded),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListenableBuilder(
                      listenable: _ink,
                      builder: (context, _) => Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            onPressed:
                                _ink.hasInk && !_saving ? _clear : null,
                            child: Text(l10n.clearBtn),
                          ),
                          TextButton(
                            onPressed: _saving ? null : _cancel,
                            child: Text(l10n.cancelBtn),
                          ),
                          FilledButton(
                            onPressed:
                                _ink.canSave && !_saving ? _save : null,
                            child: _saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                    ),
                                  )
                                : Text(l10n.saveBtn),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPad(double width, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final Widget surface = MouseRegion(
      cursor: SystemMouseCursors.precise,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _onPointerDown(e, width),
        onPointerMove: (e) => _onPointerMove(e, width),
        onPointerUp: _onPointerEnd,
        onPointerCancel: _onPointerEnd,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: CustomPaint(painter: _GuidePainter())),
            ListenableBuilder(
              listenable: _ink,
              builder: (context, _) => AnimatedOpacity(
                opacity: _ink.hasInk ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: const Center(
                  child: Icon(
                    Icons.draw_outlined,
                    size: 44,
                    color: Color(0x260F2229),
                  ),
                ),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: _InkPainter(_ink))),
          ],
        ),
      ),
    );

    return Semantics(
      label: l10n.digitalSignatureTitle,
      child: SizedBox(
        width: width,
        height: width / 2,
        child: ListenableBuilder(
          listenable: _ink,
          child: surface,
          builder: (context, child) => AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white, // paper is always white (PNG is white too)
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _ink.isDrawing ? scheme.primary : scheme.outlineVariant,
                width: _ink.isDrawing ? 2 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Ink model
// =============================================================================

class _InkPoint {
  const _InkPoint(this.offset, this.width);

  /// Position in unit space (x: 0..1, y: 0..0.5).
  final Offset offset;

  /// Pen width in unit space.
  final double width;
}

class _Stroke {
  _Stroke(this.color);

  final Color color;
  final List<_InkPoint> points = <_InkPoint>[];
  double length = 0;
}

class _InkController extends ChangeNotifier {
  /// Safety cap so a stuck pointer can never eat all memory.
  static const int _maxPoints = 15000;

  /// A signature must be longer than a dot (about 13 px on a 320 px pad).
  static const double _minSignatureLength = 0.04;

  final List<_Stroke> strokes = <_Stroke>[];
  _Stroke? _current;
  int _pointCount = 0;
  double _totalLength = 0;

  bool get hasInk => strokes.isNotEmpty;
  bool get isDrawing => _current != null;
  bool get canSave => _current == null && _totalLength >= _minSignatureLength;
  Offset? get lastPoint => _current?.points.last.offset;

  void begin(Offset p, double width, Color color) {
    if (_pointCount >= _maxPoints) return;
    final _Stroke stroke = _Stroke(color)..points.add(_InkPoint(p, width));
    strokes.add(stroke);
    _current = stroke;
    _pointCount++;
    notifyListeners();
  }

  void extend(Offset p, double rawWidth) {
    final _Stroke? stroke = _current;
    if (stroke == null || _pointCount >= _maxPoints) return;
    final _InkPoint prev = stroke.points.last;
    final double segment = (p - prev.offset).distance;
    final double width = prev.width * 0.65 + rawWidth * 0.35; // smooth width
    stroke.points.add(_InkPoint(p, width));
    stroke.length += segment;
    _totalLength += segment;
    _pointCount++;
    notifyListeners();
  }

  void end() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  bool undo() {
    if (_current != null || strokes.isEmpty) return false;
    final _Stroke removed = strokes.removeLast();
    _pointCount = math.max(0, _pointCount - removed.points.length);
    _totalLength = math.max(0, _totalLength - removed.length);
    notifyListeners();
    return true;
  }

  void clear() {
    strokes.clear();
    _current = null;
    _pointCount = 0;
    _totalLength = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    strokes.clear();
    _current = null;
    super.dispose();
  }
}

class _InkOption {
  const _InkOption(this.color, this.hi, this.en);

  final Color color;
  final String hi;
  final String en;
}

// =============================================================================
// Painting (the same code draws the live pad AND the exported PNG)
// =============================================================================

/// Draws strokes given in unit space. The caller scales the canvas by the
/// target width first, so strokes stay perfectly proportional at any size.
void _paintInk(Canvas canvas, List<_Stroke> strokes) {
  final Paint line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  final Paint dot = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  for (final _Stroke stroke in strokes) {
    final List<_InkPoint> pts = stroke.points;
    if (pts.isEmpty) continue;

    // A single tap is drawn as a dot (the old code silently dropped it).
    if (pts.length == 1) {
      dot.color = stroke.color;
      canvas.drawCircle(pts.first.offset, pts.first.width / 2, dot);
      continue;
    }

    line.color = stroke.color;
    final int n = pts.length;
    Offset mid(int i) => Offset.lerp(pts[i].offset, pts[i + 1].offset, 0.5)!;

    // Smooth curve: quadratic Beziers between segment midpoints.
    line.strokeWidth = pts.first.width;
    canvas.drawLine(pts.first.offset, mid(0), line);

    for (int k = 1; k < n - 1; k++) {
      line.strokeWidth = pts[k].width;
      final Offset from = mid(k - 1);
      final Offset to = mid(k);
      final Offset control = pts[k].offset;
      final Path path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
      canvas.drawPath(path, line);
    }

    line.strokeWidth = pts.last.width;
    canvas.drawLine(mid(n - 2), pts.last.offset, line);
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.controller) : super(repaint: controller);

  final _InkController controller;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width);
    _paintInk(canvas, controller.strokes);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) =>
      oldDelegate.controller != controller;
}

/// Faint signing line and ✕ mark. Visual help only, never exported.
class _GuidePainter extends CustomPainter {
  const _GuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final double y = size.height * 0.72;
    canvas.drawLine(Offset(20, y), Offset(size.width - 20, y), paint);

    const double s = 6;
    final double cx = 28;
    final double cy = y - 14;
    canvas.drawLine(Offset(cx - s, cy - s), Offset(cx + s, cy + s), paint);
    canvas.drawLine(Offset(cx - s, cy + s), Offset(cx + s, cy - s), paint);
  }

  @override
  bool shouldRepaint(covariant _GuidePainter oldDelegate) => false;
}

// =============================================================================
// Ink color swatch
// =============================================================================

class _InkSwatch extends StatelessWidget {
  const _InkSwatch({
    required this.color,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double size = selected ? 34 : 30;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48, // comfortable 48 px touch target
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  width: selected ? 3 : 1.5,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
