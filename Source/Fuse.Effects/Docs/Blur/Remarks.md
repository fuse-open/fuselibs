While `Radius` is an animatable property, changing it is potentially an expensive operation.
Make sure to test it on slower devices so that it doesn't cause a massive decrease in performance.

## Native views

On iOS and Android, which render with native views by default, the element and its children are blurred.

 - **Android:** Android 12 (API 31) and newer blur the view with the system render effect. Older versions blur Fuse's own views (panels and shapes) in software, which is slower, and report any other view, such as a text or image view, as unsupported.
 - **iOS:** uses a Core Animation blur filter that iOS does not document. It is created from a standard blur view the first time it is needed, so if a future iOS version changes it, `Blur` is not drawn and a warning is reported, and nothing else is affected.
