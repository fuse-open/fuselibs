using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.UX;

namespace Fuse.Drawing
{
	/** The look of a @Pattern. */
	public enum PatternKind
	{
		/** Parallel lines. */
		Stripes,
		/** Lines in two directions at right angles, which make squares. */
		Grid,
		/** Round dots in rows and columns. */
		Dots,
		/** Squares in two alternating colors. */
		Checkers,
		/** Plus signs in rows and columns. */
		Crosses,
		/** Wavy lines. */
		Waves,
		/** Zigzag lines. */
		Zigzag,
		/** Diamonds in rows and columns. */
		Diamonds,
		/** A brick wall: `Color` is the mortar. */
		Bricks,
		/** Triangles pointing up, with triangles pointing down in between. */
		Triangles,
		/** The shape given in `Data` repeats in every cell. */
		Custom,
	}

	/**
		A repeating pattern @Brush: stripes, a grid, dots, a checkerboard and more, or your own tile, without needing an image.

		```xml
		<Rectangle Width="200" Height="40" CornerRadius="8">
			<Pattern Kind="Stripes" Color="#ffffff55" BackgroundColor="#2563eb" CellSize="14" AngleDegrees="45" />
		</Rectangle>
		```

		The pattern repeats every `CellSize` points. For `Stripes` and `Grid`, `Thickness` is the width of a line, for `Dots` the diameter of a dot, and `Checkers`
		has squares of `CellSize` in `Color` and `BackgroundColor`. `AngleDegrees` turns the pattern, around the top-left corner of the shape, and `Shift` moves it.
		`Color` is drawn on top of `BackgroundColor`, which is transparent by default.

		## Your own tile

		With `Kind="Custom"` the shape in `Data` is repeated in every cell. `Data` is SVG path data in a box of 100 by 100 units, which is one cell:
		```xml
		<Rectangle Width="240" Height="120">
			<Pattern Kind="Custom" CellSize="32" Color="#f59e0b" BackgroundColor="#1e293b"
				Data="M 50,10 L 61,38 L 90,38 L 67,56 L 76,85 L 50,68 L 24,85 L 33,56 L 10,38 L 39,38 Z" />
		</Rectangle>
		```
		Several shapes can be combined in one `Data`, and `FillRule` decides what happens where they overlap. A shape that reaches beyond the box is cut
		off at the edge of the cell. The shape is drawn in `Color` on top of `BackgroundColor`, like the other kinds.

		This brush works on strokes as well as fills of shapes, but not on text.
	*/
	public sealed class Pattern: DynamicBrush
	{
		int _tileVersion;

		/** Changes whenever something that is baked into the tile changes. The angle and the shift are not, they are applied when the tile is drawn. */
		public int TileVersion { get { return _tileVersion; } }

		static Selector _kindName = "Kind";
		PatternKind _kind = PatternKind.Stripes;

		/** The look of the pattern. The default is `Stripes`. */
		public PatternKind Kind
		{
			get { return _kind; }
			set { if (_kind != value) { _kind = value; _tileVersion++; OnPropertyChanged(_kindName); } }
		}

		static Selector _colorName = "Color";
		float4 _color = float4(0, 0, 0, 1);

		/** The color of the stripes, lines, dots or the dark squares. The default is black. */
		public float4 Color
		{
			get { return _color; }
			set { if (_color != value) { _color = value; _tileVersion++; OnPropertyChanged(_colorName); } }
		}

		static Selector _backgroundName = "BackgroundColor";
		float4 _background = float4(0);

		/** The color in between. The default is transparent. */
		public float4 BackgroundColor
		{
			get { return _background; }
			set { if (_background != value) { _background = value; _tileVersion++; OnPropertyChanged(_backgroundName); } }
		}

		static Selector _cellSizeName = "CellSize";
		float _cellSize = 12;

