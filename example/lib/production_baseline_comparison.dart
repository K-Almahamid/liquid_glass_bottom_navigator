import 'package:flutter/material.dart';
import 'package:liquid_glass_bottom_navigator/liquid_glass_bottom_navigator.dart';

/// Faithful comparison surface for the production navigation bar.
///
/// This screen deliberately uses [LiquidGlassNavigationBar] itself with the
/// gallery's five items and default dimensions. The retained Glisse prototype
/// is opened separately for visual comparison; it is not presented as a
/// replacement implementation.
class ProductionBaselineComparisonPage extends StatefulWidget {
  const ProductionBaselineComparisonPage({super.key});

  @override
  State<ProductionBaselineComparisonPage> createState() =>
      _ProductionBaselineComparisonPageState();
}

class _ProductionBaselineComparisonPageState
    extends State<ProductionBaselineComparisonPage> {
  static const _items = <LiquidGlassNavigationItem>[
    LiquidGlassNavigationItem(
      icon: Icons.home_rounded,
      label: 'Home',
      semanticLabel: 'Home',
    ),
    LiquidGlassNavigationItem(
      icon: Icons.search_rounded,
      label: 'Search',
      semanticLabel: 'Search',
    ),
    LiquidGlassNavigationItem(
      icon: Icons.inbox_outlined,
      label: 'Inbox',
      semanticLabel: 'Inbox',
      badge: LiquidGlassBadge.count(4),
    ),
    LiquidGlassNavigationItem(
      icon: Icons.bookmark_outline_rounded,
      label: 'Saved',
      semanticLabel: 'Saved',
      badge: LiquidGlassBadge.dot(),
    ),
    LiquidGlassNavigationItem(
      icon: Icons.person_outline_rounded,
      label: 'Profile',
      semanticLabel: 'Profile',
    ),
  ];

  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff101114),
      appBar: AppBar(
        title: const Text('Production baseline comparison'),
        backgroundColor: const Color(0xff101114),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 220),
            children: [
              const Text(
                'Original LiquidGlassNavigationBar',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'This is the quality baseline. It uses the production render object, bubble geometry, glass surface, and original animation controller with the same five-item configuration as the gallery.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const _BaselineInteractionNotesPage(),
                  ),
                ),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Open repeatable comparison checklist'),
              ),
              const SizedBox(height: 14),
              _comparisonCard(
                title: 'Interaction sequence',
                body: 'Tap, hold, drag from the selected item, reverse direction, release, then repeat rapidly. Compare edge continuity and recovery against the retained research screen.',
              ),
              _comparisonCard(
                title: 'What is held constant',
                body: 'Five items, equal slots, 58 px height, 16 px horizontal margin, 6 px padding, 32 px radius, refractive material, labels, badges, and the same high-contrast scene.',
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LiquidGlassNavigationBar(
              currentIndex: _index,
              onIndexChanged: (value) => setState(() => _index = value),
              semanticsLabel: 'Production baseline navigation',
              labelMode: LiquidGlassLabelMode.always,
              indicatorStyle: LiquidGlassIndicatorStyle.morphingPill,
              motion: const LiquidGlassMotion.spring(),
              enableDragSelection: true,
              material: const LiquidGlassMaterial(
                mode: LiquidGlassRenderMode.refractive,
              ),
              items: _items,
              style: const LiquidGlassNavigationStyle(
                height: 58,
                margin: EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: EdgeInsets.all(6),
                itemSpacing: 0,
                itemLayout: LiquidGlassItemLayout.equal,
                respectSafeArea: true,
                borderRadius: BorderRadius.all(Radius.circular(32)),
                indicatorRadius: BorderRadius.all(Radius.circular(24)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _comparisonCard({required String title, required String body}) {
    return Card(
      color: const Color(0xff202329),
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: const TextStyle(color: Colors.white70, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _BaselineInteractionNotesPage extends StatelessWidget {
  const _BaselineInteractionNotesPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comparison checklist')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          ListTile(
            leading: Icon(Icons.touch_app_outlined),
            title: Text('Tap selected and unselected items'),
            subtitle: Text(
              'Check the label spring, capsule settle, and absence of callback duplication.',
            ),
          ),
          ListTile(
            leading: Icon(Icons.swipe_outlined),
            title: Text('Drag selected item across all slots'),
            subtitle: Text(
              'Check grab anchoring, width interpolation, leading/trailing droplet behavior, and vertical-scroll handoff.',
            ),
          ),
          ListTile(
            leading: Icon(Icons.undo_outlined),
            title: Text('Reverse direction before release'),
            subtitle: Text(
              'Check that flow relaxes through a neutral pill instead of flipping abruptly.',
            ),
          ),
          ListTile(
            leading: Icon(Icons.speed_outlined),
            title: Text('Rapidly retarget programmatic selection'),
            subtitle: Text(
              'Check that the render object begins from the current painted rectangle.',
            ),
          ),
        ],
      ),
    );
  }
}
