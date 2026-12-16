The adjustments are applied in this order: `Contrast`, `Brightness`, `Saturation`, `Hue`, `Invert`, `Tint`. Colours are clamped to the valid range after the last step.

`Saturation="0"` uses the usual luma weights (0.299, 0.587, 0.114). @Desaturate measures brightness a little differently, so a fully desaturated element looks slightly different with the two effects.

## Native views

On iOS and Android this is a colour matrix over the element's pixels, the same one used by @Desaturate and @Duotone, and several colour effects on one element are combined into one matrix.
