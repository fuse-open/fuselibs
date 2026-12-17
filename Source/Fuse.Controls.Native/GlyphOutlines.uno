using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native
{
	[Require("xcode.framework", "CoreText")]
	[ForeignInclude(Language.ObjC, "UIKit/UIKit.h", "CoreText/CoreText.h")]
	public static class GlyphOutlines
	{
		/**
			The outline of one character in the font, as the advance width, a newline, and SVG path data. The origin is the start of the baseline, and y points down.
			Returns `null` where the platform cannot give outlines.
		*/
		public static string Get(Fuse.Font font, float size, string character)
		{
			if defined(iOS)
			{
				ObjC.Object uifont = null;
				if (font != null && font != Fuse.Font.PlatformDefault && font.Descriptors.Count > 0)
					uifont = iOS.FontCache.Get(font.Descriptors[0], size);
				return IosGlyph(uifont, size, character);
			}
			else if defined(Android)
			{
				var typeface = (font != null && font != Fuse.Font.PlatformDefault)
					? Android.TypefaceCache.GetTypeface(font)
					: Android.Typeface.Default;
				return AndroidGlyph(typeface.Handle, size, character);
			}
			else
				return null;
		}

		[Foreign(Language.ObjC)]
		extern(iOS) static string IosGlyph(ObjC.Object font, float size, string character)
		@{
			UIFont* uifont = font != nil ? (UIFont*)font : [UIFont systemFontOfSize:size];
			CTFontRef ctFont = (__bridge CTFontRef)uifont;
			UniChar c = [character characterAtIndex:0];
			CGGlyph glyph = 0;
			CTFontGetGlyphsForCharacters(ctFont, &c, &glyph, 1);
			double advance = CTFontGetAdvancesForGlyphs(ctFont, kCTFontOrientationHorizontal, &glyph, NULL, 1);
			NSMutableString* result = [NSMutableString stringWithFormat:@"%.4f\n", advance];
			CGPathRef path = glyph != 0 ? CTFontCreatePathForGlyph(ctFont, glyph, NULL) : NULL;
			if (path != NULL)
			{
				__block CGPoint current = CGPointZero;
				CGPathApplyWithBlock(path, ^(const CGPathElement* e) {
					switch (e->type)
					{
						case kCGPathElementMoveToPoint:
							[result appendFormat:@"M %.4f %.4f ", e->points[0].x, -e->points[0].y];
							current = e->points[0];
							break;
						case kCGPathElementAddLineToPoint:
							[result appendFormat:@"L %.4f %.4f ", e->points[0].x, -e->points[0].y];
							current = e->points[0];
							break;
						case kCGPathElementAddQuadCurveToPoint:
						{
							CGPoint q = e->points[0], p = e->points[1];
							CGPoint a = CGPointMake(current.x + (q.x - current.x) * 2.0 / 3.0, current.y + (q.y - current.y) * 2.0 / 3.0);
							CGPoint b = CGPointMake(p.x + (q.x - p.x) * 2.0 / 3.0, p.y + (q.y - p.y) * 2.0 / 3.0);
							[result appendFormat:@"C %.4f %.4f %.4f %.4f %.4f %.4f ", a.x, -a.y, b.x, -b.y, p.x, -p.y];
							current = p;
							break;
						}
						case kCGPathElementAddCurveToPoint:
							[result appendFormat:@"C %.4f %.4f %.4f %.4f %.4f %.4f ", e->points[0].x, -e->points[0].y, e->points[1].x, -e->points[1].y, e->points[2].x, -e->points[2].y];
							current = e->points[2];
							break;
						case kCGPathElementCloseSubpath:
							[result appendString:@"Z "];
							break;
					}
				});
				CGPathRelease(path);
			}
			return result;
		@}

		[Foreign(Language.Java)]
		extern(Android) static string AndroidGlyph(Java.Object typeface, float size, string character)
		@{
			android.graphics.Paint paint = new android.graphics.Paint();
			paint.setAntiAlias(true);
			if (typeface != null)
				paint.setTypeface((android.graphics.Typeface)typeface);
			paint.setTextSize(size);
			float[] widths = new float[character.length()];
			paint.getTextWidths(character, widths);
			android.graphics.Path path = new android.graphics.Path();
			paint.getTextPath(character, 0, character.length(), 0, 0, path);

			StringBuilder result = new StringBuilder();
			result.append(String.format(java.util.Locale.US, "%.4f\n", widths.length > 0 ? widths[0] : 0f));
			android.graphics.PathMeasure measure = new android.graphics.PathMeasure(path, false);
			float step = Math.max(size / 64f, 0.25f);
			float[] position = new float[2];
			do {
				float length = measure.getLength();
				if (length <= 0)
					continue;
				int count = (int)Math.ceil(length / step);
				for (int i = 0; i < count; i++) {
					measure.getPosTan(length * i / count, position, null);
					result.append(String.format(java.util.Locale.US, "%s %.3f %.3f ", i == 0 ? "M" : "L", position[0], position[1]));
				}
				if (measure.isClosed())
					result.append("Z ");
				else {
					measure.getPosTan(length, position, null);
					result.append(String.format(java.util.Locale.US, "L %.3f %.3f ", position[0], position[1]));
				}
			} while (measure.nextContour());
			return result.toString();
		@}
	}
}
