# Liquid Glass Motion Reassessment

## Decision

The production `LiquidGlassNavigationBar` remains the quality baseline. No
production animation or rendering behavior is changed by this reassessment.
The retained Glisse phases remain research artifacts and are not candidates
for direct production integration.

Baseline commit inspected: `c2e5337`.

The source comparison is unusually clear: `git diff c2e5337 -- lib/src shaders`
is empty. The current production implementation and production shader are the
same as the requested baseline. Later commits in the repository are example
and platform-identity changes; the production navigation source has not been
replaced by the Phase 1–3 prototype commits.

## Why the original production implementation reads better

The production bar composes a complete navigation surface rather than a
standalone animated capsule:

1. The public widget owns controlled selection and interaction semantics.
2. A single `AnimationController` drives the selection transition from the
   render object's current visual rectangle to the new target.
3. `RenderLiquidNavigation` measures the real icon/label content and derives
   the capsule around that content instead of using a fixed tab-center lens.
4. `liquidIndicatorRect` interpolates both size and position, then applies a
   travel-direction envelope; `liquidBubblePath` converts the result into a
   continuous droplet/stadium outline.
5. Dragging uses the actual measured slot rectangles, preserves the pointer
   grab offset, continuously interpolates width, and applies a smoothed flow
   value that relaxes through a neutral pill on reversal.
6. `GlassSurface` clips one coherent glass surface, keeps the item row in a
   repaint boundary, applies the configured backdrop blur/tint/rim, and lets
   the indicator and content read as one material.
7. The production shader is applied to the bounded glass surface and has an
   explicit fallback to enhanced/classic glass when shader filters are not
   available.

These choices preserve spatial continuity between the item content, the
indicator geometry, and the glass surface. The Phase 1 prototype instead used
a separate `GlisseMotionDriver` and a fixed four-tab `CustomPainter` capsule;
the Phase 2/3 layers then overlaid cached visual copies. That makes the
experiment useful for research, but it does not share the production bar's
measured content bounds, render-object geometry, glass composition, or public
interaction contract.

## Baseline source map

| Area | Baseline evidence | Behavior and strength |
| --- | --- | --- |
| Controlled API | `lib/src/navigation_bar.dart:40-156` | Parent owns `currentIndex`; callbacks are emitted only for valid user requests. This must remain unchanged. |
| Selection controller | `lib/src/navigation_bar.dart:228-325` | One `AnimationController` and `SpringSimulation` move the render object from `0` to `1`. The render object owns the in-flight origin. |
| Gesture arena | `lib/src/navigation_bar.dart:345-456` | `Listener` observes without claiming the arena; touch slop and horizontal-vs-vertical gating preserve scrolling. |
| Drag anchoring | `lib/src/navigation_bar.dart:351-375,418-455` | `_grabDx` is recorded from the painted indicator center; `liquidDragPlacement` follows the finger without a jump. |
| Release semantics | `lib/src/navigation_bar.dart:458-514` | Release resolves against measured slot rectangles, rejects gaps/current slot, calls the parent once, and settles back if authority does not commit. |
| Motion presets | `lib/src/motion.dart:4-99` | Public duration/bounce/morph controls are converted to `SpringDescription.withDurationAndBounce`; reduced motion snaps. |
| Render-object ownership | `lib/src/navigation_layout.dart:131-188,229-478` | The render object listens to animation, owns `_from`, drag preview, indicator caches, direction changes, and paint invalidation. |
| Content measurement | `lib/src/navigation_layout.dart:626-777` | Capsule bounds follow the actual `NavigationContent` subtree and exclude badges from capsule sizing. |
| Transition geometry | `lib/src/navigation_layout.dart:827-934` | The painted visual rectangle is derived from `_from`, target geometry, animation progress, collapse state, and bubble path. |
| Shape deformation | `lib/src/indicator_geometry.dart:46-104,120-184,186-268` | Drag width follows the pointer between centers; the transition uses a sine envelope; the bubble has a full leading cap and narrowing trailing cap. |
| Glass composition | `lib/src/glass_surface.dart:10-167` | One clipped surface combines fill, optional blur/shader, repaint-bounded content, and rim. |
| Glass fallback | `lib/src/glass_shader.dart:85-238` | Runtime shader load/support is capability-checked; failure returns a safe fallback. |
| Production optical shader | `shaders/liquid_glass_refraction.frag:1-133` | Uses rounded-box SDF, finite-difference normal, inward rim shift, local five-tap soften, tint, and procedural light. It is intentionally a bounded clipped-surface effect. |

