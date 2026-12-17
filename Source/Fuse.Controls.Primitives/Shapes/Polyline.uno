using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;

namespace Fuse.Controls
{
	static class PointList
	{
		public static float2[] Parse(string text)
		{
			var points = new List<float2>();
			if (string.IsNullOrEmpty(text))
				return points.ToArray();

			var numbers = new List<float>();
			var number = "";
			for (int i = 0; i <= text.Length; ++i)
			{
				var c = i < text.Length ? text[i] : ' ';
				if (c == ' ' || c == ',' || c == ';' || c == '\t' || c == '\n' || c == '\r')
				{
					if (number.Length > 0)
					{
						float value = 0.0f;
						if (float.TryParse(number, out value))
							numbers.Add(value);
						else
							Fuse.Diagnostics.UserError("Not a number in Points: " + number, text);
						number = "";
					}
				}
				else
					number += c;
			}

			if (numbers.Count % 2 != 0)
				Fuse.Diagnostics.UserError("Points needs an even number of values (x,y pairs)", text);

			for (int i = 0; i + 1 < numbers.Count; i += 2)
				points.Add(float2(numbers[i], numbers[i + 1]));
			return points.ToArray();
		}

		public static IList<LineSegment> ToSegments(float2[] points, float2 size, bool close)
		{
			var list = new List<LineSegment>();
			for (int i = 0; i < points.Length; ++i)
				list.Add(new LineSegment{
					Type = i == 0 ? LineSegmentType.Move : LineSegmentType.Straight,
					To = points[i] * size });
			if (close && points.Length > 2)
				list.Add(new LineSegment{ Type = LineSegmentType.Close });
			return list;
		}
	}

	/**
		Draws a line through a list of points.

		Polyline is a @Shape. It is meant to be stroked; a fill closes the line from its last point back to its first. The points are
		given as proportions of the size of the element, in a list of `x,y` pairs, so the drawing follows the layout.

		```xml
		<Polyline Width="100" Height="40" Points="0,1 0.25,0.2 0.5,0.7 0.75,0 1,0.5"
			StrokeColor="#22c55e" StrokeWidth="3" StrokeLineJoin="Round" />
		```

		Use @Polygon for a closed shape.
	*/
	public partial class Polyline : Shape
	{
		static Selector _pointsName = "Points";
		string _pointsText;
		float2[] _points = new float2[0];

		/**
			The points, as proportions of the size of the element: `x,y` pairs separated by spaces, commas or semicolons.
			For example `0,0 1,0 0.5,1`.
		*/
		public string Points
		{
			get { return _pointsText; }
			set
			{
				if (_pointsText != value)
				{
					_pointsText = value;
					_points = PointList.Parse(value);
					InvalidateSurfacePath();
					OnPropertyChanged(_pointsName);
				}
			}
		}

		protected override SurfacePath CreateSurfacePath(Surface surface)
		{
			return surface.CreatePath(GetOutlineSegments());
		}

		internal override IList<LineSegment> GetOutlineSegments()
		{
			return PointList.ToSegments(_points, ActualSize, false);
		}
	}

	/**
		Draws a closed shape through a list of points.

		Polygon is a @Shape that can have @Fills and @Strokes. The points are given as proportions of the size of the element,
		in a list of `x,y` pairs, so the shape follows the layout.

		```xml
		<Polygon Width="60" Height="60" Points="0.5,0 1,1 0,1" Color="#f59e0b" />
		```

		For a regular shape see @RegularPolygon and @Star.
	*/
	public partial class Polygon : Shape
	{
		static Selector _pointsName = "Points";
		string _pointsText;
		float2[] _points = new float2[0];

		/**
			The points, as proportions of the size of the element: `x,y` pairs separated by spaces, commas or semicolons.
			For example `0.5,0 1,1 0,1`. The last point is joined to the first.
		*/
		public string Points
		{
			get { return _pointsText; }
			set
			{
				if (_pointsText != value)
				{
					_pointsText = value;
					_points = PointList.Parse(value);
					InvalidateSurfacePath();
					OnPropertyChanged(_pointsName);
				}
			}
		}

		protected override SurfacePath CreateSurfacePath(Surface surface)
		{
			return surface.CreatePath(GetOutlineSegments());
		}

		internal override IList<LineSegment> GetOutlineSegments()
		{
			return PointList.ToSegments(_points, ActualSize, true);
		}
	}
}
