using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;

namespace Fuse.Controls
{
	/**
		Draws a straight line.

		Line is a @Shape that can have @Strokes. It has no fill. The ends of the line are given as proportions of the size of the element,
		so the line follows the layout: by default it runs along the middle from the left to the right edge.

		```xml
		<Line Height="2" StrokeColor="#e5e7eb" StrokeWidth="1" />
		```

		A diagonal, with round ends and dashes:

		```xml
		<Line Width="80" Height="80" StartPoint="0,0" EndPoint="1,1"
			StrokeColor="#3b82f6" StrokeWidth="4" StrokeDashLength="8">
		</Line>
		```
	*/
	public partial class Line : Shape
	{
		static Selector _startPointName = "StartPoint";
		float2 _startPoint = float2(0, 0.5f);

		/** Where the line starts, as a proportion of the size of the element. The default is `0, 0.5`. */
		public float2 StartPoint
		{
			get { return _startPoint; }
			set
			{
				if (_startPoint != value)
				{
					_startPoint = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_startPointName);
				}
			}
		}

		static Selector _endPointName = "EndPoint";
		float2 _endPoint = float2(1, 0.5f);

		/** Where the line ends, as a proportion of the size of the element. The default is `1, 0.5`. */
		public float2 EndPoint
		{
			get { return _endPoint; }
			set
			{
				if (_endPoint != value)
				{
					_endPoint = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_endPointName);
				}
			}
		}

		protected override SurfacePath CreateSurfacePath(Surface surface)
		{
			return surface.CreatePath(GetOutlineSegments());
		}

		internal override IList<LineSegment> GetOutlineSegments()
		{
			var list = new List<LineSegment>();
			list.Add(new LineSegment{ Type = LineSegmentType.Move, To = StartPoint * ActualSize });
			list.Add(new LineSegment{ Type = LineSegmentType.Straight, To = EndPoint * ActualSize });
			return list;
		}
	}
}