## Why the experimental direction failed visual acceptance

The failure is architectural and perceptual, not simply a spring-constant
calibration problem.

### Phase 1 motion prototype

`example/lib/glisse_motion_prototype.dart` creates a four-tab example-specific
bar with its own `GlisseMotionDriver`, ticker, fixed capsule dimensions, and
`_GlisseSelectionPainter`. It reproduces independent scalar motion, but it does
not reproduce the production bar's measured capsule, label animation, item
layout, badges, collapse behavior, or glass composition. A visually pleasing
spring applied to a different geometry is not a better navigation-bar motion
system.

### Phase 2 optical prototype

`example/lib/glisse_optical_lens.dart` rasterizes a duplicate icon/label source
with `PictureRecorder` and overlays a runtime effect. This is useful for
testing SDF and RGB sampling, but the source is not the authoritative Flutter
item subtree and is not the production bar's backdrop. It introduces a second
visual representation, making content sharpness, alpha, and alignment harder
to judge than the production composition.

### Phase 3 backdrop prototype

`example/lib/glisse_optical_lens.dart` adds an example-owned synthetic scene
provider. It is explicitly not arbitrary Flutter scene capture. Its cached
gradient/grid/shapes can validate texture margins and invalidation, but cannot
establish that the actual production navigation bar is optically refracting
the real page behind it. The Skia runtime-effect limitation and lack of
physical-device visual evidence further prevent a parity claim.

### Visual reasons spring matching was insufficient

Glisse's perceived motion comes from the interaction of at least five things:

- measured shape size and content position;
- travel-direction asymmetry of the leading/trailing ends;
- width and height deformation during the whole transition, not only at a
  fixed lift value;
- interruption behavior from the currently painted geometry;
- optical composition at the moving boundary.

Changing stiffness and damping in isolation cannot correct a capsule whose
geometry, content layer, and material boundary are different from the
reference. The production implementation already has the strongest of these
relationships in one render-object pipeline.

## Direct comparison with Glisse

| Behavior | Production implementation | Glisse reference | Reassessment |
| --- | --- | --- | --- |
| Selection movement | One controller interpolates `_from` to target; spring progress is consumed by render paint. | Independent x/lift springs. | Preserve production controller; improve geometry/feedback only if evidence shows a perceptual gap. |
| Shape deformation | Sine-envelope transition plus droplet path; drag width follows pointer and flow. | Lift growth, anchored x spring, lens scaling, rim-band optical response. | Production shape continuity is the better foundation; optical strength can be coupled later without replacing it. |
| Drag following | `_grabDx`, measured slots, horizontal gate, smoothed `_flow`, direction-aware bubble. | Pointer capture after 6 px and anchored position. | Preserve; test edge cases and tune only observable defects. |
| Reversal | Flow decays toward a neutral pill before changing sign. | Spring/lens motion retargets continuously. | Preserve this existing anti-flip behavior; it is a significant quality feature. |
| Release | Valid slot-only callback and settle-to-authority behavior. | Nearest slot/click behavior in the web component. | Preserve package semantics even where reference semantics differ. |
| Content alignment | Real `NavigationContent` bounds drive capsule; one authoritative widget tree. | Separate lensed label copies and inverse transforms. | Preserve one authoritative Flutter tree; only add visual copies after a verified need. |
| Glass | One clipped `GlassSurface` with blur/shader fallback and rim. | CSS/SVG/WebGL mode-specific composition. | Preserve production surface and shader; do not introduce a second surface architecture. |
| Backdrop optical bend | Production shader bends within its filter input boundary. | Explicit source margins/marked backdrop/WebGL path. | Candidate for a narrow internal improvement only after the baseline motion is accepted. |

## Components that must be preserved

- `LiquidGlassNavigationBar` controlled selection and callback contract.
- `_controller` and `SpringSimulation` lifecycle in `navigation_bar.dart`.
- `RenderLiquidNavigation` as the single geometry/paint owner.
- `LiquidNavigationItemView` and `NavigationContent` measurement.
- `liquidDragPlacement`, `liquidIndicatorRect`, and `liquidBubblePath`.
- `GlassSurface`, `GlassFilterControls`, shader capability fallback, and
  `liquid_glass_refraction.frag`.
- RTL layout, reduced motion, semantics, collapse, haptics, and the existing
  production tests.

