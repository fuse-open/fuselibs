# Fuse Draw Showcase

A test app that shows the drawing and effect features of Fuse.Drawing, Fuse.Effects and the shapes, each in a way
you could use in a real screen. Every page scrolls. Turn on **Tour** in the header to let the app
walk through all pages and scroll each one by itself.

It is UX only plus a little JavaScript for the tour. There are no image assets.

## Pages

| Page | What it shows |
|---|---|
| Gradients | Gradient panel backgrounds (linear, radial, angular) in native views, radial focal point and start radius, conic colour wheel and a spinning trimmed ring, a mesh gradient with a moving and recolouring point |
| Shapes | Per-side borders, dashed and marching-ants outlines, circular, squircle and elliptical corners, trim (progress ring and a checkmark that draws itself), Line, Polyline, Polygon and Ring |
| Clip | `ClipPath` with SVG data (avatar, star, speech bubble), clipping to a live moving shape, `BooleanShape` (ticket, crescent, cloud, intersect, exclude), a boolean ring used as a clip over a mesh gradient |
| Text | Outlined text, gradient, mesh and focal radial text fills, `PathText` on a wave that animates and a circular badge |
| Patterns | Stripes, grid, dots and checkers, a warning banner and a striped progress bar, a blueprint grid backdrop, a transparency checkerboard, pattern strokes, an animated grid |
| Effects | Elevation, coloured DropShadow and glow, InnerShadow, a gradient shadow made with a blurred copy, Desaturate, Duotone, ColorAdjust, Halftone, Blur and frosted Glass |
| Blend | The 16 blend modes on one backdrop, plus Multiply as a tint and Screen as a glow |
| Compose | A music player, a weather card, a boarding pass and a dashboard built from the features above |

## Build and run

The project builds against the fuselibs checkout it is in (the `.unoconfig` at the root of the repository).
Run `npm run prepack` in the repository root after editing library sources.

    uno build ios-sim        # then install the .app in build/debug/ios-sim/build/Release-iphonesimulator
    uno build android        # build/debug/android/FuseDrawShowcase.apk
    uno build ios            # a real iPhone needs a signing team in Xcode
    uno build android --run  # a connected Android device

## Known limits shown on purpose

- **Blend** draws all 16 modes on iOS. Android draws Multiply to ColorBurn and reports the other eight as unsupported.
  Blend modes are not drawn inside a `GraphicsView`.
- **Boolean shapes and clip to a boolean shape** need iOS 16 or later on iOS.
- **Radial focal point** needs Android 14 (API 34) or later; before that the gradient stays centred.
- **Halftone** only draws on Android 13 (API 33) and later.
- Text outlines, text gradients and `PathText` letters are drawn by native text views; letters of `PathText` have no shaping.
- A `DropShadow` has one colour. The Effects page shows the blurred-copy workaround for a gradient glow.
