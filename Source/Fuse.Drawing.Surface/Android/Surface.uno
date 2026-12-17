using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

using OpenGL;

using Fuse.Elements;
using Fuse.Drawing;
using Fuse.Drawing.Primitives;

namespace Fuse.Drawing
{
	extern(Android)
	class AndroidCanvasPath : SurfacePath
	{
		public Java.Object Path;
		public FillRule FillRule;
	}

	[ForeignInclude(Language.Java,
		"android.graphics.Canvas",
		"android.graphics.Bitmap",
		"android.graphics.Shader",
		"android.graphics.BitmapShader",
		"android.graphics.drawable.BitmapDrawable",
		"android.graphics.Rect",
		"android.graphics.RectF",
		"android.graphics.Path",
		"android.opengl.GLUtils",
		"android.opengl.GLES20",
		"android.graphics.Paint",
		"android.graphics.DashPathEffect",
		"android.graphics.PathMeasure",
		"java.util.ArrayList",
		"android.graphics.LinearGradient",
		"android.graphics.RadialGradient",
		"android.graphics.SweepGradient",
		"android.graphics.Shader.TileMode",
		"android.graphics.Color",
		"android.graphics.PorterDuffXfermode",
		"android.graphics.Matrix",
		"android.graphics.PorterDuff.Mode",
		"com.fuse.drawing.surface.LinearGradientStore",
		"com.fuse.drawing.surface.GraphicsSurfaceContext"
	)]
	[ForeignInclude(Language.Java,
		"java.nio.ByteBuffer",
		"java.nio.IntBuffer",
		"java.nio.ByteOrder",
		"java.nio.FloatBuffer"
	)]
	[extern(Android) Require("source.include", "uPlatform/GLHelper.h")]
	extern(Android)
	abstract class AndroidSurface : Surface
	{
		protected Java.Object SurfaceContext;

		public AndroidSurface()
		{
			SurfaceContext = NewContext();
		}

		[Foreign(Language.Java)]
		static Java.Object NewContext()
		@{
			return new GraphicsSurfaceContext();
		@}

		protected float _pixelsPerPoint;

		public override void Dispose()
		{
			SurfaceContext = null;
			_gradientBrushes.Clear();
			_pathPool.Clear();
			_fillPaint = null;
			_strokePaint = null;
			_trimPath = null;
			_trimMeasure = null;

			foreach (var item in _imageBrushes)
				recycleBitmap(item.Value);
			_imageBrushes.Clear();
		}

		void VerifyCreated()
		{
			if (SurfaceContext == null)
				throw new Exception( "Object disposed" );
		}

		protected abstract void VerifyBegun();

		public override void PushTransform( float4x4 t )
		{
			VerifyBegun();
			SaveContextState(SurfaceContext);
			ConcatTransform(SurfaceContext, ToMatrix(t, _pixelsPerPoint));
		}

		public override void PopTransform()
		{
			VerifyBegun();
			RestoreContextState(SurfaceContext);
		}

		public override SurfacePath CreatePath( IList<LineSegment> segments, FillRule fillRule = FillRule.NonZero)
		{
			Java.Object path;
			if (_pathPool.Count > 0)
			{
				path = _pathPool[_pathPool.Count - 1];
				_pathPool.RemoveAt(_pathPool.Count - 1);
				PathRewind(path);
			}
			else
				path = PathCreateMutable();
			AddSegments( path, segments, float2(0) );
			return new AndroidCanvasPath{ Path = path, FillRule = fillRule };
		}

		List<Java.Object> _pathPool = new List<Java.Object>();
		Java.Object _fillPaint;
		Java.Object _strokePaint;
		Java.Object _trimPath;
		Java.Object _trimMeasure;

		Dictionary<Brush, Java.Object> _imageBrushes = new Dictionary<Brush,Java.Object>();

		static bool IsReady(ImageFill fill)
		{
			var src = fill.Source;
			return src != null && src.State == Fuse.Resources.ImageSourceState.Ready;
		}

