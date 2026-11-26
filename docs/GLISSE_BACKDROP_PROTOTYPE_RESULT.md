# Glisse Live Backdrop Prototype Result

## Scope

Phase 3 extends the isolated example experiment with a bounded, provider-owned
scene texture. It preserves the Phase 1 motion driver and Phase 2 tab-content
shader path. Production navigation code and the package public API are not
modified.

The selected architecture is deliberately explicit: Flutter widgets do not
provide a public API for arbitrary pixels from an already-composited scene.
The prototype therefore renders a small scene description with
`PictureRecorder`, adds optical padding, caches the resulting `ui.Image`, and
invalidates it only for source changes. This is a verified bounded-source
mechanism, not arbitrary page capture or GPU readback.

## Implemented changes

- `example/lib/glisse_optical_lens.dart`
  - Adds `GlisseBackdropSpec`, explicit source invalidation keys, asynchronous
    capture serials, stale-image rejection, cache disposal, and diagnostics.
  - Renders a padded light/dark grid, gradient, typography, and animated color
    shapes as the example scene source.
  - Extends the runtime effect to sample a second bounded backdrop texture.
  - Keeps the tab-content source as a separate sampler and supports content,
    backdrop, or combined optical composition.
- `example/shaders/glisse_optical_lens.frag`
  - Adds a backdrop sampler, bent/softened backdrop samples, and coverage
    composition while retaining the SDF, normals, RGB dispersion, and rim.
- `example/lib/glisse_motion_prototype.dart`
  - Adds four comparison modes: Motion Only, Optical Tab Content, Optical
    Backdrop, and Combined Optical Lens.
  - Adds source scroll, animated-source, light/dark, debug-view, texture-size,
    capture-rate, and estimated-memory diagnostics.
  - Adds a second ticker only for the explicitly enabled animated source; the
    motion driver remains unchanged.
- `example/test/glisse_motion_prototype_test.dart`
  - Adds descriptor invalidation coverage while preserving existing motion,
    accessibility, RTL, fallback, and disposal tests.

## Pipeline

```text
example-owned bounded scene provider
        |
        +--> padded backdrop ui.Image ------------------+
                                                       |
authoritative tab row -> cached padded content ui.Image |  (two samplers)
                                                       v
          animated lens center/size from selectionX + lift
                               |
                               v
          rounded SDF -> finite-difference normal -> rim bend
                               |
                               v
          backdrop/content RGB samples -> single-pass softening
                               |
                               v
          coverage + rim -> composited lens-only output
```

The source padding is 48 logical pixels on every side. Source coordinates are
converted to physical pixels using device-pixel ratio and clamped to texture
extents. The final shader output is multiplied by the lens coverage, so pixels
outside the visible capsule are not affected. The original tab row remains the
only semantics and hit-testing tree; the optical layer is `IgnorePointer`.

## Capability matrix

