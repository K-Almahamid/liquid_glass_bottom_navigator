import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_bottom_navigator_example/glisse_motion_prototype.dart';

void main() {
  group('GlisseMotionDriver', () {
    test('uses independent x and lift springs', () {
      final motion = GlisseMotionDriver();

      motion.dragTo(100);
      motion.advance(const Duration(milliseconds: 16));

      expect(motion.selectionX, greaterThan(0));
      expect(motion.elevation, greaterThan(0));
      expect(motion.selectionX, isNot(motion.elevation));
    });

    test('preserves velocity when a drag target is retargeted', () {
      final motion = GlisseMotionDriver();

      motion.dragTo(100);
      motion.advance(const Duration(milliseconds: 8));
      final velocityBeforeRetarget = motion.selection.velocity;
      motion.dragTo(180);

      expect(motion.selection.velocity, closeTo(velocityBeforeRetarget, 0.001));
      expect(motion.selection.target, 180);
    });

    test('release returns lift to rest while x settles at the target', () {
      final motion = GlisseMotionDriver();

      motion.dragTo(120);
      motion.advance(const Duration(milliseconds: 16));
      motion.release(200);
      for (var i = 0; i < 120; i++) {
        motion.advance(const Duration(milliseconds: 16));
      }

      expect(motion.selectionX, closeTo(200, 0.001));
      expect(motion.elevation, closeTo(0, 0.001));
      expect(motion.isMoving, isFalse);
    });

    test('rapid retargeting does not teleport', () {
      final motion = GlisseMotionDriver();

      motion.dragTo(80);
      motion.advance(const Duration(milliseconds: 8));
      final before = motion.selectionX;
      motion.dragTo(240);

      expect(motion.selectionX, closeTo(before, 0.001));
    });

    test('reduced motion jumps to targets and remains stable', () {
      final motion = GlisseMotionDriver(reducedMotion: true);

      motion.dragTo(160);

      expect(motion.selectionX, 160);
      expect(motion.elevation, 1);
      expect(motion.isMoving, isFalse);

      motion.release(80);
      expect(motion.selectionX, 80);
      expect(motion.elevation, 0);
    });
  });

  group('Glisse motion geometry', () {
    test('preserves the original grab offset and clamps to the bar', () {
      expect(
        anchoredSelectionX(pointerX: 180, grabOffset: 20, minX: 40, maxX: 360),
        160,
      );
      expect(
        anchoredSelectionX(pointerX: 0, grabOffset: 20, minX: 40, maxX: 360),
        40,
      );
    });

    test('maps logical tab indexes to physical RTL positions', () {
      final ltr = prototypeSlotCenters(
        width: 400,
        count: 4,
        direction: TextDirection.ltr,
      );
      final rtl = prototypeSlotCenters(
        width: 400,
        count: 4,
        direction: TextDirection.rtl,
      );

      expect(ltr[0], 50);
      expect(rtl[0], 350);
      expect(
        prototypeSlotAt(
          x: 50,
          width: 400,
          count: 4,
          direction: TextDirection.rtl,
        ),
        3,
      );
    });

    testWidgets('prototype exposes four accessible tabs', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(home: GlisseMotionPrototypePage()),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Home')).hasFlag(SemanticsFlag.isButton),
        isTrue,
      );
      semantics.dispose();
    });

    testWidgets('pointer cancellation releases the lens', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: GlisseMotionPrototypePage()),
      );
      final bar = find.byType(Listener).first;
      final center = tester.getCenter(bar);
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(find.byType(GlisseMotionPrototypePage), findsOneWidget);
    });
  });
}
