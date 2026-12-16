## Native views

The image is stretched over the element, as in the OpenGL renderer. Only a `File` is supported; a `Source` that is not a file (for example an http url) is reported as unsupported.

 - **Android:** `Alpha`, `Grayscale` and `RGBA` all work, and an `RGBA` mask multiplies the content by its colour. Only Fuse's own views (panels and shapes) can be masked.
 - **iOS:** `Alpha`, `Grayscale` (the red channel) and `RGBA` work. `RGBA` multiplies by the mask's colour with a blend overlay and clips to its alpha.
