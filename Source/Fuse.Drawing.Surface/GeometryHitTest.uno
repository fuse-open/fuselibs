using Uno;
using Uno.Collections;

namespace Fuse.Drawing
{
	/** Point-in-shape test on line segments. */
	public static class GeometryHitTest
	{
		const int _curveSteps = 16;

		public static bool Contains(IList<LineSegment> segments, float2 point, bool evenOdd)
		{
			return ContainsEdges(Edges(segments), point, evenOdd);
		}

		/** The outline as a list of straight edges, `XY` to `ZW`, with every sub-shape closed. Curves are cut into straight pieces. */
		public static float4[] Edges(IList<LineSegment> segments)
		{
			var edges = new List<float4>();
			var current = float2(0);
			var start = float2(0);
			var arcs = new List<LineSegment>();
			var open = false;

			for (int i = 0; i < segments.Count; ++i)
			{
				var s = segments[i];
				switch (s.Type)
				{
					case LineSegmentType.Move:
						if (open)
							edges.Add(float4(current, start));
						current = start = s.To;
						open = true;
						break;
					case LineSegmentType.Straight:
						edges.Add(float4(current, s.To));
						current = s.To;
						open = true;
						break;
					case LineSegmentType.BezierCurve:
						AddBezier(edges, current, s.A, s.B, s.To);
						current = s.To;
						open = true;
						break;
					case LineSegmentType.EllipticArc:
						arcs.Clear();
						SurfaceUtil.EllipticArcToBezierCurve(current, s, arcs);
						var from = current;
						for (int j = 0; j < arcs.Count; ++j)
						{
							AddBezier(edges, from, arcs[j].A, arcs[j].B, arcs[j].To);
							from = arcs[j].To;
						}
						current = s.To;
						open = true;
						break;
					case LineSegmentType.Close:
						edges.Add(float4(current, start));
						current = start;
						open = false;
						break;
				}
			}
			if (open)
				edges.Add(float4(current, start));
			return edges.ToArray();
		}

		public static bool ContainsEdges(float4[] edges, float2 point, bool evenOdd)
		{
			var winding = 0;
			for (int i = 0; i < edges.Length; ++i)
				winding += Edge(edges[i].XY, edges[i].ZW, point);
			return evenOdd ? (winding & 1) != 0 : winding != 0;
		}

		static void AddBezier(List<float4> edges, float2 p0, float2 p1, float2 p2, float2 p3)
		{
			var prev = p0;
			for (int i = 1; i <= _curveSteps; ++i)
			{
				var t = i / (float)_curveSteps;
				var u = 1 - t;
				var next = u*u*u*p0 + 3*u*u*t*p1 + 3*u*t*t*p2 + t*t*t*p3;
				edges.Add(float4(prev, next));
				prev = next;
			}
		}

		static int Edge(float2 a, float2 b, float2 p)
		{
			var cross = (b.X - a.X) * (p.Y - a.Y) - (p.X - a.X) * (b.Y - a.Y);
			if (a.Y <= p.Y)
			{
				if (b.Y > p.Y && cross > 0)
					return 1;
			}
			else if (b.Y <= p.Y && cross < 0)
				return -1;
			return 0;
		}
	}
}