		void PrepareImageFill( ImageFill fill )
		{
			var src = fill.Source;
			var bytes = src == null ? null : src.GetBytes();
			if (bytes == null)
				return;

			if (src.PixelSize.X == 0 || src.PixelSize.Y == 0)
			{
				Fuse.Diagnostics.UserError( "Recieved an image with no width or height", src.PixelSize );
				return;
			}

			_imageBrushes[fill] = CreateNativeImage(bytes);
		}

		protected Java.Object PrepareImageFillImpl( ImageFill img )
		{
			var src = img.Source;
			Java.Object imageRef = CreateNativeImage(src.GetBytes());
			return imageRef;
		}

		[Foreign(Language.Java)]
		extern(Android) Java.Object CreateNativeImage(byte[] data)
		@{
			byte[] bytes = ((ByteArray)data).copyArray();
			android.graphics.BitmapFactory.Options options = new android.graphics.BitmapFactory.Options();
			android.graphics.Bitmap bitmap = android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.length, options);
			return bitmap;
		@}

		public override void FillPath( SurfacePath path, Brush fill )
		{
			var cgPath = (AndroidCanvasPath)path;
			if (_fillPaint == null)
				_fillPaint = NewPaint();
			ConfigureFillPaint(_fillPaint);
			DrawPath(cgPath.Path, fill, cgPath.FillRule, _fillPaint);
		}