| Capability | Status | Evidence / limitation |
| --- | --- | --- |
| Reuse of independent motion/lift springs | IMPLEMENTED AND VERIFIED | Existing `GlisseMotionDriver` is reused unchanged; prior and current tests pass. |
| Bounded live scene source | IMPLEMENTED AND VERIFIED | Provider-owned `PictureRecorder` source with explicit descriptor and cache keys. |
| Scroll invalidation | IMPLEMENTED BUT UNVERIFIED | Scroll sample control changes the descriptor; no production arbitrary-scroll capture contract exists. |
| Animated source invalidation | IMPLEMENTED BUT UNVERIFIED | Opt-in 15 Hz-style ticker updates the source descriptor; physical capture cost is not measured. |
| Images/gradients/text/patterns | IMPLEMENTED BUT UNVERIFIED | The lab provider renders gradients, grid, typography, and colored shapes; arbitrary widget/image capture is not included. |
| Optical backdrop sampling | IMPLEMENTED BUT UNVERIFIED | Second sampler and padded coordinates are compiled/tested; end-to-end visual displacement evidence is not captured. |
| Combined content + backdrop lens | IMPLEMENTED BUT UNVERIFIED | Both samplers are blended in one pass; no physical-device visual acceptance run completed. |
| SDF, normals, dispersion, rim | IMPLEMENTED BUT UNVERIFIED | Existing Phase 2 shader path retained and extended; calibration remains backend/device dependent. |
| Undistorted readable center | IMPLEMENTED BUT UNVERIFIED | Bend is edge-weighted and center-mixed; screenshot comparison remains outstanding. |
| Multi-pass BEND/SOFTEN/FINISH | PARTIAL | The chosen implementation is a bounded single-pass approximation. Explicit render targets were rejected until measured improvement justifies their cost. |
| Arbitrary Flutter scene capture | BLOCKED | No supported public API was found that exposes arbitrary already-composited scene pixels to this example widget without an explicit provider or engine changes. |
| GPU readback/full-screen capture | BLOCKED / REJECTED | Not used because it would add synchronization, allocation, and latency risk. |
| Source lifecycle and stale rejection | IMPLEMENTED AND VERIFIED | Capture serial rejects late async images; cache replacement/disposal is explicit. |
| Skia compatibility | PARTIAL | Flutter's current Skia test backend reports the runtime effect is unavailable and exercises the safe fallback. |
| Impeller compilation/startup | IMPLEMENTED AND VERIFIED | macOS profile launch reported Impeller MetalSDF and completed successfully. |
| Physical-device GPU performance | BLOCKED | No physical-device profile trace or frame-timing capture was available. |

## Phase 2 verification gate

The shader asset was rebuilt after adding the second sampler and compiled in
the example test asset pipeline. Focused and full example tests pass. A macOS
profile launch confirmed the Impeller MetalSDF backend and existing production
shader startup. The available UI automation could inspect the gallery and
appearance control, but did not expose the prototype navigation action in its
accessibility tree. An example-only `GLISSE_OPTICAL_LAB` define was added and
the direct lab profile build completed, but the foregrounded macOS window
continued to expose the prior gallery surface during this run. Therefore
tap/hold/drag/release optical screenshots and recordings were not treated as
verified evidence.

This is an intentional gate result: the implementation is not claimed to have
passed visual parity or end-to-end optical acceptance. The implementation is
ready for a follow-up run once the comparison screen is directly launchable on
the target device.

## Performance evidence

Automated validation provides no GPU timing data. The provider reports capture
count, estimated capture frequency, texture dimensions, and approximate RGBA
memory in the comparison lab, but no physical run exercised those diagnostics.
The macOS profile launch verified startup only; it does not establish mobile or
desktop frame-time performance. P50/P95/P99 UI/raster timings, dropped frames,
shader warm-up cost, and animated-source allocation rate remain unverified.

## Rejected alternatives

- **Expanded `BackdropFilter` input:** not selected because the public filter
  boundary does not provide a verified way to expose arbitrary pixels outside
  the clipped filter input to a custom runtime effect.
- **`RepaintBoundary.toImage` of the live scene every frame:** not selected
  because it is asynchronous, allocation-heavy, and risks stale frames and
  GPU/CPU synchronization during drag.
- **Full-screen capture:** rejected for memory and latency reasons and outside
  the phase scope.
- **Engine/plugin render targets:** rejected because the prototype must remain
  dependency-free and cross-backend.
- **Unbounded duplicate widget subtree:** rejected to preserve one authoritative
  semantics and hit-testing tree.

## Validation

The final validation pass completed with no analyzer issues: the package suite
passed 160 tests and the example suite passed 19 tests. It included:

- package `flutter analyze` and `flutter test`;
- example `flutter analyze` and `flutter test`;
- a macOS profile launch with Impeller startup evidence.

No claim of Glisse or Apple Liquid Glass visual parity is made. The next step
is not a production integration: first make the comparison screen directly
launchable, capture repeatable optical interactions, and collect profile traces
on a physical iOS or Android device before deciding whether a true live scene
provider is worth extending beyond the example.
