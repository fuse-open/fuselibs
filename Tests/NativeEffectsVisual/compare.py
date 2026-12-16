import sys
from PIL import Image, ImageChops

TOP = 0.09
BOTTOM = 0.06
MEAN_LIMIT = 0.1
PIXEL_LIMIT = 8
FRACTION_LIMIT = 0.0005


def load(path):
    image = Image.open(path).convert("RGB")
    w, h = image.size
    return image.crop((0, int(h * TOP), w, int(h * (1 - BOTTOM))))


def main():
    actual_path, golden_path, diff_path = sys.argv[1:4]
    actual = load(actual_path)
    golden = load(golden_path)
    if actual.size != golden.size:
        print("size differs: actual %s golden %s" % (actual.size, golden.size))
        sys.exit(1)

    diff = ImageChops.difference(actual, golden)
    pixels = list(diff.getdata())
    total = len(pixels)
    mean = sum(sum(p) for p in pixels) / (3.0 * total)
    bad = sum(1 for p in pixels if max(p) > PIXEL_LIMIT)
    fraction = bad / float(total)
    print("mean diff %.3f (limit %.1f), pixels over %d: %.4f%% (limit %.2f%%)" % (mean, MEAN_LIMIT, PIXEL_LIMIT, fraction * 100, FRACTION_LIMIT * 100))
    if mean > MEAN_LIMIT or fraction > FRACTION_LIMIT:
        scaled = diff.point(lambda v: min(255, v * 4))
        scaled.save(diff_path)
        print("FAIL, diff written to " + diff_path)
        sys.exit(1)
    print("OK")


main()
