# Glisse Motion Prototype Result

## Scope

Phase 1 implements the motion system only. The prototype is isolated in the
example application and does not replace or alter the production
`LiquidGlassNavigationBar`, its public API, its renderer, or its shader.

The implementation is calibrated from the pinned Glisse revision
`4922c852a6866ee9991d2f8c715bb1cfbe7aa2b9`, especially
`src/internal/segments.tsx` and `src/internal/spring.ts`.

## Files changed

- `example/lib/glisse_motion_prototype.dart`
  - `GlisseSpringValue` is an analytic, velocity-aware spring track.
  - `GlisseMotionDriver` owns independent `selection` and `lift` tracks.
  - One `Ticker` drives both tracks in the prototype page.
  - `Listener` observes pointer events without claiming the gesture arena;
    vertical movement can therefore remain available to the surrounding
    `ListView`.
  - The page exposes four semantic tabs, tap/hold/drag/release interaction,
    RTL layout, reduced motion, and programmatic selection buttons.
  - The painter draws only a translucent, scaled capsule and shadow. It does
    not sample a backdrop or perform optical rendering.
- `example/lib/main.dart`
  - Adds an example-only entry point labelled “Open Glisse motion prototype”.
- `example/test/glisse_motion_prototype_test.dart`
  - Focused spring, gesture geometry, accessibility, cancellation, reduced
    motion, and RTL tests.

## Motion mapping

The driver uses Flutter `SpringSimulation` with mass `1` and these values:

| Track | Rest | Drag |
| --- | --- | --- |
| selectionX | stiffness 1024, damping 58.9 | stiffness 2500, damping 94 |
| lift | stiffness 676, damping 47.8 | stiffness 576, damping 44.2 |

Every retarget samples the current simulation position and velocity before
constructing the next simulation. This preserves momentum across rapid target
changes. Pointer-down targets lift `1`; horizontal movement retargets the
selection position with the drag spring; release retargets the selected slot
with the rest spring and lift `0`.

The pointer anchor is `grabOffset = pointerDownX - selectionX`. Drag targets
are `pointerX - grabOffset`, clamped to the first and last slot centers. A
vertical movement that wins the usual touch-slop decision cancels the local
press and releases lift, while the `Listener` does not compete with the
vertical scroll recognizer.

## What is comparable to Glisse

- Independent horizontal and elevation state.
- Pointer-down lift and hold state.
- Continuous drag-following with a preserved grab offset.
- Separate drag and rest spring calibration.
- Momentum-preserving interruption and release settling.
- Logical tab selection with RTL physical placement.
- Reduced-motion immediate target behavior.

## What remains unverified or intentionally absent

- No pixel comparison, frame capture, or GPU benchmark against the Glisse web
  demo was performed in this phase.
- The capsule is only a visual motion marker. It has no backdrop acquisition,
  refraction, displacement, signed-distance lens, surface normal, chromatic
  dispersion, blur, tint coupling, or icon/label optical pass.
- The prototype uses Flutter's `SpringSimulation`; while its response is
  calibrated from the same numeric constants, exact frame-by-frame parity with
  Glisse's analytic JavaScript spring is not claimed.
- Gesture selection currently resolves to the slot under the release point.
  It intentionally does not implement Glisse's off-bar click semantics, and
  this example remains an experiment rather than a production behavior change.
- Multi-pointer arbitration, platform-specific pointer-device tuning, and
  raster cost measurements remain Phase 2 validation work.

## Validation

Executed successfully:

```text
example: flutter analyze — No issues found
example: flutter test — all example tests passed
```

The existing production package implementation was not modified. The next
phase can add optical rendering behind the same motion state, but must first
test backdrop boundaries, shader sampling, icon/label sharpness, and mobile
GPU frame time before claiming visual parity.

## Readiness for Phase 2

Ready as a motion baseline. The two numeric state tracks and their pointer
contract are isolated and testable, while the current painter is deliberately
replaceable. Phase 2 should preserve the driver and semantics contract while
experimenting with a separately validated optical rendering layer.