		/** The distance after which the pattern repeats, in points. The default is `12`. */
		public float CellSize
		{
			get { return _cellSize; }
			set { if (_cellSize != value) { _cellSize = value; _tileVersion++; OnPropertyChanged(_cellSizeName); } }
		}

		static Selector _thicknessName = "Thickness";
		float _thickness = -1;
		bool _hasThickness;

		/**
			The width of the lines, the diameter of the dots or the width of the diamonds, in points. For `Crosses` it is the width of the arms and for `Waves`,
			`Zigzag` and `Bricks` the width of the line or the mortar. By default it is a quarter of `CellSize`, and a half for `Dots` and `Diamonds`.
		*/
		public float Thickness
		{
			get { return _hasThickness ? _thickness : (_kind == PatternKind.Dots || _kind == PatternKind.Diamonds ? 0.5f : 0.25f) * _cellSize; }
			set { _hasThickness = true; if (_thickness != value) { _thickness = value; _tileVersion++; OnPropertyChanged(_thicknessName); } }
		}

		static Selector _dataName = "Data";
		string _data;
		float4[] _edges;

		/** The shape of the tile for `Kind="Custom"`, as SVG path data in a box of 100 by 100 units that is one cell. */
		public string Data
		{
			get { return _data; }
			set { if (_data != value) { _data = value; _edges = null; _tileVersion++; OnPropertyChanged(_dataName); } }
		}

		static Selector _fillRuleName = "FillRule";
		FillRule _fillRule = FillRule.NonZero;

		/** Which areas inside the shape in `Data` are filled, where it crosses itself or shapes overlap. The default is `NonZero`. */
		public FillRule FillRule
		{
			get { return _fillRule; }
			set { if (_fillRule != value) { _fillRule = value; _tileVersion++; OnPropertyChanged(_fillRuleName); } }
		}

		float4[] TileEdges
		{
			get
			{
				if (_edges == null)
				{
					var segments = new List<LineSegment>();
					if (!string.IsNullOrEmpty(_data))
						LineParser.ParseSVGPath(_data, segments);
					_edges = GeometryHitTest.Edges(segments);
				}
				return _edges;
			}
		}

		static Selector _angleName = "AngleDegrees";
		float _angle;

		/** The rotation of the pattern, in degrees. The default is `0`. */
		public float AngleDegrees
		{
			get { return _angle; }
			set { if (_angle != value) { _angle = value; OnPropertyChanged(_angleName); } }
		}

		static Selector _shiftName = "Shift";
		float2 _shift;

		/** Moves the pattern, in points. */
		public float2 Shift
		{
			get { return _shift; }
			set { if (_shift != value) { _shift = value; OnPropertyChanged(_shiftName); } }
		}

		public override bool IsCompletelyTransparent
		{
			get { return base.IsCompletelyTransparent || (_color.W == 0 && _background.W == 0); }
		}

		/** The distance after which the pattern repeats in both directions, in points. */
		public float Period { get { return Math.Max(_cellSize, 0.01f) * (_kind == PatternKind.Checkers || _kind == PatternKind.Bricks ? 2 : 1); } }

