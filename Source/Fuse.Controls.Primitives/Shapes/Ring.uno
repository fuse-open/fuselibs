using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;

namespace Fuse.Controls
{
	/**
		Draws a ring, or a slice of one.

		Ring is a @Shape that can have @Fills and @Strokes. It is a circle with a hole in the middle, so a fill, for instance a gradient,
		does not cover the hole. The circle is as large as fits in the element.

		```xml
		<Ring Width="120" Height="120" InnerRadius="0.7" Color="#3b82f6" />
		```

		`StartAngle`, `EndAngle` and `LengthAngle` (and the `Degrees` versions) work as on @Circle, and draw only a part of the ring. An `InnerRadius` of `0`
		gives a pie slice:

		```xml
		<Ring Width="120" Height="120" InnerRadius="0" StartAngleDegrees="-90" LengthAngleDegrees="120" Color="#f59e0b" />
		```

		To draw only the outline of a circle or an arc, with a @Stroke, use @Circle or @Arc.
	*/
	public partial class Ring : EllipticalShape
	{
		static Selector _innerRadiusName = "InnerRadius";
		float _innerRadius = 0.6f;

		/**
			The radius of the hole, as a proportion of the radius of the ring, from `0` (no hole) to `1`. The default is `0.6`.
		*/
		public float InnerRadius
		{
			get { return _innerRadius; }
			set
			{
				if (_innerRadius != value)
				{
					_innerRadius = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_innerRadiusName);
				}
			}
		}

		protected override SurfacePath CreateSurfacePath(Surface surface)
		{
			return surface.CreatePath(GetOutlineSegments());
		}

		internal override IList<LineSegment> GetOutlineSegments()
		{
			var center = ActualSize / 2;
			var outer = Math.Min(ActualSize.X, ActualSize.Y) * 0.5f;
			var inner = outer * Math.Clamp(InnerRadius, 0.0f, 1.0f);
			var list = new LineSegments();

			if (!UseAngle)
			{
				list.MoveTo(center + float2(outer, 0));
				list.EllipticArcTo(center - float2(outer, 0), float2(outer), 0, true, true);
				list.EllipticArcTo(center + float2(outer, 0), float2(outer), 0, true, true);
				list.ClosePath();
				if (inner > 0)
				{
					list.MoveTo(center + float2(inner, 0));
					list.EllipticArcTo(center - float2(inner, 0), float2(inner), 0, true, false);
					list.EllipticArcTo(center + float2(inner, 0), float2(inner), 0, true, false);
					list.ClosePath();
				}
				return list.Segments;
			}

			var startAngle = StartAngle;
			var endAngle = EffectiveEndAngle;
			var forward = startAngle < endAngle;
			var s = float2(Math.Cos(startAngle), Math.Sin(startAngle));
			var m = float2(Math.Cos((startAngle + endAngle) / 2), Math.Sin((startAngle + endAngle) / 2));
			var e = float2(Math.Cos(endAngle), Math.Sin(endAngle));

			list.MoveTo(center + s * outer);
			list.EllipticArcTo(center + m * outer, float2(outer), 0, false, forward);
			list.EllipticArcTo(center + e * outer, float2(outer), 0, false, forward);
			if (inner > 0)
			{
				list.LineTo(center + e * inner);
				list.EllipticArcTo(center + m * inner, float2(inner), 0, false, !forward);
				list.EllipticArcTo(center + s * inner, float2(inner), 0, false, !forward);
			}
			else
				list.LineTo(center);
			list.ClosePath();
			return list.Segments;
		}
	}
}
