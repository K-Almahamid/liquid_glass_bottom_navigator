import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'glisse_motion_prototype.dart';

/// Visual mode for the isolated Glisse comparison lab.
enum GlissePrototypeVisualMode {
  motionOnly,
  opticalTabContent,
  opticalBackdrop,
  combinedOpticalLens,
}

/// Shader debug views exposed by the comparison lab.
enum GlisseOpticalDebugMode { none, coverage, displacement, normal }

/// Pure optical state mapping shared by the painter and tests.
class GlisseOpticalUniformState {
  const GlisseOpticalUniformState({
    required this.selectionX,
    required this.lift,
    required this.devicePixelRatio,
    required this.lensSize,
    required this.depth,
    required this.dispersion,
  });

  final double selectionX;
  final double lift;
  final double devicePixelRatio;
  final Size lensSize;
  final double depth;
  final double dispersion;

  double get clampedLift => lift.clamp(0.0, 1.0).toDouble();

  Size get scaledLensSize => lensSize * devicePixelRatio;

  double get opticalStrength => clampedLift * depth;

  double get rimIntensity => 0.18 + 0.42 * clampedLift;
}

/// Explicit example-only contract for a bounded live scene source.
///
/// Flutter does not expose arbitrary pixels from an already-composited scene
/// to a Dart widget. The prototype therefore owns a small scene renderer and
/// invalidates it explicitly when this descriptor changes.
class GlisseBackdropSpec {
  const GlisseBackdropSpec({
    required this.phase,
    required this.scrollOffset,
    required this.dark,
    required this.version,
  });

  final double phase;
  final double scrollOffset;
  final bool dark;
  final int version;

  String get cacheKey =>
      'phase=${phase.toStringAsFixed(3)}:scroll=${scrollOffset.toStringAsFixed(2)}:'
      'dark=$dark:version=$version';
}

class GlisseOpticalDiagnostics {
  const GlisseOpticalDiagnostics({
    required this.captureCount,
    required this.captureFrequencyHz,
    required this.textureSize,
    required this.estimatedBytes,
  });

  final int captureCount;
  final double captureFrequencyHz;
  final Size textureSize;
  final int estimatedBytes;
}

/// Maps a logical source point into a bounded physical source texture.
Offset mapOpticalSourcePixel({
  required Offset localPoint,
  required Offset sourceOrigin,
  required double devicePixelRatio,
  required Size sourceSize,
  required Offset displacement,
}) {
  final physical = localPoint * devicePixelRatio + sourceOrigin + displacement;
  return Offset(
    physical.dx.clamp(0.0, math.max(0.0, sourceSize.width - 1.0)).toDouble(),
    physical.dy.clamp(0.0, math.max(0.0, sourceSize.height - 1.0)).toDouble(),
  );
}

