The shadow is drawn over the element's colour and inside its silhouette. `Angle` is the direction the light comes from, like in @DropShadow: with the default `90` the shadow falls along the top edge.

## Native views

On iOS and Android, which render with native views by default, `InnerShadow` follows the outline of @Rectangle (including `CornerRadius`), @Circle, @Ellipse, @Arc, @Star, @RegularPolygon, @Path and @Curve, and treats @Panel (and the panels built on it, such as @StackPanel and @Grid) as a plain rectangle. The shadow follows the shape's fill, not its stroke. On @Text the shadow follows the letters: the native text layout is turned into glyph outlines, so wrapping, alignment, line spacing and truncation are respected, and the shadow is rebuilt when the text, font or size changes. On @Image the shadow follows the edges of the picture as it is drawn, so `StretchMode` is respected; transparent pixels inside the picture are not followed. On any other element a diagnostic reports that the effect is not supported in native views. In graphic mode it works on any element and follows the element's alpha. Colour glyphs such as emoji have no outline and are left without a shadow in native views.

The shadow is drawn above the element's own colour. On a panel with children, children added to the native view later can be drawn over it.
