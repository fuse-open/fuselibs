using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;

namespace Fuse.Controls
{
	/** Where the text of a @PathText starts on its path. */
	public enum PathTextAnchor
	{
		/** The text starts at `StartOffset` from the start of the path. */
		Start,
		/** The text is centered on the path, then moved by `StartOffset`. */
		Middle,
		/** The text ends at the end of the path, then moved by `StartOffset`. */
		End,
	}

	/**
		Draws text along a path.

		The path is given as SVG path data in `Data`, in the same way as for a @Path, and `Value` is the text. Each letter is placed on the path and turned to follow it.
		The letters are the shape of the element, so `Fill`, `Color`, gradients and a @Stroke work as for any @Shape, including `LinearGradient`, `RadialGradient`,
		`AngularGradient` and `MeshGradient`. To see the path itself, put a second @Path with the same `Data` in the same place.

		```xml
		<PathText Data="M 10 80 C 60 -10, 140 -10, 190 80" Value="Text on a curve" FontSize="22" Color="#1d4ed8" />
		```

		The letters are positioned one by one and bring no shaping, so this is meant for short labels and not for scripts that join letters. Letters that do not fit on the path are left out.
		The element is as large as the path. The letters can reach outside of it.
	*/
	public class PathText : Path
	{
		static Selector _valueName = "Value";
		string _value = "";

		/** The text to draw. */
		public string Value
		{
			get { return _value; }
			set
			{
				if (_value != value)
				{
					_value = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_valueName);
				}
			}
		}

		static Selector _fontName = "Font";
		Fuse.Font _font;

