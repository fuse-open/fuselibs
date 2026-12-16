## Native views

On iOS and Android, which render with native views by default, the shadow follows the shape of the element's content, including its children, as it does in the OpenGL renderer.

 - `Spread` is exact on Android. On iOS a layer shadow only has an opacity, so it is approximated by scaling the opacity.
 - On Android the shadow is rebuilt when the element's size, layout, children or own drawing change, not when a child only animates inside it.
 - On a `Text` the shadow is drawn by the text view itself.
