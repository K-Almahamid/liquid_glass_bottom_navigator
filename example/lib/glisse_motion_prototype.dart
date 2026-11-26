import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import 'glisse_optical_lens.dart';

/// A small, testable spring track used by the motion-only Glisse prototype.
///
/// The track deliberately uses Flutter's analytic [SpringSimulation] rather
/// than an animation curve. Retargeting starts from the current position and
/// velocity, so interrupted gestures do not teleport or discard momentum.
class GlisseSpringValue {
  GlisseSpringValue({required double value}) : value = value, target = value;

  double value;
  double target;
  double velocity = 0;
  SpringSimulation? _simulation;
  double _time = 0;

  bool get isMoving => _simulation != null;

  void retarget(
    double nextTarget,
    SpringDescription description, {
    bool immediate = false,
  }) {
    _sampleCurrent();
    target = nextTarget;
    if (immediate) {
      value = nextTarget;
      velocity = 0;
      _simulation = null;
      _time = 0;
      return;
    }
    _simulation = SpringSimulation(description, value, nextTarget, velocity);
    _time = 0;
  }

  void advance(double seconds) {
    final simulation = _simulation;
    if (simulation == null) return;
    _time += seconds.clamp(0, 0.1);
    value = simulation.x(_time);
    velocity = simulation.dx(_time);
    if (_time > 0.001 &&
        (value - target).abs() < 0.001 &&
        velocity.abs() < 0.01) {
      value = target;
      velocity = 0;
      _simulation = null;
      _time = 0;
    }
  }

  void _sampleCurrent() {
    final simulation = _simulation;
    if (simulation == null) return;
    value = simulation.x(_time);
    velocity = simulation.dx(_time);
  }
}

/// Motion state for the isolated example prototype.
class GlisseMotionDriver extends ChangeNotifier {
  GlisseMotionDriver({double initialX = 0, this.reducedMotion = false})
    : selection = GlisseSpringValue(value: initialX),
      lift = GlisseSpringValue(value: 0);

  static const restX = SpringDescription(
    mass: 1,
    stiffness: 1024,
    damping: 58.9,
  );
  static const restLift = SpringDescription(
    mass: 1,
    stiffness: 676,
    damping: 47.8,
  );
  static const dragX = SpringDescription(mass: 1, stiffness: 2500, damping: 94);
  static const dragLift = SpringDescription(
    mass: 1,
    stiffness: 576,
    damping: 44.2,
  );

  final GlisseSpringValue selection;
  final GlisseSpringValue lift;
  bool reducedMotion;

  double get selectionX => selection.value;
  double get elevation => lift.value;
  bool get isMoving => selection.isMoving || lift.isMoving;

  void press() {
    lift.retarget(1, restLift, immediate: reducedMotion);
    notifyListeners();
  }

  void dragTo(double x) {
    selection.retarget(x, dragX, immediate: reducedMotion);
    lift.retarget(1, dragLift, immediate: reducedMotion);
    notifyListeners();
  }

  void release(double x) {
    selection.retarget(x, restX, immediate: reducedMotion);
    lift.retarget(0, restLift, immediate: reducedMotion);
    notifyListeners();
  }

  void select(double x) {
    selection.retarget(x, restX, immediate: reducedMotion);
    lift.retarget(0, restLift, immediate: reducedMotion);
    notifyListeners();
  }

  void setReducedMotion(bool value) {
    reducedMotion = value;
    if (value) {
      selection.retarget(selection.target, restX, immediate: true);
      lift.retarget(lift.target, restLift, immediate: true);
    }
    notifyListeners();
  }

  void advance(Duration delta) {
    selection.advance(delta.inMicroseconds / Duration.microsecondsPerSecond);
    lift.advance(delta.inMicroseconds / Duration.microsecondsPerSecond);
    notifyListeners();
  }
}

double anchoredSelectionX({
  required double pointerX,
  required double grabOffset,
  required double minX,
  required double maxX,
}) {
  return (pointerX - grabOffset).clamp(minX, maxX).toDouble();
}

List<double> prototypeSlotCenters({
  required double width,
  required int count,
  required TextDirection direction,
}) {
  final slotWidth = width / count;
  return List<double>.generate(count, (index) {
    final physicalIndex = direction == TextDirection.rtl
        ? count - 1 - index
        : index;
    return (physicalIndex + 0.5) * slotWidth;
  });
}