		/** How much of the point `u`, `v` is `Color`, with the point given in cells. */
		public float Coverage(float u, float v)
		{
			var cell = Math.Max(_cellSize, 0.01f);
			var fu = u - Math.Floor(u);
			var fv = v - Math.Floor(v);
			var line = Thickness / cell;
			switch (_kind)
			{
				case PatternKind.Stripes:
					return fu < line ? 1.0f : 0.0f;
				case PatternKind.Grid:
					return (fu < line || fv < line) ? 1.0f : 0.0f;
				case PatternKind.Dots:
				{
					var dx = fu - 0.5f;
					var dy = fv - 0.5f;
					var radius = line * 0.5f;
					return dx * dx + dy * dy < radius * radius ? 1.0f : 0.0f;
				}
				case PatternKind.Checkers:
					return (((int)Math.Floor(u) + (int)Math.Floor(v)) & 1) == 1 ? 1.0f : 0.0f;
				case PatternKind.Crosses:
				{
					var ax = Math.Abs(fu - 0.5f);
					var ay = Math.Abs(fv - 0.5f);
					var half = line * 0.5f;
					return ((ax < half && ay < 0.4f) || (ay < half && ax < 0.4f)) ? 1.0f : 0.0f;
				}
				case PatternKind.Waves:
				{
					var y = 0.5f + 0.25f * Math.Sin(fu * 2 * Math.PIf);
					return Math.Abs(fv - y) < line * 0.5f ? 1.0f : 0.0f;
				}
				case PatternKind.Zigzag:
				{
					var y = 0.25f + 0.5f * Math.Abs(2 * fu - 1);
					return Math.Abs(fv - y) < line * 0.5f ? 1.0f : 0.0f;
				}
				case PatternKind.Diamonds:
					return Math.Abs(fu - 0.5f) + Math.Abs(fv - 0.5f) < line * 0.5f ? 1.0f : 0.0f;
				case PatternKind.Bricks:
				{
					var row = ((int)Math.Floor(v)) & 1;
					var x = u - row;
					var half = x * 0.5f - Math.Floor(x * 0.5f);
					var joint = Math.Min(half, 1 - half) * 2;
					return (fv < line || joint < line) ? 1.0f : 0.0f;
				}
				case PatternKind.Triangles:
					return fv >= Math.Abs(2 * fu - 1) ? 1.0f : 0.0f;
				default:
					return GeometryHitTest.ContainsEdges(TileEdges, float2(fu * 100, fv * 100), _fillRule == FillRule.EvenOdd) ? 1.0f : 0.0f;
			}
		}

		/** The number of pixels on each side of the tile that `BakePremultipliedBytes` gives. */
		public int TilePixels(float pixelsPerPoint)
		{
			return Math.Clamp((int)Math.Floor(Period * pixelsPerPoint + 0.5f), 1, 512);
		}

		/** One period of the pattern as RGBA bytes with premultiplied alpha, `TilePixels` on each side. */
		public byte[] BakePremultipliedBytes(float pixelsPerPoint)
		{
			var size = TilePixels(pixelsPerPoint);
			var bytes = new byte[size * size * 4];
			var cell = Math.Max(_cellSize, 0.01f);
			var cellsPerTile = Period / cell;
			const int samples = 4;
			for (int y = 0; y < size; ++y)
			{
				for (int x = 0; x < size; ++x)
				{
					var t = 0.0f;
					for (int sy = 0; sy < samples; ++sy)
					for (int sx = 0; sx < samples; ++sx)
					{
						var u = (x + (sx + 0.5f) / samples) / size * cellsPerTile;
						var v = (y + (sy + 0.5f) / samples) / size * cellsPerTile;
						t += Coverage(u, v);
					}
					t /= samples * samples;
					var c = _background * (1 - t) + _color * t;
					var o = (y * size + x) * 4;
					bytes[o + 0] = (byte)(c.X * c.W * 255 + 0.5f);
					bytes[o + 1] = (byte)(c.Y * c.W * 255 + 0.5f);
					bytes[o + 2] = (byte)(c.Z * c.W * 255 + 0.5f);
					bytes[o + 3] = (byte)(c.W * 255 + 0.5f);
				}
			}
			return bytes;
		}

