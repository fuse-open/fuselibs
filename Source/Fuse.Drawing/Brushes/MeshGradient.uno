using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.UX;

namespace Fuse.Drawing
{
	/** A color of a @MeshGradient. */
	public sealed class MeshPoint: PropertyObject
	{
		static Selector _colorName = "Color";
		float4 _color = float4(1);

		/**
			The color at this point of the mesh.

			For more information on what notations Color supports, check out [this subpage](articles:ux-markup/literals#colors).
		*/
		public float4 Color
		{
			get { return _color; }
			set
			{
				if (_color != value)
				{
					_color = value;
					OnPropertyChanged(_colorName);
				}
			}
		}

		static Selector _xName = "X";
		float _x;
		/**
			Moves the point horizontally, as a fraction of the width of the shape. The default is `0`, the point stays at its place in the grid.
		*/
		public float X
		{
			get { return _x; }
			set
			{
				if (_x != value)
				{
					_x = value;
					OnPropertyChanged(_xName);
				}
			}
		}

		static Selector _yName = "Y";
		float _y;
		/**
			Moves the point vertically, as a fraction of the height of the shape. The default is `0`, the point stays at its place in the grid.
		*/
		public float Y
		{
			get { return _y; }
			set
			{
				if (_y != value)
				{
					_y = value;
					OnPropertyChanged(_yName);
				}
			}
		}

		public MeshPoint() {}

		public MeshPoint(float4 color)
		{
			_color = color;
		}
	}

	/**
		A mesh gradient @Brush.

		A mesh gradient blends the colors of a grid of points smoothly in all directions, which gives soft, organic color fields that a
		@LinearGradient or @RadialGradient cannot. The points are given row by row, from the top-left corner; `Columns` says how many
		there are in a row. The grid is stretched over the shape, so the first and last points are at the corners.

		```xml
		<Rectangle Width="240" Height="160" CornerRadius="16">
			<MeshGradient Columns="3">
				<MeshPoint Color="#f43f5e" /> <MeshPoint Color="#fb923c" /> <MeshPoint Color="#facc15" />
				<MeshPoint Color="#a855f7" /> <MeshPoint Color="#ec4899" /> <MeshPoint Color="#f97316" />
				<MeshPoint Color="#3b82f6" /> <MeshPoint Color="#06b6d4" /> <MeshPoint Color="#22c55e" />
			</MeshGradient>
		</Rectangle>
		```

		A mesh needs at least two rows and two columns, and a complete last row. Between the points the colors follow a smooth curve
		(Catmull-Rom), so the gradient passes through the colors of the points. The mesh is rendered into a small image that is stretched
		to the size of the shape, so it is cheap however large the shape is.

		A point can be moved with `X` and `Y`, as a fraction of the size of the shape, and its `Color`, `X` and `Y` can be animated or bound. The colors
		follow the moved points, which warps the gradient.

		This brush works on strokes as well as fills.
	*/
	public sealed class MeshGradient: DynamicBrush, IPropertyListener
	{
		const int BakeSize = 64;

		static Selector _pointsName = "Points";
		static Selector _columnsName = "Columns";
		static Selector _pointColorName = "Color";
		static Selector _pointXName = "X";
		static Selector _pointYName = "Y";

		RootableList<MeshPoint> _points = new RootableList<MeshPoint>();

		/** The points of the mesh, row by row. See `Columns`. */
		[UXContent]
		public IList<MeshPoint> Points { get { return _points; } }

		int _columns = 3;

		/** The number of points in each row. The default is `3`. */
		public int Columns
		{
			get { return _columns; }
			set
			{
				if (_columns != value)
				{
					_columns = value;
					_invalid = true;
					OnPropertyChanged(_columnsName);
				}
			}
		}

		public int Rows
		{
			get { return _columns > 0 ? _points.Count / _columns : 0; }
		}

		public bool IsValid
		{
			get { return _columns >= 2 && _points.Count >= _columns * 2 && _points.Count % _columns == 0; }
		}

		void IPropertyListener.OnPropertyChanged(PropertyObject sender, Selector property)
		{
			if (property == _pointColorName || property == _pointXName || property == _pointYName)
			{
				_invalid = true;
				OnPropertyChanged(_pointsName);
			}
		}

		void OnAdded(MeshPoint p)
		{
			p.AddPropertyListener(this);
			_invalid = true;
			if (IsPinned)
				OnPropertyChanged(_pointsName);
		}