		/*
			## Implementation details

			In order to create a stroke effect on a path in Android, you must draw the path twice.
			First you must draw it filled, then you must draw it with stroke-only. There is no way
			of drawing both at once

			Since Android's API is less stateful than iOS's, then we need to pass in a `Paint`
			object which then gets used in order to draw. Note that this method is shared between
			different path types. For example, it gets used both by `Stroke` paths and `Filled` paths.
		*/
		void DrawPath( Java.Object path, Brush fill, FillRule fillRule, Java.Object paint)
		{
			bool eoFill = fillRule == FillRule.EvenOdd;

			var solidColor = fill as ISolidColor;

			if (solidColor != null)
			{
				FillPathSolidColor(SurfaceContext, path, (int)Uno.Color.ToArgb(solidColor.Color), eoFill, paint);
				return;
			}

			var linearGradient = fill as LinearGradient;
			if (linearGradient != null)
			{
				Java.Object gradient;
				if (!_gradientBrushes.TryGetValue( fill, out gradient ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared LinearGradient", fill );
					return;
				}

				var ends = linearGradient.GetEffectiveEndPoints(ElementSize) * _pixelsPerPoint;

				FillPathLinearGradient(SurfaceContext, path, gradient, ends[0], ends[1], ends[2], ends[3], eoFill, paint);
				return;
			}

			var patternFill = fill as Pattern;
			if (patternFill != null)
			{
				Java.Object tile;
				if (!_gradientBrushes.TryGetValue( fill, out tile ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared Pattern", fill );
					return;
				}

				var shift = patternFill.Shift * _pixelsPerPoint;
				FillPathPattern(SurfaceContext, path, tile, patternFill.Period * _pixelsPerPoint, patternFill.AngleDegrees, shift.X, shift.Y, paint);
				return;
			}

			var meshFill = fill as MeshGradient;
			if (meshFill != null)
			{
				Java.Object bitmap;
				if (!_gradientBrushes.TryGetValue( fill, out bitmap ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared MeshGradient", fill );
					return;
				}

				var meshSize = ElementSize * _pixelsPerPoint;
				FillPathMesh(SurfaceContext, path, bitmap, meshSize.X, meshSize.Y, paint);
				return;
			}

			var radialGradient = fill as RadialGradient;
			if (radialGradient != null)
			{
				Java.Object gradient;
				if (!_gradientBrushes.TryGetValue( fill, out gradient ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared RadialGradient", fill );
					return;
				}

				var center = radialGradient.GetEffectiveCenter(ElementSize) * _pixelsPerPoint;
				var radius = radialGradient.GetEffectiveEndRadius(ElementSize) * _pixelsPerPoint;
				var focus = radialGradient.GetEffectiveFocus(ElementSize) * _pixelsPerPoint;
				var startRadius = radialGradient.GetEffectiveStartRadius(ElementSize) * _pixelsPerPoint;
				FillPathRadialGradient(SurfaceContext, path, gradient, center.X, center.Y, radius, radialGradient.HasFocalPoint, focus.X, focus.Y, startRadius, paint);
				return;
			}

			var angularGradient = fill as AngularGradient;
			if (angularGradient != null)
			{
				Java.Object gradient;
				if (!_gradientBrushes.TryGetValue( fill, out gradient ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared AngularGradient", fill );
					return;
				}

				var center = angularGradient.GetEffectiveCenter(ElementSize) * _pixelsPerPoint;
				FillPathSweepGradient(SurfaceContext, path, gradient, center.X, center.Y,
					Math.RadiansToDegrees(angularGradient.StartAngle), paint);
				return;
			}

			var imageFill = fill as ImageFill;
			if (imageFill != null)
			{
				Java.Object image;
				if (!_imageBrushes.TryGetValue( fill, out image ) )
				{
					if (IsReady(imageFill))
						Fuse.Diagnostics.InternalError( "Unprepared ImageFill", fill );
					return;
				}

				var sizing = imageFill.SizingContainer;
				sizing.absoluteZoom = _pixelsPerPoint; //TODO: probably not good to modify sizing here...?
				var imageSize = imageFill.Source.Size;
				var scale = sizing.CalcScale( ElementSize, imageSize );
				var origin = sizing.CalcOrigin( ElementSize, imageSize * scale );

				var tileSize = imageSize * _pixelsPerPoint * scale;
				var pixelOrigin = origin * _pixelsPerPoint;

				FillPathImage(SurfaceContext, path, image,
					pixelOrigin.X, pixelOrigin.Y,
					tileSize.X, tileSize.Y,
					ElementSize.X * _pixelsPerPoint, ElementSize.Y * _pixelsPerPoint,
					eoFill, paint);
				return;
			}

			Fuse.Diagnostics.UserError( "Unsupported brush", fill );
		}

		[Foreign(Language.Java)]

		static void FillPathSolidColor(Java.Object cp, Java.Object pathAsObject, int color, bool eoFill, Java.Object pretendPaint)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;
			Path path = (Path) pathAsObject;

			path.setFillType(eoFill ? Path.FillType.EVEN_ODD : Path.FillType.WINDING);

			Paint paint = (Paint) pretendPaint;
			if (paint == null)
			{
				paint = new Paint();
			}

			paint.setColor(color);
			context.canvas.drawPath(path, paint);
		@}

		[Foreign(Language.Java)]
		static void FillPathLinearGradient(
			Java.Object cp, Java.Object path,
			Java.Object gradientStore, float startX,
			float startY, float endX,
			float endY, bool eoFill,
			Java.Object pretendPaint
		)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;

			Paint paint = null;

			paint = (Paint) pretendPaint;
			if (paint == null) paint = new Paint();

			LinearGradientStore store = (LinearGradientStore) gradientStore;

			LinearGradient gradient = new LinearGradient(
				startX, startY,
				endX, endY,
				store.colors, store.stops,
			TileMode.CLAMP);

			paint.setShader(gradient);

			// this is different from iOS
			// iOS draws relative to the _entire_ canvas
			// and therefore needs to clip to the path before drawing
			// On Android, we can just call `drawPath` which clips
			// to the right area for us
			Canvas canvas = context.canvas;
			int index = canvas.save();
			canvas.drawPath((Path) path, paint);
			canvas.restoreToCount(index);
		@}

		[Foreign(Language.Java)]
		static Java.Object CreateMeshBitmap(int[] colors, int size)
		@{
			return android.graphics.Bitmap.createBitmap(colors.copyArray(), size, size, android.graphics.Bitmap.Config.ARGB_8888);
		@}

		[Foreign(Language.Java)]
		static void FillPathPattern(Java.Object cp, Java.Object path, Java.Object bitmapObject,
			float period, float angleDegrees, float shiftX, float shiftY, Java.Object pretendPaint)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;

			Paint paint = (Paint) pretendPaint;
			if (paint == null) paint = new Paint();

			Bitmap bitmap = (Bitmap) bitmapObject;
			BitmapShader shader = new BitmapShader(bitmap, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT);
			Matrix matrix = new Matrix();
			matrix.setScale(period / bitmap.getWidth(), period / bitmap.getHeight());
			matrix.postRotate(angleDegrees);
			matrix.postTranslate(shiftX, shiftY);
			shader.setLocalMatrix(matrix);
			paint.setShader(shader);
			paint.setFilterBitmap(true);

			Canvas canvas = context.canvas;
			int index = canvas.save();
			canvas.drawPath((Path) path, paint);
			canvas.restoreToCount(index);
		@}

		[Foreign(Language.Java)]
		static void FillPathMesh(Java.Object cp, Java.Object path, Java.Object bitmapObject,
			float width, float height, Java.Object pretendPaint)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;

			Paint paint = (Paint) pretendPaint;
			if (paint == null) paint = new Paint();

			Bitmap bitmap = (Bitmap) bitmapObject;
			BitmapShader shader = new BitmapShader(bitmap, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP);
			Matrix matrix = new Matrix();
			matrix.setScale(width / bitmap.getWidth(), height / bitmap.getHeight());
			shader.setLocalMatrix(matrix);
			paint.setShader(shader);
			paint.setFilterBitmap(true);

			Canvas canvas = context.canvas;
			int index = canvas.save();
			canvas.drawPath((Path) path, paint);
			canvas.restoreToCount(index);
		@}

		[Foreign(Language.Java)]
		static int SdkInt()
		@{
			return android.os.Build.VERSION.SDK_INT;
		@}

		[Foreign(Language.Java)]
		static void FillPathRadialGradient(
			Java.Object cp, Java.Object path,
			Java.Object gradientStore, float centerX, float centerY, float radius,
			bool focal, float focusX, float focusY, float startRadius,
			Java.Object pretendPaint
		)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;

			Paint paint = (Paint) pretendPaint;
			if (paint == null) paint = new Paint();

			LinearGradientStore store = (LinearGradientStore) gradientStore;

			if (store.colors.length >= 2 && focal && android.os.Build.VERSION.SDK_INT >= 34)
			{
				long[] packed = new long[store.colors.length];
				for (int i = 0; i < packed.length; i++)
					packed[i] = android.graphics.Color.pack(store.colors[i]);
				paint.setShader(new RadialGradient(focusX, focusY, startRadius, centerX, centerY, radius, packed, store.stops, TileMode.CLAMP));
			}
			else if (store.colors.length >= 2)
				paint.setShader(new RadialGradient(centerX, centerY, radius, store.colors, store.stops, TileMode.CLAMP));
			else
				paint.setColor(store.colors.length == 1 ? store.colors[0] : 0);

			Canvas canvas = context.canvas;
			int index = canvas.save();
			canvas.drawPath((Path) path, paint);
			canvas.restoreToCount(index);
		@}