int? prototypeSlotAt({
  required double x,
  required double width,
  required int count,
  required TextDirection direction,
}) {
  if (x < 0 || x > width) return null;
  final physicalIndex = math.min(count - 1, (x / (width / count)).floor());
  return direction == TextDirection.rtl
      ? count - 1 - physicalIndex
      : physicalIndex;
}

class GlisseMotionPrototypePage extends StatefulWidget {
  const GlisseMotionPrototypePage({super.key});

  @override
  State<GlisseMotionPrototypePage> createState() =>
      _GlisseMotionPrototypePageState();
}

class _GlisseMotionPrototypePageState extends State<GlisseMotionPrototypePage>
    with TickerProviderStateMixin {
  static const _labels = ['Home', 'Search', 'Inbox', 'Saved'];
  static const _icons = [
    Icons.home_rounded,
    Icons.search_rounded,
    Icons.inbox_rounded,
    Icons.bookmark_rounded,
  ];

  late final GlisseMotionDriver _motion;
  late final Ticker _ticker;
  late final Ticker _backdropTicker;
  Duration? _lastTick;
  Duration? _lastBackdropTick;
  int _selected = 0;
  bool _rtl = false;
  bool _reducedMotion = false;
  GlissePrototypeVisualMode _visualMode = GlissePrototypeVisualMode.motionOnly;
  GlisseOpticalDebugMode _debugMode = GlisseOpticalDebugMode.none;
  double _backdropPhase = 0;
  double _backdropScroll = 0;
  bool _darkBackdrop = true;
  bool _animateBackdrop = false;
  int _backdropVersion = 0;
  GlisseOpticalDiagnostics? _diagnostics;
  int? _pointer;
  Offset? _downLocal;
  bool _armed = false;
  bool _dragging = false;
  double _grabOffset = 0;
  double _barWidth = 0;

  @override
  void initState() {
    super.initState();
    _motion = GlisseMotionDriver();
    _ticker = createTicker((elapsed) {
      final previous = _lastTick ?? elapsed;
      _lastTick = elapsed;
      _motion.advance(elapsed - previous);
      if (!_motion.isMoving && _ticker.isActive) _ticker.stop();
    });
    _backdropTicker = createTicker((elapsed) {
      final previous = _lastBackdropTick ?? elapsed;
      _lastBackdropTick = elapsed;
      if (elapsed - previous >= const Duration(milliseconds: 66)) {
        setState(() {
          _backdropPhase += 0.12;
          _backdropVersion++;
        });
        _lastBackdropTick = elapsed;
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _backdropTicker.dispose();
    _motion.dispose();
    super.dispose();
  }

  GlisseBackdropSpec? get _backdropSpec {
    final usesBackdrop =
        _visualMode == GlissePrototypeVisualMode.opticalBackdrop ||
        _visualMode == GlissePrototypeVisualMode.combinedOpticalLens;
    if (!usesBackdrop) return null;
    return GlisseBackdropSpec(
      phase: _backdropPhase,
      scrollOffset: _backdropScroll,
      dark: _darkBackdrop,
      version: _backdropVersion,
    );
  }

  bool get _usesOpticalLayer =>
      _visualMode != GlissePrototypeVisualMode.motionOnly;

  bool get _includesContent =>
      _visualMode == GlissePrototypeVisualMode.opticalTabContent ||
      _visualMode == GlissePrototypeVisualMode.combinedOpticalLens;

  bool get _includesBackdrop =>
      _visualMode == GlissePrototypeVisualMode.opticalBackdrop ||
      _visualMode == GlissePrototypeVisualMode.combinedOpticalLens;

  void _ensureTicker() {
    if (_motion.isMoving && !_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _select(int index) {
    if (index == _selected) {
      _motion.release(_centerFor(_selected));
      _ensureTicker();
      return;
    }
    setState(() => _selected = index);
    _motion.release(_centerFor(index));
    _ensureTicker();
  }

  double _centerFor(int index) {
    if (_barWidth == 0) return 0;
    return prototypeSlotCenters(
      width: _barWidth,
      count: _labels.length,
      direction: _rtl ? TextDirection.rtl : TextDirection.ltr,
    )[index];
  }

  void _pointerDown(PointerDownEvent event) {
    if (_barWidth == 0) return;
    final selectedCenter = _centerFor(_selected);
    if ((event.localPosition.dx - selectedCenter).abs() >
        _barWidth / _labels.length / 2) {
      return;
    }
    _pointer = event.pointer;
    _downLocal = event.localPosition;
    _armed = true;
    _dragging = false;
    _grabOffset = event.localPosition.dx - _motion.selectionX;
    _motion.press();
    _ensureTicker();
  }

  void _pointerMove(PointerMoveEvent event) {
    if (!_armed || event.pointer != _pointer) return;
    final movement = event.localPosition - (_downLocal ?? event.localPosition);
    final horizontal = movement.dx.abs();
    final vertical = movement.dy.abs();
    if (!_dragging) {
      if (horizontal < 6 && vertical < 6) return;
      if (vertical > horizontal) {
        _cancelPointer();
        return;
      }
      _dragging = true;
    }
    final slotWidth = _barWidth / _labels.length;
    _motion.dragTo(
      anchoredSelectionX(
        pointerX: event.localPosition.dx,
        grabOffset: _grabOffset,
        minX: slotWidth / 2,
        maxX: _barWidth - slotWidth / 2,
      ),
    );
    _ensureTicker();
  }

  void _pointerUp(PointerEvent event) {
    if (!_armed || event.pointer != _pointer) return;
    if (_dragging) {
      final index = prototypeSlotAt(
        x: event.localPosition.dx,
        width: _barWidth,
        count: _labels.length,
        direction: _rtl ? TextDirection.rtl : TextDirection.ltr,
      );
      if (index != null) {
        _armed = false;
        _dragging = false;
        _pointer = null;
        _downLocal = null;
        _select(index);
      } else {
        _cancelPointer();
      }
    } else {
      _cancelPointer();
    }
  }

  void _cancelPointer([PointerCancelEvent? event]) {
    if (!_armed || (event != null && event.pointer != _pointer)) return;
    _armed = false;
    _dragging = false;
    _pointer = null;
    _downLocal = null;
    _motion.release(_centerFor(_selected));
    _ensureTicker();
  }

  @override
  Widget build(BuildContext context) {
    final direction = _rtl ? TextDirection.rtl : TextDirection.ltr;
    return Directionality(
      textDirection: direction,
      child: Scaffold(
        appBar: AppBar(title: const Text('Glisse motion prototype')),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff08111f), Color(0xff284a68), Color(0xffd66f52)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
            children: [
              const Text(
                'Motion only',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Press, hold, drag, release, or select a tab programmatically. Compare the motion-only capsule with the bounded optical lens.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 24),
              _buildBar(),
              const SizedBox(height: 24),
              Card(
                color: Colors.white.withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'selectionX: ${_motion.selectionX.toStringAsFixed(1)}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        'lift: ${_motion.elevation.toStringAsFixed(3)}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < _labels.length; i++)
                            OutlinedButton(
                              onPressed: () => _select(i),
                              child: Text('Select ${_labels[i]}'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<GlissePrototypeVisualMode>(
                        decoration: const InputDecoration(
                          labelText: 'Rendering mode',
                          labelStyle: TextStyle(color: Colors.white70),
                        ),
                        dropdownColor: const Color(0xff18324c),
                        value: _visualMode,
                        items: const [
                          DropdownMenuItem(
                            value: GlissePrototypeVisualMode.motionOnly,
                            child: Text('Motion only'),
                          ),
                          DropdownMenuItem(
                            value: GlissePrototypeVisualMode.opticalTabContent,
                            child: Text('Optical tab content'),
                          ),
                          DropdownMenuItem(
                            value: GlissePrototypeVisualMode.opticalBackdrop,
                            child: Text('Optical backdrop'),
                          ),
                          DropdownMenuItem(
                            value:
                                GlissePrototypeVisualMode.combinedOpticalLens,
                            child: Text('Combined optical lens'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _visualMode = value);
                          }
                        },
                      ),
                      DropdownButtonFormField<GlisseOpticalDebugMode>(
                        decoration: const InputDecoration(
                          labelText: 'Optical debug view',
                          labelStyle: TextStyle(color: Colors.white70),
                        ),
                        dropdownColor: const Color(0xff18324c),
                        value: _debugMode,
                        items: const [
                          DropdownMenuItem(
                            value: GlisseOpticalDebugMode.none,
                            child: Text('None'),
                          ),
                          DropdownMenuItem(
                            value: GlisseOpticalDebugMode.coverage,
                            child: Text('SDF coverage'),
                          ),
                          DropdownMenuItem(
                            value: GlisseOpticalDebugMode.displacement,
                            child: Text('Displacement'),
                          ),
                          DropdownMenuItem(
                            value: GlisseOpticalDebugMode.normal,
                            child: Text('Surface normal'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _debugMode = value);
                          }
                        },
                      ),
                      Slider(
                        value: _backdropScroll,
                        min: 0,
                        max: 260,
                        label: 'Backdrop scroll ${_backdropScroll.round()}',
                        onChanged: (value) {
                          setState(() {
                            _backdropScroll = value;
                            _backdropVersion++;
                          });
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Animated backdrop source',
                          style: TextStyle(color: Colors.white),
                        ),
                        value: _animateBackdrop,
                        onChanged: (value) {
                          setState(() => _animateBackdrop = value);
                          _lastBackdropTick = null;
                          if (value) {
                            _backdropTicker.start();
                          } else {
                            _backdropTicker.stop();
                          }
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Dark backdrop',
                          style: TextStyle(color: Colors.white),
                        ),
                        value: _darkBackdrop,
                        onChanged: (value) {
                          setState(() {
                            _darkBackdrop = value;
                            _backdropVersion++;
                          });
                        },
                      ),
                      if (_diagnostics != null)
                        Text(
                          'source captures: ${_diagnostics!.captureCount}  '
                          'rate: ${_diagnostics!.captureFrequencyHz.toStringAsFixed(1)} Hz  '
                          'texture: ${_diagnostics!.textureSize.width.round()}×${_diagnostics!.textureSize.height.round()}  '
                          'memory: ${(_diagnostics!.estimatedBytes / 1024).round()} KiB',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Reduced motion',
                          style: TextStyle(color: Colors.white),
                        ),
                        value: _reducedMotion,
                        onChanged: (value) {
                          setState(() => _reducedMotion = value);
                          _motion.setReducedMotion(value);
                          _ensureTicker();
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'RTL layout',
                          style: TextStyle(color: Colors.white),
                        ),
                        value: _rtl,
                        onChanged: (value) {
                          setState(() => _rtl = value);
                          _motion.select(_centerFor(_selected));
                          _ensureTicker();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                height: 220,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    colors: [Color(0xfff3c969), Color(0xffe34d66)],
                  ),
                ),
                child: const Center(
                  child: Text(
                    'High-contrast backdrop\nfor motion comparison',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(560.0, constraints.maxWidth);
        _barWidth = width;
        return Center(
          child: Semantics(
            container: true,
            label: 'Glisse motion tab bar',
            child: SizedBox(
              width: width,
              height: 86,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _pointerDown,
                onPointerMove: _pointerMove,
                onPointerUp: _pointerUp,
                onPointerCancel: _cancelPointer,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _GlisseSelectionPainter(
                        _motion,
                        _barWidth / _labels.length,
                      ),
                      child: Row(
                        textDirection: _rtl
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        children: [
                          for (var i = 0; i < _labels.length; i++)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == _selected,
                                label: _labels[i],
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _select(i),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _icons[i],
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _labels[i],
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_usesOpticalLayer)
                      IgnorePointer(
                        child: GlisseOpticalLayer(
                          motion: _motion,
                          labels: _labels,
                          icons: _icons,
                          rtl: _rtl,
                          debugMode: _debugMode,
                          backdrop: _backdropSpec,
                          includeContent: _includesContent,
                          includeBackdrop: _includesBackdrop,
                          onDiagnostics: (value) {
                            if (mounted) setState(() => _diagnostics = value);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GlisseSelectionPainter extends CustomPainter {
  _GlisseSelectionPainter(this.motion, this.slotWidth) : super(repaint: motion);

  final GlisseMotionDriver motion;
  final double slotWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(motion.selectionX, size.height / 2);
    final baseSize = Size(slotWidth - 12, 62);
    final scaleX = 1 + (18 / baseSize.width) * motion.elevation;
    final scaleY = 1 + (12 / baseSize.height) * motion.elevation;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scaleX, scaleY);
    final rect = Offset(-baseSize.width / 2, -baseSize.height / 2) & baseSize;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(24));
    canvas.drawShadow(
      Path()..addRRect(rrect),
      Colors.black,
      10 + 8 * motion.elevation,
      true,
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.drawRRect(
      rrect.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      rrect.shift(const Offset(0, -7)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Colors.white30, Colors.transparent],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlisseSelectionPainter oldDelegate) =>
      oldDelegate.slotWidth != slotWidth;
}
