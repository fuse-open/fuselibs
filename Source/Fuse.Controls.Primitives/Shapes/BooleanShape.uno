using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;
using Fuse.Elements;

namespace Fuse.Controls
{
	/** How the shapes inside a @BooleanShape are combined. */
	public enum ShapeOperation
	{
		/** The area covered by any of the shapes. */
		Union,
		/** The area of the first shape without the areas of the others. */
		Subtract,
		/** The area covered by all of the shapes. */
		Intersect,
		/** The area covered by an odd number of the shapes, so overlaps are left out. */
		Exclude,
	}

	/**
		Combines the shapes inside it into one shape, which can have @Fills and @Strokes like any other @Shape.

		The shapes inside are laid out like in any other panel, with `Alignment`, `Margin`, `Width` and the rest, and can be rotated, scaled and moved with transforms. Only their
		outline is used: they are not drawn themselves, unless they have a fill or a stroke of their own.

		```xml
		<BooleanShape Operation="Subtract" Width="120" Height="120" Color="#3b82f6">
			<Rectangle CornerRadius="24" />
			<Circle Width="60" Height="60" Alignment="Center" />
		</BooleanShape>
		```

		With `Subtract` the first shape is the one that is cut, the others are removed from it. @Rectangle, @Circle, @Ellipse, @Path, @Star, @Polygon, @Polyline, @Ring and @Arc can be used.
		The result is drawn by the platform: through CoreGraphics on iOS 16 and later and through `android.graphics.Path` on Android, also inside a @GraphicsView.

		Strokes with an `Alignment` of `Inside` or `Outside` or an `Offset` are drawn on the outline itself, and `Edges` is not supported.
	*/
	public class BooleanShape : Shape
	{
		static Selector _operationName = "Operation";
		ShapeOperation _operation = ShapeOperation.Union;

		/** How the shapes inside are combined. The default is `Union`. */
		public ShapeOperation Operation
		{
			get { return _operation; }
			set
			{
				if (_operation != value)
				{
					_operation = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_operationName);
				}
			}
		}

		protected override bool OnInvalidateRenderBounds()
		{
			InvalidateSurfacePath();
			return base.OnInvalidateRenderBounds();
		}

		static PathOperation ToPathOperation(ShapeOperation operation)
		{
			switch (operation)
			{
				case ShapeOperation.Subtract: return PathOperation.Subtract;
				case ShapeOperation.Intersect: return PathOperation.Intersect;
				case ShapeOperation.Exclude: return PathOperation.Exclude;
				default: return PathOperation.Union;
			}
		}

		static float2 Apply(float4x4 transform, float2 point)
		{
			return Vector.Transform(float4(point, 0, 1), transform).XY;
		}

		static List<LineSegment> Flatten(IList<LineSegment> segments, float4x4 transform)
		{
			var result = new List<LineSegment>();
			var current = float2(0);
			var start = float2(0);
			var arcs = new List<LineSegment>();
			for (int i = 0; i < segments.Count; ++i)
			{
				var segment = segments[i];
				switch (segment.Type)
				{
					case LineSegmentType.EllipticArc:
						arcs.Clear();
						SurfaceUtil.EllipticArcToBezierCurve(current, segment, arcs);
						for (int j = 0; j < arcs.Count; ++j)
							result.Add(Transformed(arcs[j], transform));
						current = segment.To;
						break;
					case LineSegmentType.Close:
						result.Add(segment);
						current = start;
						break;
					case LineSegmentType.Move:
						start = segment.To;
						current = segment.To;
						result.Add(Transformed(segment, transform));
						break;
					default:
						current = segment.To;
						result.Add(Transformed(segment, transform));
						break;
				}
			}
			return result;
		}

		static LineSegment Transformed(LineSegment segment, float4x4 transform)
		{
			segment.To = Apply(transform, segment.To);
			if (segment.Type == LineSegmentType.BezierCurve)
			{
				segment.A = Apply(transform, segment.A);
				segment.B = Apply(transform, segment.B);
			}
			return segment;
		}

		internal override bool ClipUsesEvenOdd { get { return true; } }

		internal override IList<LineSegment> GetGeometrySegments()
		{
			IList<LineSegment> result = null;
			var operation = ToPathOperation(Operation);
			for (var child = FirstChild<Visual>(); child != null; child = child.NextSibling<Visual>())
			{
				var shape = child as Shape;
				if (shape == null || shape.Visibility == Visibility.Collapsed)
					continue;

				var segments = shape.GetGeometrySegments();
				if (segments == null)
					continue;

				var flat = Flatten(segments, shape.LocalTransform);
				if (result == null)
				{
					result = flat;
					continue;
				}

				result = PathGeometry.Combine(result, flat, operation);
				if (result == null)
					return null;
			}
			return result ?? new List<LineSegment>();
		}

		bool _warned;

		protected override SurfacePath CreateSurfacePath(Surface surface)
		{
			SurfacePath result = null;
			var operation = ToPathOperation(Operation);
			for (var child = FirstChild<Visual>(); child != null; child = child.NextSibling<Visual>())
			{
				var shape = child as Shape;
				if (shape == null || shape.Visibility == Visibility.Collapsed)
					continue;

				var segments = shape.GetGeometrySegments();
				if (segments == null)
					continue;

				var path = surface.CreatePath(Flatten(segments, shape.LocalTransform));
				if (result == null)
				{
					result = path;
					continue;
				}

				var combined = surface.CombinePaths(result, path, operation);
				surface.DisposePath(path);
				if (combined == null)
				{
					if (!_warned)
					{
						_warned = true;
						Fuse.Diagnostics.UserWarning( "BooleanShape needs iOS 16 or later, or Android", this );
					}
					break;
				}
				surface.DisposePath(result);
				result = combined;
			}

			return result ?? surface.CreatePath(new List<LineSegment>());
		}
	}
}