		void OnRemoved(MeshPoint p)
		{
			p.RemovePropertyListener(this);
			_invalid = true;
			if (IsPinned)
				OnPropertyChanged(_pointsName);
		}

		public MeshGradient() {}

		public MeshGradient(int columns, params MeshPoint[] points)
		{
			_columns = columns;
			foreach (var p in points) _points.Add(p);
		}

		float4[] _grid;
		float2[] _offsetGrid;
		int _gridRows;

		void FillGrid()
		{
			var count = _points.Count;
			if (_grid == null || _grid.Length != count)
			{
				_grid = new float4[count];
				_offsetGrid = new float2[count];
			}
			for (int i = 0; i < count; ++i)
			{
				var point = _points[i];
				_grid[i] = point.Color;
				_offsetGrid[i] = float2(point.X, point.Y);
			}
			_gridRows = _columns > 0 ? count / _columns : 0;
		}

		float4 Point(int column, int row)
		{
			if (column < 0) column = 0; else if (column > _columns - 1) column = _columns - 1;
			if (row < 0) row = 0; else if (row > _gridRows - 1) row = _gridRows - 1;
			return _grid[row * _columns + column];
		}

		static float Spline(float p0, float p1, float p2, float p3, float t, float t2, float t3)
		{
			return 0.5f * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3);
		}

		static float4 CatmullRom(float4 p0, float4 p1, float4 p2, float4 p3, float t)
		{
			var t2 = t * t;
			var t3 = t2 * t;
			return float4(
				Spline(p0.X, p1.X, p2.X, p3.X, t, t2, t3),
				Spline(p0.Y, p1.Y, p2.Y, p3.Y, t, t2, t3),
				Spline(p0.Z, p1.Z, p2.Z, p3.Z, t, t2, t3),
				Spline(p0.W, p1.W, p2.W, p3.W, t, t2, t3));
		}

		static float Saturate(float v)
		{
			return v < 0 ? 0.0f : (v > 1 ? 1.0f : v);
		}

		static float4 Saturate(float4 c)
		{
			return float4(Saturate(c.X), Saturate(c.Y), Saturate(c.Z), Saturate(c.W));
		}

		/**
			The mesh as a square image of straight (not premultiplied) colors, `BakeSize` pixels on each side, row by row from the top.
		*/
		public float4[] BakeColors()
		{
			return BakeColors(BakeSize);
		}

		/** The same with `size` pixels on each side. */
		public float4[] BakeColors(int size)
		{
			if (IsValid)
				FillGrid();
			var result = BakeUnwarped(size);
			if (IsValid && HasMovedPoints)
				PaintWarped(result, size);
			return result;
		}

		bool HasMovedPoints
		{
			get
			{
				for (int i = 0; i < _points.Count; ++i)
					if (_points[i].X != 0 || _points[i].Y != 0)
						return true;
				return false;
			}
		}

		float2 Offset(int column, int row)
		{
			if (column < 0) column = 0; else if (column > _columns - 1) column = _columns - 1;
			if (row < 0) row = 0; else if (row > _gridRows - 1) row = _gridRows - 1;
			return _offsetGrid[row * _columns + column];
		}

		float2 CatmullRowOffsetAt(int column, int row, float fx)
		{
			var a = Offset(column - 1, row);
			var b = Offset(column, row);
			var c = Offset(column + 1, row);
			var d = Offset(column + 2, row);
			var t2 = fx * fx;
			var t3 = t2 * fx;
			return float2(Spline(a.X, b.X, c.X, d.X, fx, t2, t3), Spline(a.Y, b.Y, c.Y, d.Y, fx, t2, t3));
		}