		[Foreign(Language.Java)]
		static void FillPathSweepGradient(
			Java.Object cp, Java.Object path,
			Java.Object gradientStore, float centerX, float centerY, float startDegrees,
			Java.Object pretendPaint
		)
		@{
			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;

			Paint paint = (Paint) pretendPaint;
			if (paint == null) paint = new Paint();

			LinearGradientStore store = (LinearGradientStore) gradientStore;

			if (store.colors.length >= 2)
			{
				if (store.sweep == null || store.sweepX != centerX || store.sweepY != centerY)
				{
					store.sweep = new SweepGradient(centerX, centerY, store.colors, store.stops);
					store.sweepX = centerX;
					store.sweepY = centerY;
					if (store.matrix == null)
						store.matrix = new Matrix();
				}
				store.matrix.setRotate(startDegrees, centerX, centerY);
				store.sweep.setLocalMatrix(store.matrix);
				paint.setShader(store.sweep);
			}
			else
				paint.setColor(store.colors.length == 1 ? store.colors[0] : 0);

			Canvas canvas = context.canvas;
			int index = canvas.save();
			canvas.drawPath((Path) path, paint);
			canvas.restoreToCount(index);
		@}

		[Foreign(Language.Java)]
		static void FillPathImage(Java.Object cp, Java.Object pathAsObject, Java.Object imageAsObject,
			float originX, float originY, float tileSizeX, float tileSizeY,
			float width, float height,
			bool eoFill, Java.Object paintAsObject)
		@{
			// TODO: reimplement - should wait for upstream changes first
			// see comments on this function in the CoreGraphicsSurface implementation
			// of this function


			if (tileSizeX == 0 || tileSizeY == 0)
				return;

			GraphicsSurfaceContext context = (GraphicsSurfaceContext) cp;
			Canvas canvas = context.canvas;
			Bitmap image = (Bitmap) imageAsObject;
			Path path = (Path) pathAsObject;

			path.setFillType(eoFill ? Path.FillType.EVEN_ODD : Path.FillType.WINDING);

			int index = canvas.save();

			image.prepareToDraw();

			Paint paint = (Paint)paintAsObject;
			Bitmap scaledBitmap = Bitmap.createScaledBitmap(
				image,
				(int)tileSizeX,
				(int)tileSizeY,
				true
			);

			BitmapShader shader = new BitmapShader(scaledBitmap, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT);
			paint.setShader(shader);

			canvas.clipPath(path);
			canvas.drawPath(path, paint);
			canvas.restoreToCount(index);
		@}