## Minimal proposed improvements for review

These are proposals only. They were not implemented in this pass.

### 1. Instrument the existing baseline first

Add example/test-only measurements around the existing render object:

- painted indicator rect and path per frame;
- controller value and velocity;
- drag center, `_flow`, width, blob, and release slot;
- shader/filter active state;
- UI/raster frame timing when available.

This establishes whether a perceived defect is geometry, timing, or material
composition before changing behavior.

### 2. Review the transition envelope, not the spring constants

The smallest likely motion experiment is inside
`liquidIndicatorRect`/`liquidBubblePath`: compare the current fixed `0.72`
leading bias, `0.28` trailing bias, `0.35` drag width response, and sine
envelope against captured reference sequences. Any change should be a pure
geometry helper with golden bounds/path tests, leaving `_controller` intact.

### 3. Preserve current-visual retargeting

Keep `RenderLiquidNavigation.beginTransition()` as the authority for
interrupted programmatic changes and drag release. Do not reset the animation
from a slot center. If a targeted improvement needs velocity, read the existing
controller's current motion only inside the production state and prove that it
does not break the current lifecycle/rapid-change tests.

### 4. Couple existing glass response to existing geometry only after motion sign-off

The next optical experiment should use the production indicator path and
surface bounds as inputs. It should not overlay the Phase 2/3 duplicate source
or synthetic backdrop. A first step could be a paint-only rim/highlight whose
strength follows the existing transition/drag deformation, with the current
shader and fallback untouched until frame captures prove the material improves
the baseline.

### 5. Keep optical boundary changes separate

If later testing proves the production shader needs more source margin, isolate
that work behind an internal capability path and compare it against
`GlassSurface` fallback. Do not alter the public API or make the bounded
prototype's source provider a production dependency.

## Exact files/functions for any reviewed follow-up

| Proposed follow-up | Files/functions | Guardrail |
| --- | --- | --- |
| Baseline instrumentation | `lib/src/navigation_bar.dart:_runMotion`, `_trackDrag`, `_finishDrag`; `lib/src/navigation_layout.dart:paint`; example comparison page | Test/debug only first. |
| Geometry calibration | `lib/src/indicator_geometry.dart:liquidIndicatorRect`, `liquidDragPlacement`, `liquidBubblePath` | Pure helper tests and frame captures; no API change. |
| Retarget continuity | `lib/src/navigation_bar.dart:didUpdateWidget`, `_settleToAuthority`, `RenderLiquidNavigation.beginTransition` | Preserve current authority and disposal semantics. |
| Selection boundary lighting | `lib/src/navigation_layout.dart:paint` and existing indicator paint | Paint-only, no duplicate semantics tree. |
| Existing glass optical calibration | `lib/src/glass_shader.dart`, `shaders/liquid_glass_refraction.frag`, `lib/src/glass_surface.dart` | Keep capability fallback and compare raster cost. |

## Faithful comparison environment

Added `example/lib/production_baseline_comparison.dart`. It renders the actual
`LiquidGlassNavigationBar` with the gallery's five destinations, equal slots,
58 px height, 16 px horizontal margin, 6 px padding, 32 px radius, refractive
material, labels, badges, drag selection, and the same interaction checklist.
It is launchable without changing production code:

```text
cd example
flutter run --profile -d macos --dart-define=GLISSE_BASELINE_LAB=true
```

The retained research prototype remains separately launchable with
`GLISSE_OPTICAL_LAB=true`; it is explicitly not the production comparison
implementation.

## Visual acceptance criteria for future changes

No production change should be accepted unless the comparison environment
shows all of the following against the current baseline:

- no selection jump on tap, interruption, or drag reversal;
- the capsule remains continuous with the measured icon/label content;
- leading and trailing ends deform smoothly and recover without a visible
  cusp, flat cut, or direction flip;
- finger-following preserves the original grab offset;
- release settles to the parent-controlled selection without callback changes;
- vertical scroll, RTL, collapse, reduced motion, semantics, and rapid changes
  remain unchanged;
- the glass surface does not become grayer, blurrier, or more opaque than the
  baseline;
- any optical boundary effect is visible as a measured improvement, not merely
  a decorative highlight;
- package/example analyzer and all existing tests pass;
- available profile traces show no unacceptable UI/raster regression.

The baseline wins whenever an experimental change is visually ambiguous. A
future change must demonstrate a clear, repeatable improvement before it can
replace any part of the original production behavior.
