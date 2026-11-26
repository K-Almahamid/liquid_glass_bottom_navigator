import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_bottom_navigator/liquid_glass_bottom_navigator.dart';
import 'package:liquid_glass_bottom_navigator_example/production_baseline_comparison.dart';

void main() {
  testWidgets('comparison screen uses the production navigation bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ProductionBaselineComparisonPage()),
    );

    final bar = tester.widget<LiquidGlassNavigationBar>(
      find.byType(LiquidGlassNavigationBar),
    );
    expect(bar.items, hasLength(5));
    expect(bar.style.height, 58);
    expect(bar.style.padding, const EdgeInsets.all(6));
    expect(bar.style.borderRadius, const BorderRadius.all(Radius.circular(32)));
    expect(bar.enableDragSelection, isTrue);
    expect(bar.labelMode, LiquidGlassLabelMode.always);
    expect(find.text('Original LiquidGlassNavigationBar'), findsOneWidget);
  });

  testWidgets('comparison checklist is reachable without changing production', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ProductionBaselineComparisonPage()),
    );

    final checklistButton = find.text('Open repeatable comparison checklist');
    await tester.ensureVisible(checklistButton);
    await tester.tap(checklistButton);
    await tester.pumpAndSettle();

    expect(find.text('Comparison checklist'), findsOneWidget);
    expect(find.text('Reverse direction before release'), findsOneWidget);
  });
}