		/*
			`colors` _must_ be the same length as `stops`.
		*/
		[Foreign(Language.Java)]
		static Java.Object CreateLinearGradient(
			int[] colors,
			float[] stops
		)
		@{
			LinearGradientStore store = new LinearGradientStore();
			store.colors = colors.copyArray();
			store.stops = stops.copyArray();
			return store;
		@}

		public override void StrokePath( SurfacePath path, Stroke stroke )
		{
			VerifyBegun();

			var cgPath = (AndroidCanvasPath)path;

			var outline = cgPath.Path;
			if (stroke.IsTrimmed)
			{
				var from = Math.Clamp(stroke.TrimStart, 0.0f, 1.0f);
				var to = Math.Clamp(stroke.TrimEnd, 0.0f, 1.0f);
				if (from == to)
					return;
				if (_trimPath == null)
				{
					_trimPath = PathCreateMutable();
					_trimMeasure = NewPathMeasure();
				}
				outline = TrimPath(outline, _trimPath, _trimMeasure, from, to);
			}

			var dash = stroke.IsDashed ? Math.Max(stroke.DashLength, 0.001f) * _pixelsPerPoint : 0.0f;
			var gap = stroke.IsDashed ? stroke.GapLength * _pixelsPerPoint : 0.0f;
			if (_strokePaint == null)
				_strokePaint = NewPaint();
			ConfigureStrokedPaint(_strokePaint, stroke.Width * _pixelsPerPoint,
					(int)stroke.LineJoin, (int)stroke.LineCap, stroke.LineJoinMiterLimit,
					dash, gap, stroke.DashOffset * _pixelsPerPoint);
			DrawPath(outline, stroke.Brush, FillRule.NonZero, _strokePaint);
		}

