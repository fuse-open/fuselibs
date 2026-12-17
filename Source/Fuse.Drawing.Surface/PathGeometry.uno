using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Drawing
{
	/**
		Boolean operations on lists of line segments, done by the platform. This works without a surface, so the result can be used where only
		the outline is needed, for example to clip to it.
	*/
	[Require("xcode.framework", "CoreGraphics")]
	[ForeignInclude(Language.ObjC, "CoreGraphics/CoreGraphics.h")]
	public static class PathGeometry
	{
		/** Combines two outlines. The result has lines and curves only. Returns `null` where the platform cannot do it. */
		public static IList<LineSegment> Combine(IList<LineSegment> a, IList<LineSegment> b, PathOperation operation)
		{
			string data = null;
			if defined(iOS)
			{
				var first = Encode(a);
				var second = Encode(b);
				data = IosCombine(first, first.Length, second, second.Length, (int)operation);
			}
			else if defined(Android)
			{
				data = AndroidCombine(Encode(a), Encode(b), (int)operation);
			}
			if (data == null)
				return null;

			var result = new List<LineSegment>();
			if (data.Length > 0)
				LineParser.ParseSVGPath(data, result);
			return result;
		}

		static float[] Encode(IList<LineSegment> segments)
		{
			var curves = new List<LineSegment>();
			var current = float2(0);
			var start = float2(0);
			var arcs = new List<LineSegment>();
			for (int i = 0; i < segments.Count; ++i)
			{
				var s = segments[i];
				if (s.Type == LineSegmentType.EllipticArc)
				{
					arcs.Clear();
					SurfaceUtil.EllipticArcToBezierCurve(current, s, arcs);
					for (int j = 0; j < arcs.Count; ++j)
						curves.Add(arcs[j]);
					current = s.To;
					continue;
				}
				if (s.Type == LineSegmentType.Move)
					start = s.To;
				current = s.Type == LineSegmentType.Close ? start : s.To;
				curves.Add(s);
			}

			var result = new float[curves.Count * 7];
			for (int i = 0; i < curves.Count; ++i)
			{
				var s = curves[i];
				var o = i * 7;
				result[o] = s.Type == LineSegmentType.Move ? 0 : s.Type == LineSegmentType.Straight ? 1 : s.Type == LineSegmentType.BezierCurve ? 2 : 3;
				if (s.Type != LineSegmentType.Close)
				{
					result[o + 1] = s.To.X;
					result[o + 2] = s.To.Y;
				}
				if (s.Type == LineSegmentType.BezierCurve)
				{
					result[o + 3] = s.A.X;
					result[o + 4] = s.A.Y;
					result[o + 5] = s.B.X;
					result[o + 6] = s.B.Y;
				}
			}
			return result;
		}

		[Foreign(Language.ObjC)]
		extern(iOS) static string IosCombine(float[] a, int aCount, float[] b, int bCount, int operation)
		@{
			if (@available(iOS 16.0, *))
			{
				CGMutablePathRef paths[2] = { CGPathCreateMutable(), CGPathCreateMutable() };
				for (int p = 0; p < 2; p++)
				{
					id<UnoArray> values = p == 0 ? a : b;
					int count = p == 0 ? aCount : bCount;
					for (int i = 0; i + 6 < count; i += 7)
					{
						int type = (int)[values[i] floatValue];
						CGFloat v1 = [values[i + 1] floatValue], v2 = [values[i + 2] floatValue];
						if (type == 0) CGPathMoveToPoint(paths[p], NULL, v1, v2);
						else if (type == 1) CGPathAddLineToPoint(paths[p], NULL, v1, v2);
						else if (type == 2) CGPathAddCurveToPoint(paths[p], NULL, [values[i + 3] floatValue], [values[i + 4] floatValue], [values[i + 5] floatValue], [values[i + 6] floatValue], v1, v2);
						else CGPathCloseSubpath(paths[p]);
					}
				}
				CGPathRef combined = NULL;
				switch (operation)
				{
					case 0: combined = CGPathCreateCopyByUnioningPath(paths[0], paths[1], false); break;
					case 1: combined = CGPathCreateCopyBySubtractingPath(paths[0], paths[1], false); break;
					case 2: combined = CGPathCreateCopyByIntersectingPath(paths[0], paths[1], false); break;
					case 3: combined = CGPathCreateCopyBySymmetricDifferenceOfPath(paths[0], paths[1], false); break;
				}
				CGPathRelease(paths[0]);
				CGPathRelease(paths[1]);
				if (combined == NULL)
					return nil;

				NSMutableString* result = [NSMutableString string];
				__block CGPoint current = CGPointZero;
				CGPathApplyWithBlock(combined, ^(const CGPathElement* e) {
					switch (e->type)
					{
						case kCGPathElementMoveToPoint:
							[result appendFormat:@"M %.4f %.4f ", e->points[0].x, e->points[0].y];
							current = e->points[0];
							break;
						case kCGPathElementAddLineToPoint:
							[result appendFormat:@"L %.4f %.4f ", e->points[0].x, e->points[0].y];
							current = e->points[0];
							break;
						case kCGPathElementAddQuadCurveToPoint:
						{
							CGPoint q = e->points[0], p = e->points[1];
							[result appendFormat:@"C %.4f %.4f %.4f %.4f %.4f %.4f ",
								current.x + (q.x - current.x) * 2.0 / 3.0, current.y + (q.y - current.y) * 2.0 / 3.0,
								p.x + (q.x - p.x) * 2.0 / 3.0, p.y + (q.y - p.y) * 2.0 / 3.0, p.x, p.y];
							current = p;
							break;
						}
						case kCGPathElementAddCurveToPoint:
							[result appendFormat:@"C %.4f %.4f %.4f %.4f %.4f %.4f ", e->points[0].x, e->points[0].y, e->points[1].x, e->points[1].y, e->points[2].x, e->points[2].y];
							current = e->points[2];
							break;
						case kCGPathElementCloseSubpath:
							[result appendString:@"Z "];
							break;
					}
				});
				CGPathRelease(combined);
				return result;
			}
			return nil;
		@}

		[Foreign(Language.Java)]
		extern(Android) static string AndroidCombine(float[] a, float[] b, int operation)
		@{
			android.graphics.Path[] paths = new android.graphics.Path[] { new android.graphics.Path(), new android.graphics.Path() };
			float[][] values = new float[][] { a.copyArray(), b.copyArray() };
			for (int p = 0; p < 2; p++) {
				float[] v = values[p];
				for (int i = 0; i + 6 < v.length; i += 7) {
					int type = (int)v[i];
					if (type == 0) paths[p].moveTo(v[i + 1], v[i + 2]);
					else if (type == 1) paths[p].lineTo(v[i + 1], v[i + 2]);
					else if (type == 2) paths[p].cubicTo(v[i + 3], v[i + 4], v[i + 5], v[i + 6], v[i + 1], v[i + 2]);
					else paths[p].close();
				}
			}
			android.graphics.Path.Op[] ops = new android.graphics.Path.Op[] {
				android.graphics.Path.Op.UNION, android.graphics.Path.Op.DIFFERENCE,
				android.graphics.Path.Op.INTERSECT, android.graphics.Path.Op.XOR };
			android.graphics.Path result = new android.graphics.Path(paths[0]);
			if (!result.op(paths[1], ops[operation]))
				return null;

			StringBuilder text = new StringBuilder();
			android.graphics.PathMeasure measure = new android.graphics.PathMeasure(result, false);
			float[] position = new float[2];
			do {
				float length = measure.getLength();
				if (length <= 0)
					continue;
				int count = (int)Math.ceil(length / 0.25f);
				for (int i = 0; i < count; i++) {
					measure.getPosTan(length * i / count, position, null);
					text.append(String.format(java.util.Locale.US, "%s %.3f %.3f ", i == 0 ? "M" : "L", position[0], position[1]));
				}
				if (measure.isClosed())
					text.append("Z ");
				else {
					measure.getPosTan(length, position, null);
					text.append(String.format(java.util.Locale.US, "L %.3f %.3f ", position[0], position[1]));
				}
			} while (measure.nextContour());
			return text.toString();
		@}
	}
}
