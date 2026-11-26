import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'glisse_motion_prototype.dart';

/// Visual mode for the isolated Glisse comparison lab.
enum GlissePrototypeVisualMode { motionOnly, opticalLens }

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
    super.key,
  });

  final GlisseMotionDriver motion;
  final List<String> labels;
  final List<IconData> icons;
  final bool rtl;
  final GlisseOpticalDebugMode debugMode;

  @override
  State<GlisseOpticalLayer> createState() => _GlisseOpticalLayerState();
}

class _GlisseOpticalLayerState extends State<GlisseOpticalLayer> {
  static ui.FragmentProgram? _program;
  static Object? _loadError;
  static Future<void>? _loading;

  final GlisseOpticalSourceCache _source = GlisseOpticalSourceCache();
  Size? _lastSize;
  double? _lastDpr;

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
  }

  bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _scheduleSource(Size size, double dpr) {
    final key = '${size.width}:$size:dpr=$dpr:rtl=${widget.rtl}';
    if (_source.key == key || size.isEmpty) return;
    _lastSize = size;
    _lastDpr = dpr;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lastSize == size && _lastDpr == dpr) {
        _buildSource(size, dpr, key);
      }
    });
  }

  Future<void> _buildSource(Size size, double dpr, String key) async {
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
    if (!mounted || _source.key == key) {
      image.dispose();
      return;
    }
    _source.replace(image, key);
    setState(() {});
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
        if (program == null || image == null || size.isEmpty) {
          return const SizedBox.expand();
        }
        return CustomPaint(
          painter: _GlisseOpticalPainter(
            motion: widget.motion,
            program: program,
            source: image,
            dpr: dpr,
            debugMode: widget.debugMode,
            rtl: widget.rtl,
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
    required this.dpr,
    required this.debugMode,
    required this.rtl,
  }) : super(repaint: motion);

  final GlisseMotionDriver motion;
  final ui.FragmentProgram program;
  final ui.Image source;
  final double dpr;
  final GlisseOpticalDebugMode debugMode;
  final bool rtl;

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
      ..setFloat(15, debugMode.index.toDouble());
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