		[Foreign(Language.Java)]
		static Java.Object TrimPath(Java.Object pathObject, Java.Object scratch, Java.Object measureObject, float from, float to)
		@{
			Path source = (Path) pathObject;
			Path result = (Path) scratch;
			result.rewind();

			ArrayList<Float> lengths = new ArrayList<Float>();
			float total = 0;
			PathMeasure measure = (PathMeasure) measureObject;
			measure.setPath(source, false);
			do
			{
				float length = measure.getLength();
				lengths.add(length);
				total += length;
			}
			while (measure.nextContour());

			if (total <= 0)
				return result;

			float[] ranges = from <= to
				? new float[] { from, to }
				: new float[] { from, 1, 0, to };

			for (int r = 0; r < ranges.length; r += 2)
			{
				float lo = ranges[r] * total;
				float hi = ranges[r + 1] * total;
				float base = 0;
				int i = 0;
				PathMeasure pm = measure;
				pm.setPath(source, false);
				do
				{
					float length = lengths.get(i++);
					float a = Math.max(lo - base, 0);
					float b = Math.min(hi - base, length);
					if (b > a)
						pm.getSegment(a, b, result, true);
					base += length;
				}
				while (pm.nextContour());
			}
			return result;
		@}

		[Foreign(Language.Java)]
		static void ConfigureStrokedPaint(Java.Object paintObject, float width,
			int fjoin, int fcap, float miterLimit, float dash, float gap, float phase)
		@{
			//supported by test SurfaceTest.EnumChecks
			Paint.Join[] joinMap = { Paint.Join.MITER, Paint.Join.ROUND, Paint.Join.BEVEL };
			Paint.Join join = joinMap[Math.max(0,Math.min(2,fjoin))];
			Paint.Cap[] capMap = { Paint.Cap.BUTT, Paint.Cap.ROUND, Paint.Cap.SQUARE };
			Paint.Cap cap = capMap[Math.max(0,Math.min(2,fcap))];

			Paint paint = (Paint) paintObject;
			paint.reset();

			paint.setStrokeMiter(miterLimit);
			paint.setStrokeCap(cap);
			paint.setStrokeJoin(join);
			paint.setStyle(Paint.Style.STROKE);
			paint.setStrokeWidth(width);
			paint.setFlags(Paint.ANTI_ALIAS_FLAG);

			if (dash > 0 && gap > 0)
				paint.setPathEffect(new DashPathEffect(new float[] { dash, gap }, phase));
		@}

		public override void Begin(DrawContext dc, framebuffer fb, float pixelsPerPoint)
		{
			_pixelsPerPoint = pixelsPerPoint;
		}

		/**
			Prepares this brush for drawing. If this is called a second time with the same `Brush` it indicates the properties of that brush have changed.
		*/
		public override void Prepare( Brush brush )
		{
			VerifyCreated();
			var tiled = brush as Pattern;
			if (tiled != null)
			{
				int version = 0;
				if (_gradientBrushes.ContainsKey(tiled) && _patternVersions.TryGetValue(tiled, out version) && version == tiled.TileVersion)
					return;
			}
			Unprepare(brush);

			if (brush is ISolidColor)
			{
				return;
			}

			var meshGradient = brush as MeshGradient;
			if (meshGradient != null)
			{
				_gradientBrushes[meshGradient] = CreateMeshBitmap(meshGradient.BakeArgb(MeshGradient.NativeBakedSize), MeshGradient.NativeBakedSize);
				return;
			}

			var pattern = brush as Pattern;
			if (pattern != null)
			{
				_gradientBrushes[pattern] = CreateMeshBitmap(pattern.BakeArgb(_pixelsPerPoint), pattern.TilePixels(_pixelsPerPoint));
				_patternVersions[pattern] = pattern.TileVersion;
				return;
			}

			var gradientBrush = brush as GradientBrush;
			if (gradientBrush != null)
			{
				PrepareGradient(gradientBrush);
				return;
			}

			var imageFill = brush as ImageFill;
			if (imageFill != null)
			{
				PrepareImageFill(imageFill);
				return;
			}

			Fuse.Diagnostics.UserError( "Unsupported brush", brush );
		}
		/**
			Indicates the brush will no longer be used for drawing. It's resources can be freed.
		*/
		public override void Unprepare( Brush brush )
		{
			Java.Object ip;
			if (_gradientBrushes.TryGetValue( brush, out ip ))
			{
				VerifyCreated();

				_gradientBrushes.Remove(brush);
				_patternVersions.Remove(brush);
			}
			if (_imageBrushes.TryGetValue( brush, out ip ))
			{
				VerifyCreated();
				recycleBitmap(ip);
				_imageBrushes.Remove(brush);
			}
		}

