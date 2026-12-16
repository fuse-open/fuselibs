## Native views

 - **Android 13 (API 33) and newer:** an AGSL shader, a port of the OpenGL one, which can be combined with @Blur. On older Android versions it is not drawn and a warning is reported.
 - **iOS:** a Metal shader, a port of the OpenGL one. The element's content, including its children, is rendered into a shared buffer, and only when it changes (at most 30 times a second), and the shader runs on the GPU. Content that is not drawn through Core Animation layers, such as a video or a map inside the element, is not captured.
