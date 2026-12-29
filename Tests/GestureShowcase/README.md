# Gesture Showcase

A small app for trying the gestures by hand, on a phone with real fingers. Each tab says what to do and what should happen.

| Tab | What it covers |
|---|---|
| Photo | `ZoomGesture` and `PanGesture` on the same `Target`: zooming at the fingers, lifting one finger, gliding |
| List | The same photos inside a `ScrollView`, and dragging past the end and back |
| Rotate | `ZoomGesture`, `RotateGesture` and `PanGesture` together, without a constraint |
| Taps | `Tapped`, `DoubleTapped`, `Clicked` and `LongPressed`, with and without `Exclusive`, and `HoldPress` on + and - buttons |
| OpenGL | The same list inside a `GraphicsView` |

## Build and run

The project builds against the fuselibs checkout it is in. Run `npm run prepack` in the repository root after
editing library sources.

    uno build android --run  # a connected Android device or emulator
    uno build ios-sim        # then install the .app in build/debug/ios-sim/build/Release-iphonesimulator
    uno build ios            # a real iPhone needs a signing team in Xcode

The automated tests are in `Source/Fuse.Gestures/Tests` and `Tests/LeakTests`.