		float2 PixelFromPoint( float2 point )
		{
			return point * _pixelsPerPoint;
		}

		List<LineSegment> _temp = new List<LineSegment>();
		float2 AddSegments( Java.Object path, IList<LineSegment> segments, float2 prevPoint )
		{
			for (int i=0; i < segments.Count; ++i )
			{
				var seg = segments[i];
				var to = PixelFromPoint(seg.To);
				switch (seg.Type)
				{
					case LineSegmentType.Move:
						PathMoveTo( path, to.X, to.Y );
						break;

					case LineSegmentType.Straight:
						PathLineTo( path, to.X, to.Y );
						break;

					case LineSegmentType.BezierCurve:
					{
						var a = PixelFromPoint(seg.A);
						var b = PixelFromPoint(seg.B);
						PathCurveTo( path, to.X, to.Y, a.X, a.Y, b.X, b.Y );
						break;
					}

					case LineSegmentType.EllipticArc:
					{
						_temp.Clear();
						SurfaceUtil.EllipticArcToBezierCurve(prevPoint, seg, _temp);
						prevPoint = AddSegments( path, _temp, prevPoint );
						break;
					}

					case LineSegmentType.Close:
					{
						PathClose( path );
						break;
					}
				}
				prevPoint = seg.To;
			}

			return prevPoint;
		}


		/* This function is different to the core implementation:
			we do not store a cache of the gradient brushes here as we need
			the dimensions at draw time on android since linear gradients can't
			be updated
		*/
		Dictionary<Brush, Java.Object> _gradientBrushes = new Dictionary<Brush,Java.Object>();
		Dictionary<Brush, int> _patternVersions = new Dictionary<Brush,int>();
		void PrepareGradient(GradientBrush lg)
		{
			var stops = lg.SortedStops;

			int[] colors = new int[stops.Length];
			float[] offsets = new float[stops.Length];


			for (int i=0; i < stops.Length; ++i)
			{
				var stop = stops[i];
				colors[i] = (int)Uno.Color.ToArgb(stop.Color);
				offsets[i] = stop.Offset;
			}

			var radial = lg as RadialGradient;
			if (radial != null && stops.Length > 0 && radial.StartRadius > 0 && radial.EndRadius > radial.StartRadius && !(radial.HasFocalPoint && SdkInt() >= 34))
			{
				var ratio = radial.StartRadius / radial.EndRadius;
				var ringColors = new int[stops.Length + 1];
				var ringOffsets = new float[stops.Length + 1];
				ringColors[0] = colors[0];
				ringOffsets[0] = 0;
				for (int i=0; i < stops.Length; ++i)
				{
					ringColors[i + 1] = colors[i];
					ringOffsets[i + 1] = ratio + Math.Clamp(offsets[i], 0.0f, 1.0f) * (1 - ratio);
				}
				colors = ringColors;
				offsets = ringOffsets;
			}

			_gradientBrushes[lg] = CreateLinearGradient(
				colors,
				offsets
			);
		}

		public override SurfacePath CombinePaths( SurfacePath a, SurfacePath b, PathOperation operation )
		{
			var first = a as AndroidCanvasPath;
			var second = b as AndroidCanvasPath;
			if (first == null || second == null)
				return null;
			var result = CombineImpl(first.Path, second.Path, (int)operation);
			if (result == null)
				return null;
			return new AndroidCanvasPath{ Path = result, FillRule = FillRule.EvenOdd };
		}

		[Foreign(Language.Java)]
		static Java.Object CombineImpl( Java.Object a, Java.Object b, int operation )
		@{
			android.graphics.Path result = new android.graphics.Path((android.graphics.Path)a);
			android.graphics.Path.Op[] ops = new android.graphics.Path.Op[] {
				android.graphics.Path.Op.UNION,
				android.graphics.Path.Op.DIFFERENCE,
				android.graphics.Path.Op.INTERSECT,
				android.graphics.Path.Op.XOR
			};
			if (!result.op((android.graphics.Path)b, ops[operation]))
				return null;
			return result;
		@}

