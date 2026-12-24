using Uno;
using Fuse.Elements;

namespace Fuse.Physics
{
	static class Overlap
	{
		const int MaxPoints = 64;
		static float2[] _target = new float2[MaxPoints];
		static float2[] _source = new float2[MaxPoints];
		static float2[] _bufA = new float2[MaxPoints];
		static float2[] _bufB = new float2[MaxPoints];
		static float2[] _clip = new float2[4];

		static void Corners(Element e, float2[] dst)
		{
			var m = e.WorldTransform;
			var s = e.ActualSize;
			dst[0] = Vector.TransformCoordinate(float2(0, 0), m);
			dst[1] = Vector.TransformCoordinate(float2(s.X, 0), m);
			dst[2] = Vector.TransformCoordinate(s, m);
			dst[3] = Vector.TransformCoordinate(float2(0, s.Y), m);
		}

		static float SignedArea(float2[] p, int n)
		{
			float a = 0;
			for (int i = 0; i < n; i++)
			{
				var q = p[(i + 1) % n];
				a += p[i].X * q.Y - q.X * p[i].Y;
			}
			return a * 0.5f;
		}

		static float Side(float2 a, float2 b, float2 p)
		{
			return (b.X - a.X) * (p.Y - a.Y) - (b.Y - a.Y) * (p.X - a.X);
		}

		static int Clip(float2[] subject, int n, float2[] clip, int m)
		{
			var sign = SignedArea(clip, m) < 0 ? -1f : 1f;
			for (int i = 0; i < n; i++)
				_bufA[i] = subject[i];
			var input = _bufA;
			var output = _bufB;
			for (int e = 0; e < m && n > 0; e++)
			{
				var c0 = clip[e];
				var c1 = clip[(e + 1) % m];
				var k = 0;
				for (int i = 0; i < n && k < MaxPoints - 2; i++)
				{
					var p = input[i];
					var q = input[(i + 1) % n];
					var dp = Side(c0, c1, p) * sign;
					var dq = Side(c0, c1, q) * sign;
					if (dp >= 0)
						output[k++] = p;
					if ((dp >= 0) != (dq >= 0))
						output[k++] = p + (q - p) * (dp / (dp - dq));
				}
				n = k;
				var t = input;
				input = output;
				output = t;
			}
			for (int i = 0; i < n; i++)
				subject[i] = input[i];
			return n;
		}

		static int VisibleTarget(Element target)
		{
			Corners(target, _target);
			var n = 4;
			for (var v = target.Parent; v != null && n > 0; v = v.Parent)
			{
				var e = v as Element;
				if (e == null || !e.ClipToBounds)
					continue;
				Corners(e, _clip);
				n = Clip(_target, n, _clip, 4);
			}
			return n;
		}

		internal static float Ratio(Element source, Element target)
		{
			if (!target.IsVisible)
				return Float.MinValue;

			var tn = VisibleTarget(target);
			if (tn < 3)
				return Float.MinValue;
			var targetArea = Math.Abs(SignedArea(_target, tn));

			Corners(source, _source);
			var sourceArea = Math.Abs(SignedArea(_source, 4));
			if (targetArea < 0.001f || sourceArea < 0.001f)
				return Float.MinValue;

			var n = Clip(_source, 4, _target, tn);
			if (n < 3)
				return Float.MinValue;
			var area = Math.Abs(SignedArea(_source, n));
			if (area < 0.001f)
				return Float.MinValue;
			return area / Math.Min(sourceArea, targetArea);
		}

		internal static float PointerScore(float2 point, Element target)
		{
			if (!target.IsVisible)
				return Float.MinValue;
			var n = VisibleTarget(target);
			if (n < 3)
				return Float.MinValue;
			var area = SignedArea(_target, n);
			if (Math.Abs(area) < 0.001f)
				return Float.MinValue;
			var sign = area < 0 ? -1f : 1f;
			for (int i = 0; i < n; i++)
			{
				if (Side(_target[i], _target[(i + 1) % n], point) * sign < 0)
					return Float.MinValue;
			}
			return 1 + 1 / (1 + Math.Abs(area));
		}

		static float2 Center(Element e)
		{
			return Vector.TransformCoordinate(e.ActualSize * 0.5f, e.WorldTransform);
		}

		static float2 VisibleCenter(Element target)
		{
			var n = VisibleTarget(target);
			var area = n < 3 ? 0f : SignedArea(_target, n);
			if (Math.Abs(area) < 0.001f)
				return Center(target);
			var c = float2(0);
			for (int i = 0; i < n; i++)
			{
				var a = _target[i];
				var b = _target[(i + 1) % n];
				var cross = a.X * b.Y - b.X * a.Y;
				c += (a + b) * cross;
			}
			return c / (6 * area);
		}

		internal static float2 CenterOffset(Element source, Element target)
		{
			var space = source.Parent;
			var from = Center(source);
			var to = VisibleCenter(target);
			if (space == null)
				return to - from;
			return space.WindowToLocal(to) - space.WindowToLocal(from);
		}
	}
}