		void PaintWarped(float4[] image, int size)
		{
			var rows = Rows;
			var steps = size >= 64 ? 8 : 4;
			int nx = (_columns - 1) * steps + 1;
			int ny = (rows - 1) * steps + 1;
			var pos = new float2[nx * ny];
			var col = new float4[nx * ny];
			var columnOf = new int[nx];
			var fractionOf = new float[nx];
			for (int i = 0; i < nx; ++i)
			{
				var u = (float)i / steps;
				columnOf[i] = Math.Min((int)Math.Floor(u), _columns - 2);
				fractionOf[i] = u - columnOf[i];
			}

			var rowOffsets = new float2[nx * 4];
			var rowColors = new float4[nx * 4];
			var cachedRow = -1;
			for (int j = 0; j < ny; ++j)
			{
				var v = (float)j / steps;
				var row = Math.Min((int)Math.Floor(v), rows - 2);
				var fy = v - row;
				if (row != cachedRow)
				{
					for (int i = 0; i < nx; ++i)
					{
						var o = i * 4;
						for (int k = 0; k < 4; ++k)
						{
							rowOffsets[o + k] = CatmullRowOffsetAt(columnOf[i], row - 1 + k, fractionOf[i]);
							rowColors[o + k] = CatmullRowAt(columnOf[i], row - 1 + k, fractionOf[i]);
						}
					}
					cachedRow = row;
				}

				for (int i = 0; i < nx; ++i)
				{
					var o = i * 4;
					var fy2 = fy * fy;
					var fy3 = fy2 * fy;
					var offsetX = Spline(rowOffsets[o].X, rowOffsets[o + 1].X, rowOffsets[o + 2].X, rowOffsets[o + 3].X, fy, fy2, fy3);
					var offsetY = Spline(rowOffsets[o].Y, rowOffsets[o + 1].Y, rowOffsets[o + 2].Y, rowOffsets[o + 3].Y, fy, fy2, fy3);
					pos[j * nx + i] = float2((float)i / steps / (_columns - 1) + offsetX, v / (rows - 1) + offsetY);
					col[j * nx + i] = Saturate(CatmullRom(rowColors[o], rowColors[o + 1], rowColors[o + 2], rowColors[o + 3], fy));
				}
			}

			for (int j = 0; j < ny - 1; ++j)
			for (int i = 0; i < nx - 1; ++i)
			{
				var a = j * nx + i;
				var b = a + 1;
				var c = a + nx;
				var d = c + 1;
				FillTriangle(image, size, pos[a], pos[b], pos[c], col[a], col[b], col[c]);
				FillTriangle(image, size, pos[b], pos[d], pos[c], col[b], col[d], col[c]);
			}
		}

		static int FloorInt(float v)
		{
			var i = (int)v;
			return v < i ? i - 1 : i;
		}

