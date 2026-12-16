## Native views

On iOS and Android this is a colour matrix over the element's pixels. The OpenGL shader measures brightness as `sqrt(dot(c * c, weights))`; the matrix uses the plain weighted sum, so mid-tones differ slightly. On iOS desaturated gradients come out a little brighter than on Android.

If an element has several colour effects (`Desaturate`, `Duotone`) they are combined into one matrix.
