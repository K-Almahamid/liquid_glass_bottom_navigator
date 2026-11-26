# Glisse Optical Lens Prototype Result

## Scope and outcome

Phase 2 adds an isolated optical selection-lens experiment to the example
application. The production navigation renderer, public package API, and
existing interaction contracts remain unchanged.

The implementation is an independent Flutter adaptation of verified Glisse
concepts from revision
`4922c852a6866ee9991d2f8c715bb1cfbe7aa2b9`, primarily the rounded-rectangle
SDF, edge-normal bend, RGB-separated sampling, and lift-coupled lens behavior.
The upstream project is MIT licensed; the shader contains attribution and an
explicit statement that it is not copied upstream code.

## Files

- `example/shaders/glisse_optical_lens.frag`
  - Flutter runtime effect with rounded-box SDF, finite-difference normals,
    padded-source sampling, lift-scaled displacement, RGB-separated sampling,
    edge coverage, and procedural rim lighting.
- `example/lib/glisse_optical_lens.dart`
  - Bounded source-image cache, shader loader, uniform model, source-coordinate
    mapping, CPU coverage helpers, optical painter, and lifecycle disposal.
- `example/lib/glisse_motion_prototype.dart`
  - Adds motion-only/optical-lens modes and SDF/displacement/normal debug
    controls while reusing the Phase 1 motion driver unchanged.
- `example/pubspec.yaml`
  - Registers the example shader asset.
- `example/test/glisse_motion_prototype_test.dart`
  - Adds optical state, coverage, coordinate-bound, lifecycle, and fallback
    coverage to the existing motion tests.

## Rendering pipeline

```text
authoritative tab widgets and semantics
        |
        +--> normal visible icon/label row
        |
        +--> cached PictureRecorder source image (icons + labels, transparent)
                 |
                 v
        padded texture coordinates + device-pixel-ratio mapping
                 |
                 v
        runtime effect: SDF -> normal -> RGB displacement -> rim
                 |
                 v
        lens-only alpha composition over the normal row
```

The source image is generated only after layout changes and is retained until
size, device-pixel ratio, direction, or source content changes. It is not
captured from the GPU, synchronously read back, or rebuilt per animation tick.
The optical copy is visual-only; the original row remains the sole semantics
and hit-testing tree.

## Capability status

| Capability | Status | Evidence / limitation |
| --- | --- | --- |
| Rounded rectangle SDF | IMPLEMENTED AND VERIFIED | Shader compiles through Flutter's runtime-effect asset pipeline; CPU coverage helper is tested. |
| Shape-aware normals | IMPLEMENTED AND VERIFIED | Finite-difference SDF normal is evaluated in the shader; normal debug view is exposed. |
| Bounded padded source | IMPLEMENTED AND VERIFIED | Transparent `PictureRecorder` image includes 48 logical-pixel padding; coordinate clamping is tested. |
| Lift-coupled lens growth | IMPLEMENTED AND VERIFIED | Existing `lift` drives lens size and shader strength continuously. |
| Bezel-style edge displacement | IMPLEMENTED BUT UNVERIFIED | Implemented as a single-pass rim-band approximation; physical/device visual calibration remains. |
| RGB chromatic dispersion | IMPLEMENTED BUT UNVERIFIED | Three channel-separated samples are present; frame capture and perceptual calibration remain. |
| Procedural rim lighting | IMPLEMENTED BUT UNVERIFIED | SDF normal/facing term is present; device/backend appearance is not benchmarked. |
| Masked optical softening | PARTIAL | Source content stays sharp at the center and is edge-mixed, but no separate multi-pass Gaussian soften is implemented. |
| Full Glisse multi-pass pipeline | PARTIAL | The bounded one-pass approximation is present; separate BEND/SOFTEN/FINISH render targets are reserved. |
| Arbitrary page backdrop refraction | BLOCKED / RESERVED | This phase intentionally refracts the cached tab source only; page capture is Phase 3. |
| Icon and label refraction | IMPLEMENTED BUT UNVERIFIED | The shader samples the real cached icon/label texture; visual evidence on physical devices is still required. |
| Accessibility and hit testing | IMPLEMENTED AND VERIFIED | Original widgets own semantics and gestures; optical layer is `IgnorePointer`. |
| RTL and reduced motion | IMPLEMENTED AND VERIFIED | Source placement and motion state reuse Phase 1 logic; pure mapping tests pass. |
| Resource disposal | IMPLEMENTED AND VERIFIED | Replaced `ui.Image` instances are disposed; widget teardown lifecycle test passes. |
| Backend portability | PARTIAL | Vulkan/Impeller compilation is verified. Skia emitted a Flutter warning that this runtime effect is not available for the current SkSL backend, and the layer safely falls back to the motion capsule. |

## Flutter backend finding

The example shader compiled for the available Vulkan target. During the test
build, Flutter also reported that the current Skia backend cannot load the
compiled runtime stage and safely exercised the fallback path. This is an
important verified limitation: the optical mode is not currently portable to
every backend through the same asset alone. No visual parity claim is made for
Skia, web, GLES, iOS, Android, desktop, or physical hardware until each target
is tested.

## Tests and validation

Focused tests cover:

- continuous lift-to-optical uniform mapping;
- SDF center coverage and outside falloff;
- padded source-coordinate clamping;
- the existing independent spring, anchor, release, cancellation, reduced
  motion, RTL, and accessibility behavior;
- optical-layer fallback and source disposal on teardown.

The shader asset was compiled by Flutter during `flutter test`. The first
compile exposed and fixed a Vulkan constructor error and a SkSL uniform-name
collision. The final shader build no longer had those errors; Flutter emitted
only the backend compatibility warning described above.

A macOS profile launch was also completed successfully. Flutter reported the
Impeller MetalSDF backend and the existing production refractive shader loaded
successfully at startup. The optical comparison screen was not driven through
an automated interaction sequence during that launch, so optical frame timing,
shader warm-up cost, and optical-mode raster timings remain unmeasured.

Final automated validation completed with no analyzer issues: the package
suite passed 160 tests and the example suite passed 18 tests. No
physical-device profile run, frame-timing capture, screenshot, or interaction
recording was available in this validation pass, so GPU cost, shader warm-up,
dropped frames, and visual match to the Glisse demo remain unverified.

## Phase 3 boundary

The prototype is ready as a bounded tab-content optical experiment. Before
adding page-backdrop capture, the next phase should validate source invalidation
while scrolling, optical-margin sizing, texture memory, shader warm-up, and
physical-device raster time. The Phase 1 motion driver and semantics contract
should remain the stable integration boundary.