		static void FillTriangle(float4[] image, int size, float2 p0, float2 p1, float2 p2, float4 c0, float4 c1, float4 c2)
		{
			var ax = p0.X * size;
			var ay = p0.Y * size;
			var bx = p1.X * size;
			var by = p1.Y * size;
			var cx = p2.X * size;
			var cy = p2.Y * size;
			var area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
			if (area < 1e-6f && area > -1e-6f)
				return;
			var inverse = 1 / area;

			var lowX = ax < bx ? (ax < cx ? ax : cx) : (bx < cx ? bx : cx);
			var highX = ax > bx ? (ax > cx ? ax : cx) : (bx > cx ? bx : cx);
			var lowY = ay < by ? (ay < cy ? ay : cy) : (by < cy ? by : cy);
			var highY = ay > by ? (ay > cy ? ay : cy) : (by > cy ? by : cy);
			int minX = FloorInt(lowX - 0.5f);
			int maxX = FloorInt(highX - 0.5f) + 1;
			int minY = FloorInt(lowY - 0.5f);
			int maxY = FloorInt(highY - 0.5f) + 1;
			if (minX < 0) minX = 0;
			if (minY < 0) minY = 0;
			if (maxX > size - 1) maxX = size - 1;
			if (maxY > size - 1) maxY = size - 1;
			const float eps = -0.001f;
			for (int y = minY; y <= maxY; ++y)
			{
				var py = y + 0.5f;
				for (int x = minX; x <= maxX; ++x)
				{
					var px = x + 0.5f;
					var w0 = ((bx - px) * (cy - py) - (by - py) * (cx - px)) * inverse;
					var w1 = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) * inverse;
					var w2 = 1 - w0 - w1;
					if (w0 >= eps && w1 >= eps && w2 >= eps)
						image[y * size + x] = float4(
							w0 * c0.X + w1 * c1.X + w2 * c2.X,
							w0 * c0.Y + w1 * c1.Y + w2 * c2.Y,
							w0 * c0.Z + w1 * c1.Z + w2 * c2.Z,
							w0 * c0.W + w1 * c1.W + w2 * c2.W);
				}
			}
		}

		float4[] BakeUnwarped(int size)
		{
			var result = new float4[size * size];
			if (_points.Count == 0)
				return result;

			if (!IsValid)
			{
				var first = _points[0].Color;
				for (int i = 0; i < result.Length; ++i)
					result[i] = first;
				return result;
			}

			var rows = Rows;
			var columnOf = new int[size];
			var fractionOf = new float[size];
			for (int x = 0; x < size; ++x)
			{
				var u = (x + 0.5f) / size * (_columns - 1);
				columnOf[x] = (int)Math.Floor(u);
				fractionOf[x] = u - columnOf[x];
			}

			var rowColors = new float4[size * 4];
			var cachedRow = -1;
			for (int y = 0; y < size; ++y)
			{
				var v = (y + 0.5f) / size * (rows - 1);
				var row = (int)Math.Floor(v);
				var fy = v - row;
				if (row != cachedRow)
				{
					for (int x = 0; x < size; ++x)
					{
						var o = x * 4;
						rowColors[o] = CatmullRowAt(columnOf[x], row - 1, fractionOf[x]);
						rowColors[o + 1] = CatmullRowAt(columnOf[x], row, fractionOf[x]);
						rowColors[o + 2] = CatmullRowAt(columnOf[x], row + 1, fractionOf[x]);
						rowColors[o + 3] = CatmullRowAt(columnOf[x], row + 2, fractionOf[x]);
					}
					cachedRow = row;
				}

				for (int x = 0; x < size; ++x)
				{
					var o = x * 4;
					var c = CatmullRom(rowColors[o], rowColors[o + 1], rowColors[o + 2], rowColors[o + 3], fy);
					result[y * size + x] = Saturate(c);
				}
			}
			return result;
		}

		float4 CatmullRowAt(int column, int row, float fx)
		{
			return CatmullRom(Point(column - 1, row), Point(column, row), Point(column + 1, row), Point(column + 2, row), fx);
		}

		/** The mesh as RGBA bytes with premultiplied alpha, `BakeSize` pixels on each side. */
		public byte[] BakePremultipliedBytes()
		{
			return BakePremultipliedBytes(BakeSize);
		}

		/** The same with `size` pixels on each side. */
		public byte[] BakePremultipliedBytes(int size)
		{
			var colors = BakeColors(size);
			var bytes = new byte[colors.Length * 4];
			for (int i = 0; i < colors.Length; ++i)
			{
				var c = colors[i];
				bytes[i * 4 + 0] = (byte)(c.X * c.W * 255 + 0.5f);
				bytes[i * 4 + 1] = (byte)(c.Y * c.W * 255 + 0.5f);
				bytes[i * 4 + 2] = (byte)(c.Z * c.W * 255 + 0.5f);
				bytes[i * 4 + 3] = (byte)(c.W * 255 + 0.5f);
			}
			return bytes;
		}

		/** The mesh as packed ARGB with straight alpha, as `android.graphics.Bitmap` wants it. */
		public int[] BakeArgb()
		{
			return BakeArgb(BakeSize);
		}

		/** The same with `size` pixels on each side. */
		public int[] BakeArgb(int size)
		{
			var colors = BakeColors(size);
			var argb = new int[colors.Length];
			for (int i = 0; i < colors.Length; ++i)
				argb[i] = (int)Uno.Color.ToArgb(colors[i]);
			return argb;
		}

		public static int BakedSize { get { return BakeSize; } }

		/** The size used for the images that native renderers stretch over the shape. */
		public static int NativeBakedSize { get { return 32; } }

		protected override void OnPinned()
		{
			base.OnPinned();
			_points.RootSubscribe(OnAdded, OnRemoved);
		}

		public texture2D _meshTexture;
		bool _invalid = true;

		protected override void OnPrepare(DrawContext dc, float2 canvasSize)
		{
			if (_meshTexture == null)
			{
				_meshTexture = new texture2D(int2(BakeSize), Format.RGBA8888, false);
				_invalid = true;
			}

			if (_invalid)
			{
				if (_points.Count > 0 && !IsValid)
					Fuse.Diagnostics.UserError( "A MeshGradient needs at least two columns and two full rows of points", this );
				_meshTexture.Update(BakePremultipliedBytes());
				_invalid = false;
			}
		}

		protected override void OnUnpinned()
		{
			_points.RootUnsubscribe();
			if (_meshTexture != null)
			{
				_meshTexture.Dispose();
				_meshTexture = null;
				_invalid = true;
			}
			base.OnUnpinned();
		}

		float2 meshTexCoord: req(TexCoord as float2) TexCoord;

		FinalColor: sample(_meshTexture, meshTexCoord, Uno.Graphics.SamplerState.LinearClamp);
	}
}
