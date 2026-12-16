`ShaderEffect` runs GLSL ES 1.00 and only renders in graphic mode, so put the element inside a @GraphicsView. In native views it reports that it is not supported.

The shader is the body of a fragment shader. These are already declared:

| Name | Type | Meaning |
|---|---|---|
| `uTexture` | `sampler2D` | The element as it is drawn, premultiplied |
| `uSize` | `vec2` | The size of the element in points |
| `uTime` | `float` | Seconds since the effect was rooted, moving only when `Animated` is true |
| `uParam` | `vec4` | The `Param` property |
| `uTexture1` | `sampler2D` | The image from `File` or `Url`, if there is one |
| `uPointer` | `vec3` | `x` and `y` of the pointer in the same space as `uv`, and `1` while it is pressed, otherwise `0` |
| `vUV` | `vec2` | The position in the element, from `0` to `1` |

Define `vec4 effect(vec2 uv)` and return a premultiplied colour. Sampling outside the element gives transparent pixels, so clamp `uv` when you do not want that.

`uv` has its origin at the bottom left, because that is how the element is captured. Use `sampleImage(uv)` to read the `File` image at the same place; it flips the image so it lines up with the element.

Add a @ShaderFloat or @ShaderVector for each value you want to set from UX, and declare a `uniform` with the same name in the shader. Their `Value` can be animated and bound.

`uPointer` is only tracked when the shader mentions it. The element has to be hit testable, for example by having a fill. The pointer is not captured, so moves outside the element are not reported.

A shader that does not compile is reported once, and the element is then drawn without the effect.

## Cost

A static shader costs nothing between redraws. An animated one captures the element and draws it again on every frame, which is expensive: with 24 animated panels, an Android emulator dropped from 60 to about 5 frames per second and an iOS simulator to 15. Leave `Animated` off unless the shader uses `uTime`, keep animated panels few and small, and test on a real device.