		public override void DisposePath( SurfacePath path )
		{
			var cgPath = (AndroidCanvasPath)path;

			if (cgPath.Path == null)
			{
				Fuse.Diagnostics.InternalError( "Duplicate dispose of SurfacePath", path );
				return;
			}

			if (_pathPool.Count < 64)
				_pathPool.Add(cgPath.Path);
			cgPath.Path = null;
		}

		[Foreign(Language.Java)]
		static void PathRewind(Java.Object pathAsObject)
		@{
			Path path = (Path) pathAsObject;
			path.rewind();
			path.setFillType(Path.FillType.WINDING);
		@}

		[Foreign(Language.Java)]
		static Java.Object NewPaint()
		@{
			return new Paint();
		@}

		[Foreign(Language.Java)]
		static Java.Object NewPathMeasure()
		@{
			return new PathMeasure();
		@}

		[Foreign(Language.Java)]
		static Java.Object PathCreateMutable()
		@{
			return new Path();
		@}

		[Foreign(Language.Java)]
		static void PathMoveTo( Java.Object pathAsObject, float x, float y )
		@{
			Path path = (Path) pathAsObject;
			path.moveTo( x, y );
		@}

		[Foreign(Language.Java)]
		static void PathCurveTo( Java.Object pathAsObject, float x, float y, float ax, float ay, float bx, float by )
		@{
			Path path = (Path) pathAsObject;
			path.cubicTo(ax, ay, bx, by, x, y);
		@}

		[Foreign(Language.Java)]
		static void PathLineTo( Java.Object pathAsObject, float x, float y )
		@{
			Path path = (Path) pathAsObject;
			path.lineTo(x, y);
		@}

		[Foreign(Language.Java)]
		static void PathClose( Java.Object pathAsObject)
		@{
			Path path = (Path) pathAsObject;
			path.close();
		@}

		[Foreign(Language.Java)]
		static int SaveContextState(Java.Object cp)
		@{
			GraphicsSurfaceContext ctx = (GraphicsSurfaceContext) cp;
			return ctx.canvas.save();
		@}

		[Foreign(Language.Java)]
		static void ConcatTransform(Java.Object cp, Java.Object m)
		@{
			GraphicsSurfaceContext ctx = (GraphicsSurfaceContext) cp;
			Canvas canvas = ctx.canvas;
			Matrix matrix = (Matrix) m;

			canvas.concat(matrix);
		@}

		[Foreign(Language.Java)]
		static void RestoreContextState(Java.Object cp)
		@{
			GraphicsSurfaceContext ctx = (GraphicsSurfaceContext) cp;
			ctx.canvas.restore();
		@}

		[Foreign(Language.Java)]
		static void recycleBitmap(Java.Object bit)
		@{
			((Bitmap) bit).recycle();
		@}

		/*
			Convert a given transform to a matrix to be used with Android's canvas

			pixelPerPoint will be used to multiply rotations and translations, but
			not scaling, as the scaling is done for segments in `AddSegment`
		*/

		Java.Object ToMatrix(float4x4 transform, float pixelsPerPoint)
		{
			var matrix = new []
			{
				transform.M11, transform.M21, transform.M41 * pixelsPerPoint,
				transform.M12, transform.M22, transform.M42 * pixelsPerPoint,
				transform.M14, transform.M24, transform.M44
			};
			return ToMatrix(matrix);
		}

		[Foreign(Language.Java)]
		Java.Object ToMatrix(float[] matrix)
		@{
			android.graphics.Matrix m = new android.graphics.Matrix();
			m.setValues(matrix.copyArray());
			return m;
		@}

		[Foreign(Language.Java)]
		static void ConfigureFillPaint(Java.Object paintObject)
		@{
			Paint paint = (Paint) paintObject;
			paint.reset();
			paint.setFlags(Paint.ANTI_ALIAS_FLAG);
		@}

	}
}
