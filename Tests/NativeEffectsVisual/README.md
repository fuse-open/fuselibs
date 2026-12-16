# Native effects visual test

One scrolling screen with a cell for every native view effect (`DropShadow`, `Blur`, `Desaturate`, `Duotone`,
`Halftone`, `Mask`, `Glass`, `ColorAdjust`, `ColorTransform`, `InnerShadow`, `Elevation`, `ShaderEffect`, `Blend`) and a few combinations, rendered on a booted iOS simulator or a running
Android emulator/device and compared with stored screenshots. The app scrolls to the bottom after about 45 seconds, so each run takes two screenshots (`-top` and `-bottom`).

    ./run.sh ios                 # compare with goldens/ios-<simulator name>-top|bottom.png
    ./run.sh android             # compare with goldens/android-<device model>-top|bottom.png
    ./run.sh ios --update        # store the current screenshot as the golden

`uno` must be on the PATH. Goldens are per device and OS rendering, so a new device or OS version needs
its own (`--update`, after looking at `out/<platform>-<device>.png`). The status bar and navigation bar
are cropped before comparing. On failure `out/diff-*.png` shows the difference, amplified.

Known, intended differences: Android draws `Halftone` only on API 33 and up; iOS `Spread` is an
approximation; iOS `Glass` blurs everything behind it.
