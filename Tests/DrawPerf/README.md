# Drawing performance benchmark

One app that steps through scenes on its own and logs the frame rate of each. Every scene shows a grid of
shapes with a single property animated every frame (`Cycle`), so each frame the shapes are redrawn:

    ./run.sh ios        # booted iOS simulator
    ./run.sh android    # running emulator or device

The scenes (`gen.py` writes `MainView.ux`):

| scene | what is animated |
|---|---|
| `base_move` | a native view moves (no redraw, the baseline) |
| `surface_resize` | a rounded rectangle changes width (surface redraw, the baseline for the rest) |
| `trim`, `dash`, `stroke_width`, `edges` | `TrimEnd`, `DashOffset`, stroke width, stroke width of a top and bottom edge |
| `linear`, `radial`, `angular` | gradient angle, `EndRadius`, `StartAngle` |
| `mesh_resize`, `squircle_resize` | width of a rectangle with a mesh fill, with `CornerSmoothing` |
| `text_plain`, `text_outline` | font size, text outline width |

Each runs in three sizes: 24 shapes of 64 pt, 6 of 170 pt (`_big`) and 24 of 300 pt (`_huge`). A scene warms up for
2 seconds, then 8 seconds are measured: frames per second, the average frame time and the worst frame time.
`SCENES=trim_big,angular python3 gen.py` limits the app to some scenes while experimenting.

Read the numbers with care. The iOS simulator renders on the Mac and holds 60 fps for almost everything,
so only the `_huge` profile separates the scenes. The Android emulator has no GPU: its absolute numbers
(3 to 10 fps even for `base_move`) say nothing about a device, only the differences within a profile do.
Use a real device for absolute numbers.

## Results (iOS simulator, MacBook Air, `_huge` profile)

| scene | before the gradient change | after |
|---|---|---|
| radial | 13.9 fps | 59.8 |
| angular | 15.0 | 58.1 |
| everything else | 59 to 60 | 59 to 60 |

The CoreGraphics surface now renders radial gradients into a bitmap of at most 160 pixels and angular gradients into one of at most
384 pixels, and scales it up. Both are smooth, so the result is the same to the eye (the parity test against the GL renderer
still passes), and the cost no longer grows with the size of the shape.