		/** The same as `BakePremultipliedBytes`, as packed ARGB with straight alpha, which is what `android.graphics.Bitmap` wants. */
		public int[] BakeArgb(float pixelsPerPoint)
		{
			var size = TilePixels(pixelsPerPoint);
			var cell = Math.Max(_cellSize, 0.01f);
			var cellsPerTile = Period / cell;
			var result = new int[size * size];
			const int samples = 4;
			for (int y = 0; y < size; ++y)
			{
				for (int x = 0; x < size; ++x)
				{
					var t = 0.0f;
					for (int sy = 0; sy < samples; ++sy)
					for (int sx = 0; sx < samples; ++sx)
					{
						var u = (x + (sx + 0.5f) / samples) / size * cellsPerTile;
						var v = (y + (sy + 0.5f) / samples) / size * cellsPerTile;
						t += Coverage(u, v);
					}
					t /= samples * samples;
					var premultiplied = _background * float4(_background.W, _background.W, _background.W, 1) * (1 - t)
						+ _color * float4(_color.W, _color.W, _color.W, 1) * t;
					var a = premultiplied.W;
					var straight = a > 0 ? float4(premultiplied.XYZ / a, a) : float4(0);
					result[y * size + x] = (int)Uno.Color.ToArgb(straight);
				}
			}
			return result;
		}

		texture2D _tile;
		int _tileUploaded = -1;
		int2 _tileSize;

		protected override void OnPrepare(DrawContext dc, float2 canvasSize)
		{
			var bakes = (int)_kind >= (int)PatternKind.Crosses;
			var size = bakes ? TilePixels(2) : 1;
			if (_tile == null || _tileSize.X != size)
			{
				if (_tile != null)
					_tile.Dispose();
				_tile = new texture2D(int2(size), Format.RGBA8888, false);
				_tileSize = int2(size);
				_tileUploaded = -1;
			}

			var version = bakes ? _tileVersion : -2;
			if (_tileUploaded != version)
			{
				_tile.Update(bakes ? BakePremultipliedBytes(2) : new byte[4]);
				_tileUploaded = version;
			}
		}

		protected override void OnUnpinned()
		{
			if (_tile != null)
			{
				_tile.Dispose();
				_tile = null;
				_tileUploaded = -1;
			}
			base.OnUnpinned();
		}

		float _radians: AngleDegrees * Math.PIf / 180;
		float2 patternPixel: req(TexCoord as float2) pixel TexCoord * CanvasSize - Shift;
		float2 patternPosition: float2(
			patternPixel.X * Math.Cos(_radians) + patternPixel.Y * Math.Sin(_radians),
			-patternPixel.X * Math.Sin(_radians) + patternPixel.Y * Math.Cos(_radians)) / Math.Max(CellSize, 0.01f);
		float2 patternCell: patternPosition;
		float2 patternFract: patternCell - Math.Floor(patternCell);
		float patternEdge: 0.5f / Math.Max(CellSize, 0.01f);
		float patternLine: Thickness / Math.Max(CellSize, 0.01f);
		float patternStripe: 1.0f - Math.SmoothStep(patternLine - patternEdge, patternLine + patternEdge, patternFract.X);
		float patternStripeY: 1.0f - Math.SmoothStep(patternLine - patternEdge, patternLine + patternEdge, patternFract.Y);
		float patternDot: 1.0f - Math.SmoothStep(patternLine * 0.5f - patternEdge, patternLine * 0.5f + patternEdge, Vector.Length(patternFract - float2(0.5f)));
		float patternChecker: Math.Fract(Math.Floor(patternCell.X) * 0.5f + Math.Floor(patternCell.Y) * 0.5f) > 0.25f ? 1.0f : 0.0f;
		float patternAmount: Kind == PatternKind.Stripes ? patternStripe
			: (Kind == PatternKind.Grid ? Math.Max(patternStripe, patternStripeY)
			: (Kind == PatternKind.Dots ? patternDot : patternChecker));
		float4 patternMix: BackgroundColor * (1.0f - patternAmount) + Color * patternAmount;
		float2 patternTileCell: patternPosition / (Period / Math.Max(CellSize, 0.01f));
		float2 patternTileUv: patternTileCell - Math.Floor(patternTileCell);
		float baked: (int)Kind >= (int)PatternKind.Crosses ? 1.0f : 0.0f;

		FinalColor: baked > 0.5f
			? sample(_tile, patternTileUv, Uno.Graphics.SamplerState.LinearClamp)
			: float4(patternMix.XYZ * patternMix.W, patternMix.W);
	}
}
