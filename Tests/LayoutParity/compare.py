import sys
from PIL import Image

COLS = 3
TOP = 0.045
BOTTOM = 0.93
MIN_OVERLAP = 0.94
MIN_CORRELATION = 0.95
BACKGROUND = (232, 232, 232)
DISTANCE = 40
CELL_MARGIN = 8

PAGES = {
    1: (9, [
        "stack_margin", "stack_horizontal", "grid_mixed",
        "dock", "wrap", "minmax",
        "offset_anchor", "transforms", "clip",
        "visibility", "nested_padding", "image_stretch",
        "text_wrap", "rotated_group", "opacity",
        "corner_stroke", "circle_ellipse", "relative_size",
        "grid_span", "zorder", "scroll",
        "stroke_r0", "stroke_r12", "stroke_ellipse",
        "text_box", "textview", "stroke_plain",
    ]),
    2: (5, [
        "radial", "angular", "gradient_stroke",
        "dash_rect", "dash_round", "dash_shorthand",
        "trim_rect", "trim_ring", "trim_path",
        "squircle_fill", "squircle_stroke", "squircle_mixed",
        "edges_basic", "edges_round", "edges_smooth",
    ]),
    3: (8, [
        "line", "polyline", "polygon",
        "ring", "ring_slice", "pie",
        "mesh_rect", "mesh_circle", "mesh_stroke",
        "ellipse_fill", "ellipse_stroke", "ellipse_edges",
        "focal_fill", "focal_ring", "focal_stroke",
        "bool_subtract", "bool_union", "bool_exclude",
        "path_text", "path_text_gradient", "path_text_circle",
        "clip_circle", "clip_star", "clip_evenodd",
    ]),
    4: (4, [
        "pattern_stripes", "pattern_grid", "pattern_dots",
        "pattern_checkers", "pattern_stroke", "pattern_rect_stroke",
        "bg_linear", "bg_radial", "bg_angular",
        "clipshape_star", "clipshape_ring", "clipshape_rotated",
    ]),
}

MIN_OVERLAP_FOR = {
    "text_box": 0.90,
    "dash_rect": 0.90,
    "dash_round": 0.90,
    "dash_shorthand": 0.90,
    "trim_rect": 0.90,
    "trim_ring": 0.90,
    "trim_path": 0.90,
    "squircle_stroke": 0.90,
    "edges_basic": 0.90,
    "edges_round": 0.90,
    "edges_smooth": 0.90,
    "line": 0.90,
    "polyline": 0.90,
    "ring_slice": 0.90,
    "pie": 0.90,
    "ellipse_stroke": 0.90,
    "path_text": 0.90,
    "clip_star": 0.92,
    "clip_evenodd": 0.92,
    "path_text_gradient": 0.90,
    "path_text_circle": 0.85,
    "ellipse_edges": 0.90,
}

SHADED_CELLS = {"clipshape_star", "bg_linear", "bg_radial", "bg_angular", "pattern_stripes", "pattern_grid", "pattern_dots", "pattern_checkers", "pattern_stroke", "pattern_rect_stroke", "clip_circle", "path_text_gradient", "bool_exclude", "focal_fill", "focal_ring", "focal_stroke", "radial", "angular", "gradient_stroke", "mesh_rect", "mesh_circle", "mesh_stroke"}

GLYPH_CELLS = {"text_wrap": "dark", "textview": "dark"}
PLATFORM_SKIP = {"ios": {"text_box"}, "android": set()}


def mask(image):
    px = image.load()
    w, h = image.size
    return [[1 if max(abs(px[x, y][i] - BACKGROUND[i]) for i in range(3)) > DISTANCE else 0
             for x in range(w)] for y in range(h)]


def dark(image, box):
    px = image.load()
    count = 0
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            if max(px[x, y]) < 90:
                count += 1
    return count


def correlation(a, b, box):
    ga = a.convert("L").crop(box)
    gb = b.convert("L").crop(box)
    xs = list(ga.getdata())
    ys = list(gb.getdata())
    n = len(xs)
    mx = sum(xs) / float(n)
    my = sum(ys) / float(n)
    sxx = sum((x - mx) ** 2 for x in xs)
    syy = sum((y - my) ** 2 for y in ys)
    sxy = sum((x - mx) * (y - my) for x, y in zip(xs, ys))
    if sxx == 0 or syy == 0:
        return 1.0 if sxx == syy else 0.0
    return sxy / (sxx ** 0.5 * syy ** 0.5)


def main():
    platform, page, native_path, graphics_path = sys.argv[1:5]
    rows, names = PAGES[int(page)]
    native = Image.open(native_path).convert("RGB")
    graphics = Image.open(graphics_path).convert("RGB")
    if native.size != graphics.size:
        print("size differs: %s %s" % (native.size, graphics.size))
        sys.exit(1)
    w, h = native.size
    m1 = mask(native)
    m2 = mask(graphics)
    top = int(h * TOP)
    bottom = int(h * BOTTOM)
    row_h = (bottom - top) // rows
    cell_w = w // COLS
    failed = []
    for index, name in enumerate(names):
        r, c = divmod(index, COLS)
        box = (c * cell_w + CELL_MARGIN, top + r * row_h + 4, (c + 1) * cell_w - CELL_MARGIN, top + (r + 1) * row_h - 4)
        if name in GLYPH_CELLS:
            a = dark(native, box)
            b = dark(graphics, box)
            ratio = a / float(b) if b else 0
            ok = 0.3 <= ratio <= 3
            print("%-16s glyph pixels native %d graphics %d %s" % (name, a, b, "ok" if ok else "FAIL"))
        elif name in SHADED_CELLS:
            corr = correlation(native, graphics, box)
            ok = corr >= MIN_CORRELATION
            print("%-16s brightness correlation %.3f %s" % (name, corr, "ok" if ok else "FAIL"))
        else:
            inter = union = 0
            for y in range(box[1], box[3]):
                a = m1[y]
                b = m2[y]
                for x in range(box[0], box[2]):
                    inter += a[x] & b[x]
                    union += a[x] | b[x]
            overlap = inter / float(union) if union else 1.0
            skipped = name in PLATFORM_SKIP.get(platform, set())
            ok = overlap >= MIN_OVERLAP_FOR.get(name, MIN_OVERLAP) or skipped
            print("%-16s overlap %.2f %s" % (name, overlap, "ok" if ok else "FAIL") + (" (skipped on this platform)" if skipped else ""))
        if not ok:
            failed.append(name)
    if failed:
        print("FAILED: " + ", ".join(failed))
        sys.exit(1)
    print("OK")


main()
