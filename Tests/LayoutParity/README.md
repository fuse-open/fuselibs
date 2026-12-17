# Layout parity test

Renders two screens of layouts twice: with native views, and inside a `<GraphicsView>`, where Fuse
lays out and draws everything itself. The GL renderer is the reference.

- Page 1 (`cells.xml`): stacks, grids, docks, wrap panels, min and max sizes, offsets, transforms,
  clipping, visibility, padding, images, text, strokes, shapes.
- Page 2 (`cells2.xml`): radial and angular gradients (as fills and as strokes) and dashed strokes.

For every cell the outline (the pixels that differ from the grey background) of the two screenshots
must overlap by at least 94% (90% for dashes and the text box). Cells with gradients are compared by
the correlation of their brightness instead, which must be at least 0.95.

    ./run.sh ios        # booted iOS simulator
    ./run.sh android    # running emulator or device

The colours of iOS native views and of the GL renderer differ slightly on iOS (a colour space
difference), so the comparison looks at where things are drawn, not at their exact colour. Text is
compared by the number of dark pixels, and the `text_box` cell is skipped on iOS because the native
font is a little wider than the GL one and wraps earlier.

The cells are listed in `compare.py` (`PAGES`) in the order they appear in the XML; `build.sh` wraps a
page into `MainView.ux`.

Trim cells (`trim_rect`, `trim_ring`, `trim_path`) are compared by outline like the dashes. In a
GraphicsView those shapes are drawn through the same surface code as natively, so the numbers say
that both paths agree; the shapes themselves were checked by eye against the expected geometry.