/// Returns a smooth rounded-rectangle coverage value in the CPU test model.
double glisseLensCoverage({
  required Offset point,
  required Size lensSize,
  required double radius,
  double feather = 2,
}) {
  final half = Size(lensSize.width / 2, lensSize.height / 2);
  final q = Offset(
    point.dx.abs() - half.width + radius,
    point.dy.abs() - half.height + radius,
  );
  final outside = Offset(math.max(q.dx, 0), math.max(q.dy, 0));
  final distance =
      math.min(math.max(q.dx, q.dy), 0) + outside.distance - radius;
  if (feather <= 0) return distance <= 0 ? 1 : 0;
  return 1 - _smoothstep(0, feather, distance);
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// A cached, disposable source image for the optical copy of the tabs.
class GlisseOpticalSourceCache {
  ui.Image? image;
  String? key;

  bool get isReady => image != null;

  void replace(ui.Image next, String nextKey) {
    image?.dispose();
    image = next;
    key = nextKey;
  }

  void dispose() {
    image?.dispose();
    image = null;
    key = null;
  }
}

class GlisseOpticalLayer extends StatefulWidget {
  const GlisseOpticalLayer({
    required this.motion,
    required this.labels,
    required this.icons,
    required this.rtl,
    required this.debugMode,
    required this.includeContent,
    required this.includeBackdrop,
    this.backdrop,
    this.onDiagnostics,
    super.key,
  });

  final GlisseMotionDriver motion;
  final List<String> labels;
  final List<IconData> icons;
  final bool rtl;
  final GlisseOpticalDebugMode debugMode;
  final GlisseBackdropSpec? backdrop;
  final bool includeContent;
  final bool includeBackdrop;
  final ValueChanged<GlisseOpticalDiagnostics>? onDiagnostics;

  @override
  State<GlisseOpticalLayer> createState() => _GlisseOpticalLayerState();
}

class _GlisseOpticalLayerState extends State<GlisseOpticalLayer> {
  static ui.FragmentProgram? _program;
  static Object? _loadError;
  static Future<void>? _loading;

  final GlisseOpticalSourceCache _source = GlisseOpticalSourceCache();
  final GlisseOpticalSourceCache _backdrop = GlisseOpticalSourceCache();
  Size? _lastSize;
  double? _lastDpr;
  int _captureSerial = 0;
  int _captureCount = 0;
  DateTime? _lastCapture;
  double _captureFrequencyHz = 0;

  @override
  void initState() {
    super.initState();
    _loadProgram();
  }

  Future<void> _loadProgram() async {
    if (_program == null && _loadError == null) {
      _loading ??= () async {
        try {
          _program = await ui.FragmentProgram.fromAsset(
            'shaders/glisse_optical_lens.frag',
          );
        } catch (error) {
          _loadError = error;
          debugPrint('Glisse optical shader unavailable: $error');
        }
      }();
      await _loading;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _source.dispose();
    _backdrop.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant GlisseOpticalLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rtl != widget.rtl ||
        !_listEquals(oldWidget.labels, widget.labels) ||
        !_listEquals(oldWidget.icons, widget.icons)) {
      _source.dispose();
    }
    if (oldWidget.backdrop?.cacheKey != widget.backdrop?.cacheKey) {
      _backdrop.dispose();
    }
  }

  bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _scheduleSource(Size size, double dpr) {
    final contentKey = '${size.width}:$size:dpr=$dpr:rtl=${widget.rtl}';
    final backdropKey = widget.backdrop == null
        ? null
        : '$contentKey:${widget.backdrop!.cacheKey}';
    if ((_source.key == contentKey &&
            (widget.backdrop == null || _backdrop.key == backdropKey)) ||
        size.isEmpty) {
      return;
    }
    _lastSize = size;
    _lastDpr = dpr;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lastSize == size && _lastDpr == dpr) {
        final serial = ++_captureSerial;
        _buildSource(size, dpr, contentKey, backdropKey, serial);
      }
    });
  }

  Future<void> _buildSource(
    Size size,
    double dpr,
    String contentKey,
    String? backdropKey,
    int serial,
  ) async {
    const padding = 48.0;
    final physicalSize = Size(
      (size.width + padding * 2) * dpr,
      (size.height + padding * 2) * dpr,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr);
    final slotWidth = size.width / widget.labels.length;
    final centers = prototypeSlotCenters(
      width: size.width,
      count: widget.labels.length,
      direction: widget.rtl ? TextDirection.rtl : TextDirection.ltr,
    );
    final iconStyle = TextStyle(
      color: Colors.white,
      fontSize: 24,
      fontFamily: widget.icons.first.fontFamily,
      package: widget.icons.first.fontPackage,
    );
    for (var i = 0; i < widget.labels.length; i++) {
      final x = padding + centers[i];
      final iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(widget.icons[i].codePoint),
          style: iconStyle.copyWith(
            fontFamily: widget.icons[i].fontFamily,
            package: widget.icons[i].fontPackage,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      iconPainter.paint(
        canvas,
        Offset(x - iconPainter.width / 2, padding + 18),
      );
      final labelPainter = TextPainter(
        text: TextSpan(
          text: widget.labels[i],
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w400,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth);
      labelPainter.paint(
        canvas,
        Offset(x - labelPainter.width / 2, padding + 52),
      );
    }
    final image = await recorder.endRecording().toImage(
      physicalSize.width.ceil(),
      physicalSize.height.ceil(),
    );
    if (!mounted || serial != _captureSerial) {
      image.dispose();
      return;
    }
    if (_source.key == contentKey) {
      image.dispose();
    } else {
      _source.replace(image, contentKey);
    }
    if (!mounted) return;
    if (widget.backdrop != null && backdropKey != null) {
      final backdrop = await _buildBackdrop(size, dpr);
      if (!mounted || serial != _captureSerial) {
        backdrop.dispose();
        return;
      }
      if (_backdrop.key == backdropKey) {
        backdrop.dispose();
      } else {
        _backdrop.replace(backdrop, backdropKey);
        _captureCount++;
        final now = DateTime.now();
        final previous = _lastCapture;
        if (previous != null) {
          final seconds = now.difference(previous).inMicroseconds / 1000000;
          if (seconds > 0) _captureFrequencyHz = 1 / seconds;
        }
        _lastCapture = now;
        widget.onDiagnostics?.call(
          GlisseOpticalDiagnostics(
            captureCount: _captureCount,
            captureFrequencyHz: _captureFrequencyHz,
            textureSize: Size(
              backdrop.width.toDouble(),
              backdrop.height.toDouble(),
            ),
            estimatedBytes: backdrop.width * backdrop.height * 4,
          ),
        );
      }
    }
    if (mounted) setState(() {});
  }

  Future<ui.Image> _buildBackdrop(Size size, double dpr) async {
    const padding = 48.0;
    final physicalSize = Size(
      (size.width + padding * 2) * dpr,
      (size.height + padding * 2) * dpr,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr);
    final spec = widget.backdrop!;
    final scene = Rect.fromLTWH(padding, padding, size.width, size.height);
    final colors = spec.dark
        ? const [Color(0xff091524), Color(0xff173b5d), Color(0xff642f55)]
        : const [Color(0xfff7d88a), Color(0xfff18b70), Color(0xff6db4c9)];
    canvas.drawRect(
      Offset.zero & Size(size.width + padding * 2, size.height + padding * 2),
      Paint()
        ..shader =
            LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(
              Offset.zero &
                  Size(size.width + padding * 2, size.height + padding * 2),
            ),
    );
    canvas.save();
    canvas.clipRect(scene.inflate(padding));
    canvas.translate(0, -spec.scrollOffset);
    final gridPaint = Paint()
      ..color = (spec.dark ? Colors.white : Colors.black).withValues(
        alpha: 0.12,
      )
      ..strokeWidth = 1;
    for (var x = -padding; x < size.width + padding; x += 24) {
      canvas.drawLine(
        Offset(padding + x, padding - 80),
        Offset(padding + x, padding + size.height + 80),
        gridPaint,
      );
    }
    for (var y = -120.0; y < size.height + 160; y += 24) {
      canvas.drawLine(
        Offset(padding - 80, padding + y),
        Offset(padding + size.width + 80, padding + y),
        gridPaint,
      );
    }
    final phase = spec.phase;
    for (var i = 0; i < 5; i++) {
      final center = Offset(
        padding + size.width * (0.12 + i * 0.21) + math.sin(phase + i) * 24,
        padding + 42 + i * 42,
      );
      canvas.drawCircle(
        center,
        22 + i * 5,
        Paint()
          ..color = [
            Colors.cyan,
            Colors.pink,
            Colors.amber,
            Colors.greenAccent,
            Colors.deepPurpleAccent,
          ][i].withValues(alpha: 0.55),
      );
    }
    final title = TextPainter(
      text: TextSpan(
        text: 'LIVE BACKDROP',
        style: TextStyle(
          color: spec.dark ? Colors.white : Colors.black87,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    title.paint(canvas, Offset(padding + 18, padding + 100));
    canvas.restore();
    return recorder.endRecording().toImage(
      physicalSize.width.ceil(),
      physicalSize.height.ceil(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _scheduleSource(size, dpr);
        final program = _program;
        final image = _source.image;
        final backdrop = _backdrop.image;
        if (program == null || image == null || size.isEmpty) {
          return const SizedBox.expand();
        }
        return CustomPaint(
          painter: _GlisseOpticalPainter(
            motion: widget.motion,
            program: program,
            source: image,
            backdrop: backdrop,
            dpr: dpr,
            debugMode: widget.debugMode,
            rtl: widget.rtl,
            includeContent: widget.includeContent,
            includeBackdrop: widget.includeBackdrop,
          ),
        );
      },
    );
  }
}

class _GlisseOpticalPainter extends CustomPainter {
  _GlisseOpticalPainter({
    required this.motion,
    required this.program,
    required this.source,
    required this.backdrop,
    required this.dpr,
    required this.debugMode,
    required this.rtl,
    required this.includeContent,
    required this.includeBackdrop,
  }) : super(repaint: motion);

  final GlisseMotionDriver motion;
  final ui.FragmentProgram program;
  final ui.Image source;
  final ui.Image? backdrop;
  final double dpr;
  final GlisseOpticalDebugMode debugMode;
  final bool rtl;
  final bool includeContent;
  final bool includeBackdrop;

  @override
  void paint(Canvas canvas, Size size) {
    final slotWidth = size.width / 4;
    final state = GlisseOpticalUniformState(
      selectionX: motion.selectionX,
      lift: motion.elevation,
      devicePixelRatio: dpr,
      lensSize: Size(
        slotWidth - 12 + 18 * motion.elevation,
        62 + 12 * motion.elevation,
      ),
      depth: 4,
      dispersion: 2,
    );
    final shader = program.fragmentShader();
    final sourcePadding = 48 * dpr;
    shader
      ..setFloat(0, size.width * dpr)
      ..setFloat(1, size.height * dpr)
      ..setImageSampler(0, source)
      ..setImageSampler(1, backdrop ?? source)
      ..setFloat(2, source.width.toDouble())
      ..setFloat(3, source.height.toDouble())
      ..setFloat(4, sourcePadding)
      ..setFloat(5, sourcePadding)
      ..setFloat(6, dpr)
      ..setFloat(7, state.selectionX)
      ..setFloat(8, size.height / 2)
      ..setFloat(9, state.lensSize.width)
      ..setFloat(10, state.lensSize.height)
      ..setFloat(11, 24)
      ..setFloat(12, state.clampedLift)
      ..setFloat(13, state.depth)
      ..setFloat(14, state.dispersion)
      ..setFloat(15, debugMode.index.toDouble())
      ..setFloat(16, includeBackdrop && backdrop != null ? 1 : 0)
      ..setFloat(17, includeContent ? 1 : 0);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _GlisseOpticalPainter oldDelegate) {
    return oldDelegate.program != program ||
        oldDelegate.source != source ||
        oldDelegate.dpr != dpr ||
        oldDelegate.debugMode != debugMode ||
        oldDelegate.rtl != rtl;
  }
}
