The matrix has four rows, one each for the new red, green, blue and alpha. A row holds the weights of the old red, green, blue and alpha, followed by an offset. The offsets are in the range 0 to 1, as the colours are, and not 0 to 255 as in Android's `ColorMatrix` or Flutter's `ColorFilter.matrix`; divide the offsets of such a matrix by 255. The colours are not premultiplied, so the matrix works on the colour the element has and the result is clamped to the range 0 to 1.

`Matrix` needs exactly 20 numbers, separated by commas or spaces. When it has another count or something that is not a number, a warning is shown and the effect does nothing.

On iOS and Android, which render with native views by default, the matrix is applied to the whole native view, children included, the same as in graphic mode. On iOS this uses the same private Core Animation filter as the other colour effects.