		/** The font of the text. By default it is the platform font. */
		public Fuse.Font Font
		{
			get { return _font; }
			set
			{
				if (_font != value)
				{
					_font = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_fontName);
				}
			}
		}

		static Selector _fontSizeName = "FontSize";
		float _fontSize = 16;

		/** The size of the letters, in points. The default is `16`. */
		public float FontSize
		{
			get { return _fontSize; }
			set
			{
				if (_fontSize != value)
				{
					_fontSize = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_fontSizeName);
				}
			}
		}

		static Selector _startOffsetName = "StartOffset";
		float _startOffset;

		/** How far along the path the text is moved, in points, from where `TextAnchor` puts it. The default is `0`. */
		public float StartOffset
		{
			get { return _startOffset; }
			set
			{
				if (_startOffset != value)
				{
					_startOffset = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_startOffsetName);
				}
			}
		}

		static Selector _spacingName = "LetterSpacing";
		float _spacing;

		/** Extra space after each letter, in points. The default is `0`. */
		public float LetterSpacing
		{
			get { return _spacing; }
			set
			{
				if (_spacing != value)
				{
					_spacing = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_spacingName);
				}
			}
		}

		static Selector _textAnchorName = "TextAnchor";
		PathTextAnchor _anchor = PathTextAnchor.Start;

		/** Where on the path the text is placed. The default is `Start`. */
		public PathTextAnchor TextAnchor
		{
			get { return _anchor; }
			set
			{
				if (_anchor != value)
				{
					_anchor = value;
					InvalidateSurfacePath();
					OnPropertyChanged(_textAnchorName);
				}
			}
		}

		class Glyph
		{
			public float Advance;
			public List<LineSegment> Segments = new List<LineSegment>();
		}

		static Dictionary<string, Glyph> _glyphs = new Dictionary<string, Glyph>();

		Glyph GetGlyph(string character)
		{
			var key = (_font == null ? 0 : _font.GetHashCode()) + "|" + _fontSize + "|" + character;
			Glyph glyph;
			if (_glyphs.TryGetValue(key, out glyph))
				return glyph;

			glyph = new Glyph();
			var data = Fuse.Controls.Native.GlyphOutlines.Get(_font, _fontSize, character);
			if (data != null)
			{
				var newline = data.IndexOf('\n');
				if (newline > 0)
				{
					float.TryParse(data.Substring(0, newline), out glyph.Advance);
					var outline = data.Substring(newline + 1);
					if (outline.Length > 0)
						LineParser.ParseSVGPath(outline, glyph.Segments);
				}
			}
			_glyphs[key] = glyph;
			return glyph;
		}

		class Polyline
		{
			public List<float2> Points = new List<float2>();
			public List<float> Lengths = new List<float>();

			public float Length { get { return Lengths.Count == 0 ? 0.0f : Lengths[Lengths.Count - 1]; } }

			public void Add(float2 point)
			{
				if (Points.Count == 0)
				{
					Points.Add(point);
					Lengths.Add(0);
					return;
				}
				var d = Vector.Length(point - Points[Points.Count - 1]);
				if (d <= 0)
					return;
				Points.Add(point);
				Lengths.Add(Lengths[Lengths.Count - 1] + d);
			}

			public void At(float distance, out float2 position, out float2 tangent)
			{
				int i = 1;
				while (i < Points.Count - 1 && Lengths[i] < distance)
					++i;
				var a = Points[i - 1];
				var b = Points[i];
				var span = Lengths[i] - Lengths[i - 1];
				var t = span > 0 ? Math.Clamp((distance - Lengths[i - 1]) / span, 0.0f, 1.0f) : 0.0f;
				position = a + (b - a) * t;
				tangent = Vector.Normalize(b - a);
			}
		}

		static Polyline Flatten(IList<LineSegment> segments)
		{
			var line = new Polyline();
			var current = float2(0);
			var start = float2(0);
			var arcs = new List<LineSegment>();
			bool moved = false;
			for (int i = 0; i < segments.Count; ++i)
			{
				var segment = segments[i];
				switch (segment.Type)
				{
					case LineSegmentType.Move:
						if (moved)
							return line;
						moved = true;
						start = current = segment.To;
						line.Add(current);
						break;
					case LineSegmentType.Straight:
						current = segment.To;
						line.Add(current);
						break;
					case LineSegmentType.BezierCurve:
						AddBezier(line, current, segment);
						current = segment.To;
						break;
					case LineSegmentType.EllipticArc:
						arcs.Clear();
						SurfaceUtil.EllipticArcToBezierCurve(current, segment, arcs);
						for (int j = 0; j < arcs.Count; ++j)
						{
							AddBezier(line, current, arcs[j]);
							current = arcs[j].To;
						}
						current = segment.To;
						break;
					case LineSegmentType.Close:
						line.Add(start);
						current = start;
						break;
				}
			}
			return line;
		}

		static void AddBezier(Polyline line, float2 from, LineSegment curve)
		{
			const int steps = 24;
			for (int i = 1; i <= steps; ++i)
			{
				var t = (float)i / steps;
				var u = 1 - t;
				line.Add(u * u * u * from + 3 * u * u * t * curve.A + 3 * u * t * t * curve.B + t * t * t * curve.To);
			}
		}

		protected override void InvalidateSurfacePath()
		{
			base.InvalidateSurfacePath();
			InvalidateRenderBounds();
		}

		protected override Rect CalcShapeExtents()
		{
			var extents = base.CalcShapeExtents();
			var outline = GetOutlineSegments();
			if (outline == null || outline.Count == 0)
				return extents;
			var bounds = LineMetrics.GetBounds(outline);
			return new Rect(
				Math.Min(extents.Minimum.X, bounds.Minimum.X), Math.Min(extents.Minimum.Y, bounds.Minimum.Y),
				Math.Max(extents.Maximum.X, bounds.Maximum.X), Math.Max(extents.Maximum.Y, bounds.Maximum.Y));
		}

		internal override IList<LineSegment> GetSegments()
		{
			var result = new List<LineSegment>();
			if (string.IsNullOrEmpty(_value))
				return result;

			var guide = Flatten(base.GetSegments());
			var length = guide.Length;
			if (guide.Points.Count < 2 || length <= 0)
				return result;

			var glyphs = new Glyph[_value.Length];
			var total = 0.0f;
			for (int i = 0; i < _value.Length; ++i)
			{
				glyphs[i] = GetGlyph(_value.Substring(i, 1));
				total += glyphs[i].Advance + (i < _value.Length - 1 ? _spacing : 0);
			}

			var distance = _startOffset;
			if (_anchor == PathTextAnchor.Middle)
				distance += (length - total) * 0.5f;
			else if (_anchor == PathTextAnchor.End)
				distance += length - total;

			for (int i = 0; i < glyphs.Length; ++i)
			{
				var glyph = glyphs[i];
				var middle = distance + glyph.Advance * 0.5f;
				distance += glyph.Advance + _spacing;
				if (glyph.Segments.Count == 0 || middle < 0 || middle > length)
					continue;

				float2 position, tangent;
				guide.At(middle, out position, out tangent);
				var normal = float2(-tangent.Y, tangent.X);
				var half = glyph.Advance * 0.5f;
				for (int j = 0; j < glyph.Segments.Count; ++j)
				{
					var segment = glyph.Segments[j];
					if (segment.Type == LineSegmentType.Close)
					{
						result.Add(segment);
						continue;
					}
					segment.To = Place(segment.To, position, tangent, normal, half);
					if (segment.Type == LineSegmentType.BezierCurve)
					{
						segment.A = Place(segment.A, position, tangent, normal, half);
						segment.B = Place(segment.B, position, tangent, normal, half);
					}
					result.Add(segment);
				}
			}
			return result;
		}

		static float2 Place(float2 point, float2 position, float2 tangent, float2 normal, float half)
		{
			return position + tangent * (point.X - half) + normal * point.Y;
		}
	}
}
