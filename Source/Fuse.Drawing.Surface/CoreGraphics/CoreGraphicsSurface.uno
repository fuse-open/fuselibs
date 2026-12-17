using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

using OpenGL;

using Fuse.Drawing.Primitives;

namespace Fuse.Drawing
{
	extern(IOS || MAC)
	class CoreGraphicsSurfacePath : SurfacePath
	{
		public IntPtr Path;
		public FillRule FillRule;
	}

	[Require("xcode.framework", "CoreGraphics")]
	[Require("source.include", "CoreGraphics/CoreGraphicsLib.h")]
	[Require("source.include", "vector")]
	[Require("source.include", "algorithm")]
	[Require("source.include", "cmath")]
	[extern(!METAL) Require("xcode.framework", "GLKit")]
	[extern(iOS) Require("source.include", "OpenGLES/ES2/gl.h")]
	extern(IOS || MAC)
	abstract class CoreGraphicsSurface : Surface
	{
		protected float _pixelsPerPoint;
		protected IntPtr _context;

		public CoreGraphicsSurface()
		{
			_context = NewContext();
		}

		public override void Dispose()
		{
			foreach (var item in _gradientBrushes)
				ReleaseGradient(_context, item.Value);
			_gradientBrushes.Clear();

			foreach (var item in _imageBrushes)
			{
				ReleaseImage(_context, item.Value);
			}
			_imageBrushes.Clear();

			foreach (var item in _meshImages)
				ReleaseImage(_context, item.Value);
			_meshImages.Clear();

			foreach (var item in _angularTables)
				ReleaseAngularTable(item.Value);
			_angularTables.Clear();

			DeleteContext(_context);
			_context = IntPtr.Zero;
		}

		protected void VerifyCreated()
		{
			if (_context == IntPtr.Zero)
				throw new Exception( "Object disposed" );
		}

		protected abstract void VerifyBegun();

		[Foreign(Language.CPlusPlus)]
		static IntPtr NewContext()
		@{
			auto c = new CGLib::Context();
			c->ColorSpace = CGColorSpaceCreateWithName(kCGColorSpaceGenericRGB);
			return c;
		@}

		[Foreign(Language.CPlusPlus)]
		static void DeleteContext(IntPtr cp)
		@{
			auto ctx = (CGLib::Context*)cp;
			CGColorSpaceRelease(ctx->ColorSpace);

			if (ctx->Context)
				ctx->ReleaseContext();
			delete ctx;
		@}

		float2 PixelFromPoint( float2 point )
		{
			//return (point + Area.Minimum) * _pixelsPerPoint;
			return point * _pixelsPerPoint;
		}

		public override SurfacePath CreatePath(IList<LineSegment> segments, FillRule fillRule = FillRule.NonZero )
		{
			var path = PathCreateMutable();
			AddSegments( path, segments, float2(0) );
			return new CoreGraphicsSurfacePath{ Path = path, FillRule = fillRule };
		}

		List<LineSegment> _temp = new List<LineSegment>();
		float2 AddSegments( IntPtr path, IList<LineSegment> segments, float2 prevPoint )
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

		public override SurfacePath CombinePaths( SurfacePath a, SurfacePath b, PathOperation operation )
		{
			var first = a as CoreGraphicsSurfacePath;
			var second = b as CoreGraphicsSurfacePath;
			if (first == null || second == null)
				return null;
			var result = CombineImpl(first.Path, second.Path, (int)operation);
			if (result == IntPtr.Zero)
				return null;
			return new CoreGraphicsSurfacePath{ Path = result, FillRule = FillRule.EvenOdd };
		}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CombineImpl( IntPtr a, IntPtr b, int operation )
		@{
			if (@available(iOS 16.0, macOS 13.0, *))
			{
				CGPathRef first = (CGPathRef)a;
				CGPathRef second = (CGPathRef)b;
				CGPathRef result = nullptr;
				switch (operation)
				{
					case 0: result = CGPathCreateCopyByUnioningPath(first, second, false); break;
					case 1: result = CGPathCreateCopyBySubtractingPath(first, second, false); break;
					case 2: result = CGPathCreateCopyByIntersectingPath(first, second, false); break;
					case 3: result = CGPathCreateCopyBySymmetricDifferenceOfPath(first, second, false); break;
				}
				if (result == nullptr)
					return nullptr;
				CGMutablePathRef mutablePath = CGPathCreateMutableCopy(result);
				CGPathRelease(result);
				return (void*)mutablePath;
			}
			return nullptr;
		@}

		public override void DisposePath( SurfacePath path )
		{
			var cgPath = path as CoreGraphicsSurfacePath;
			if (cgPath == null)
			{
				Fuse.Diagnostics.InternalError( "Non CoreGraphicSurfacePath used", path );
				return;
			}

			if (cgPath.Path == IntPtr.Zero)
			{
				Fuse.Diagnostics.InternalError( "Duplicate dipose of SurfacePath", path );
				return;
			}

			PathRelease(cgPath.Path);
			cgPath.Path = IntPtr.Zero;
		}

		[Foreign(Language.CPlusPlus)]
		static IntPtr PathCreateMutable()
		@{
			return CGPathCreateMutable();
		@}

		[Foreign(Language.CPlusPlus)]
		static void PathRelease(IntPtr path)
		@{
			return CGPathRelease((CGPathRef)path);
		@}

		[Foreign(Language.CPlusPlus)]
		static void PathMoveTo( IntPtr path, float x, float y )
		@{
			CGPathMoveToPoint( (CGMutablePathRef)path, nullptr, x, y );
		@}

		[Foreign(Language.CPlusPlus)]
		static void PathLineTo( IntPtr path, float x, float y )
		@{
			CGPathAddLineToPoint( (CGMutablePathRef)path, nullptr, x, y );
		@}

		[Foreign(Language.CPlusPlus)]
		static void PathCurveTo( IntPtr path, float x, float y, float ax, float ay, float bx, float by )
		@{
			CGPathAddCurveToPoint( (CGMutablePathRef)path, nullptr, ax, ay, bx, by, x, y );
		@}

		[Foreign(Language.CPlusPlus)]
		static void PathClose( IntPtr path)
		@{
			CGPathCloseSubpath( (CGMutablePathRef)path );
		@}

		public override void Prepare( Brush brush )
		{
			VerifyCreated();
			var tiled = brush as Pattern;
			if (tiled != null)
			{
				int version = 0;
				if (_meshImages.ContainsKey(tiled) && _patternVersions.TryGetValue(tiled, out version) && version == tiled.TileVersion)
					return;
			}
			Unprepare(brush);
			if (brush is ISolidColor)
				return;

			var gradient = brush as GradientBrush;
			if (gradient != null)
			{
				PrepareGradient(gradient);
				return;
			}

			var mesh = brush as MeshGradient;
			if (mesh != null)
			{
				_meshImages[mesh] = CreateMeshImage(mesh.BakePremultipliedBytes(MeshGradient.NativeBakedSize), MeshGradient.NativeBakedSize);
				return;
			}

			var pattern = brush as Pattern;
			if (pattern != null)
			{
				_meshImages[pattern] = CreateMeshImage(pattern.BakePremultipliedBytes(_pixelsPerPoint), pattern.TilePixels(_pixelsPerPoint));
				_patternVersions[pattern] = pattern.TileVersion;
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

		Dictionary<Brush, IntPtr> _gradientBrushes = new Dictionary<Brush,IntPtr>();
		Dictionary<Brush, IntPtr> _angularTables = new Dictionary<Brush,IntPtr>();
		Dictionary<Brush, IntPtr> _meshImages = new Dictionary<Brush,IntPtr>();
		Dictionary<Brush, int> _patternVersions = new Dictionary<Brush,int>();
		void PrepareGradient(GradientBrush lg)
		{
			var stops = lg.SortedStops;

			var colors = CGFloatNewArray(stops.Length*4);
			var offsets = CGFloatNewArray(stops.Length);
			for (int i=0; i < stops.Length; ++i)
			{
				var stop = stops[i];
				CGFloatSet(colors,i*4 + 0, stop.Color.X);
				CGFloatSet(colors,i*4 + 1, stop.Color.Y);
				CGFloatSet(colors,i*4 + 2, stop.Color.Z);
				CGFloatSet(colors,i*4 + 3, stop.Color.W);
				CGFloatSet(offsets, i, Math.Clamp(stop.Offset, 0.0f, 1.0f));

				if (stop.Offset > 1.0f || stop.Offset < 0.0f)
					Fuse.Diagnostics.UserWarning( "iOS/macOS does not support gradient stops outside of 0.0 to 1.0", stop.Offset );
			}
			if (lg is AngularGradient)
				_angularTables[lg] = CreateAngularTable(colors, offsets, stops.Length);
			else
				_gradientBrushes[lg] = CreateLinearGradient(_context, colors, offsets, stops.Length );

			CGFloatDeleteArray(colors);
			CGFloatDeleteArray(offsets);
		}

		protected Dictionary<Brush, IntPtr> _imageBrushes = new Dictionary<Brush,IntPtr>();
		protected void PrepareImageFill( ImageFill img )
		{
			var src = img.Source;
			var imageData = src.GetBytes();
			if (imageData == null) //probably still loading
				return;
			IntPtr imageRef = CreateNativeImage(imageData);
			_imageBrushes[img] = imageRef;

		}

		[extern(iOS) Require("xcode.framework", "UIKit")]
		[extern(MAC) Require("source.include", "AppKit/AppKit.h")]
		[Require("source.include", "TargetConditionals.h")]
		[Foreign(Language.ObjC)]
		extern(IOS || MAC) IntPtr CreateNativeImage(byte[] bytes)
		@{
			uArray* arr = [bytes unoArray];
			NSData* data = [NSData dataWithBytes:arr->Ptr() length:arr->Length()];
			#if TARGET_OS_IPHONE
			UIImage * image = [UIImage imageWithData:data];
			CGImageRef cgImage = image.CGImage;
			#elif TARGET_OS_MAC
			NSImage * image = [[NSImage alloc] initWithData:data];
			NSRect imageRect = NSMakeRect(0, 0, image.size.width, image.size.height);
			CGImageRef cgImage = [image CGImageForProposedRect:&imageRect context:NULL hints:nil];
			#endif

			// fix Orientation
			CGAffineTransform transform = CGAffineTransformIdentity;
			transform = CGAffineTransformTranslate(transform, image.size.width, image.size.height);
			transform = CGAffineTransformRotate(transform, (CGFloat) M_PI);
			transform = CGAffineTransformTranslate(transform, image.size.width, 0);
			transform = CGAffineTransformScale(transform, -1, 1);
			CGBitmapInfo bitmapInfo = CGImageGetBitmapInfo(cgImage);
			CGBitmapInfo newBitmapInfo;
			// Check if the image has an alpha channel
			if ((bitmapInfo & kCGBitmapAlphaInfoMask) == kCGImageAlphaNone) {
				// JPEG or image without alpha
				newBitmapInfo = kCGBitmapByteOrder32Big | kCGImageAlphaNone;
			} else {
				// PNG or image with alpha
				newBitmapInfo = kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedLast;
			}
			CGContextRef ctx = CGBitmapContextCreate(nil, (size_t) image.size.width, (size_t) image.size.height,
					CGImageGetBitsPerComponent(cgImage), 0,
					CGImageGetColorSpace(cgImage),
					newBitmapInfo);
			CGContextConcatCTM(ctx, transform);
			CGContextDrawImage(ctx, CGRectMake(0,0,image.size.width,image.size.height), cgImage);
			CGImageRef cgimg = CGBitmapContextCreateImage(ctx);
			CGContextRelease(ctx);

			return cgimg;
		@}

		public override void Unprepare( Brush brush )
		{
			IntPtr ip;
			if (_gradientBrushes.TryGetValue( brush, out ip ))
			{
				VerifyCreated();
				ReleaseGradient(_context, ip);
				_gradientBrushes.Remove(brush);
			}
			if (_angularTables.TryGetValue( brush, out ip ))
			{
				ReleaseAngularTable(ip);
				_angularTables.Remove(brush);
			}
			if (_meshImages.TryGetValue( brush, out ip ))
			{
				ReleaseImage(_context, ip);
				_meshImages.Remove(brush);
				_patternVersions.Remove(brush);
			}
			if (_imageBrushes.TryGetValue( brush, out ip ))
			{
				VerifyCreated();
				ReleaseImage(_context, ip);
				_imageBrushes.Remove(brush);
			}
		}

		public override void FillPath( SurfacePath path, Brush fill )
		{
			VerifyBegun();
			var cgPath = path as CoreGraphicsSurfacePath;
			if (cgPath == null)
			{
				Fuse.Diagnostics.InternalError( "Non CoreGraphicSurfacePath used", path );
				return;
			}
			FillPathImpl(cgPath.Path, fill, cgPath.FillRule);
		}

		void FillPathImpl( IntPtr path, Brush fill, FillRule fillRule)
		{
			bool eoFill = fillRule == FillRule.EvenOdd;

			var solidColor = fill as ISolidColor;
			if (solidColor != null)
			{
				var color = solidColor.Color;
				FillPathSolidColor(_context, path, color.X, color.Y, color.Z, color.W, eoFill);
				return;
			}

			var linearGradient = fill as LinearGradient;
			if (linearGradient != null)
			{
				IntPtr gradient;
				if (!_gradientBrushes.TryGetValue( fill, out gradient ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared LinearGradient", fill );
					return;
				}

				var ends = linearGradient.GetEffectiveEndPoints(ElementSize) * _pixelsPerPoint;
				FillPathLinearGradient(_context, path, gradient, ends[0], ends[1], ends[2], ends[3], eoFill);
				return;
			}

			var radialGradient = fill as RadialGradient;
			if (radialGradient != null)
			{
				IntPtr gradient;
				if (!_gradientBrushes.TryGetValue( fill, out gradient ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared RadialGradient", fill );
					return;
				}

				var center = radialGradient.GetEffectiveCenter(ElementSize) * _pixelsPerPoint;
				var startRadius = radialGradient.GetEffectiveStartRadius(ElementSize) * _pixelsPerPoint;
				var endRadius = radialGradient.GetEffectiveEndRadius(ElementSize) * _pixelsPerPoint;
				var radialSize = ElementSize * _pixelsPerPoint;
				var focus = radialGradient.GetEffectiveFocus(ElementSize) * _pixelsPerPoint;
				FillPathRadialGradient(_context, path, gradient, center.X, center.Y, focus.X, focus.Y, startRadius, endRadius, radialSize.X, radialSize.Y, eoFill);
				return;
			}

			var patternFill = fill as Pattern;
			if (patternFill != null)
			{
				IntPtr tile;
				if (!_meshImages.TryGetValue( fill, out tile ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared Pattern", fill );
					return;
				}

				var shift = patternFill.Shift * _pixelsPerPoint;
				FillPathPattern(_context, path, tile, patternFill.Period * _pixelsPerPoint, Math.DegreesToRadians(patternFill.AngleDegrees), shift.X, shift.Y, eoFill);
				return;
			}

			var meshGradient = fill as MeshGradient;
			if (meshGradient != null)
			{
				IntPtr image;
				if (!_meshImages.TryGetValue( fill, out image ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared MeshGradient", fill );
					return;
				}

				var meshSize = ElementSize * _pixelsPerPoint;
				FillPathMesh(_context, path, image, meshSize.X, meshSize.Y, eoFill);
				return;
			}

			var angularGradient = fill as AngularGradient;
			if (angularGradient != null)
			{
				IntPtr table;
				if (!_angularTables.TryGetValue( fill, out table ))
				{
					Fuse.Diagnostics.InternalError( "Unprepared AngularGradient", fill );
					return;
				}

				var center = angularGradient.GetEffectiveCenter(ElementSize) * _pixelsPerPoint;
				var size = ElementSize * _pixelsPerPoint;
				FillPathAngularGradient(_context, path, table, center.X, center.Y, angularGradient.StartAngle,
					(int)Math.Ceil(size.X), (int)Math.Ceil(size.Y), eoFill);
				return;
			}

			var imageFill = fill as ImageFill;
			if (imageFill != null)
			{
				IntPtr image;
				if (!_imageBrushes.TryGetValue( fill, out image ) )
				{
					var src = imageFill.Source;
					if (src != null && src.State == Fuse.Resources.ImageSourceState.Ready)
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

				FillPathImage(_context, path, image, pixelOrigin.X, pixelOrigin.Y, tileSize.X, tileSize.Y, eoFill);
				return;
			}

			Fuse.Diagnostics.UserError( "Unsupported brush", fill );
		}

		public override void StrokePath( SurfacePath path, Stroke stroke )
		{
			VerifyBegun();

			var cgPath = path as CoreGraphicsSurfacePath;
			if (cgPath == null)
			{
				Fuse.Diagnostics.InternalError( "Non CoreGraphicSurfacePath used", path );
				return;
			}

			var source = cgPath.Path;
			var trimmed = IntPtr.Zero;
			var dashed = IntPtr.Zero;
			if (stroke.IsTrimmed)
			{
				var from = Math.Clamp(stroke.TrimStart, 0.0f, 1.0f);
				var to = Math.Clamp(stroke.TrimEnd, 0.0f, 1.0f);
				if (from == to)
					return;
				trimmed = CreateTrimmedPath(source, from, to);
				source = trimmed;
			}

			if (stroke.IsDashed)
			{
				dashed = CreateDashedPath(source,
					Math.Max(stroke.DashLength, 0.001f) * _pixelsPerPoint,
					stroke.GapLength * _pixelsPerPoint,
					stroke.DashOffset * _pixelsPerPoint);
				source = dashed;
			}

			var strokedPath = CreateStrokedPath(source, stroke.Width * _pixelsPerPoint,
				(int)stroke.LineJoin, (int)stroke.LineCap, stroke.LineJoinMiterLimit);
			FillPathImpl(strokedPath, stroke.Brush, FillRule.NonZero);
			PathRelease(strokedPath);
			if (dashed != IntPtr.Zero)
				PathRelease(dashed);
			if (trimmed != IntPtr.Zero)
				PathRelease(trimmed);
		}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CreateTrimmedPath(IntPtr path, float from, float to)
		@{
			struct Polyline
			{
				std::vector<CGPoint> Points;
				bool Closed;
				double Length;
			};
			struct Walk
			{
				std::vector<Polyline> Lines;
				CGPoint Current;
				CGPoint Start;
			};

			Walk walk;
			walk.Current = walk.Start = CGPointMake(0, 0);

			CGPathApply((CGPathRef)path, &walk, [](void* info, const CGPathElement* element)
			{
				auto w = (Walk*)info;
				auto add = [w](CGPoint p)
				{
					if (w->Lines.empty())
						w->Lines.push_back(Polyline());
					w->Lines.back().Points.push_back(p);
					w->Current = p;
				};
				switch (element->type)
				{
				case kCGPathElementMoveToPoint:
					w->Lines.push_back(Polyline());
					w->Start = element->points[0];
					add(element->points[0]);
					break;
				case kCGPathElementAddLineToPoint:
					add(element->points[0]);
					break;
				case kCGPathElementAddQuadCurveToPoint:
				{
					CGPoint p0 = w->Current, p1 = element->points[0], p2 = element->points[1];
					for (int i = 1; i <= 16; ++i)
					{
						double t = i / 16.0, u = 1 - t;
						add(CGPointMake(u*u*p0.x + 2*u*t*p1.x + t*t*p2.x, u*u*p0.y + 2*u*t*p1.y + t*t*p2.y));
					}
					break;
				}
				case kCGPathElementAddCurveToPoint:
				{
					CGPoint p0 = w->Current, p1 = element->points[0], p2 = element->points[1], p3 = element->points[2];
					for (int i = 1; i <= 24; ++i)
					{
						double t = i / 24.0, u = 1 - t;
						add(CGPointMake(
							u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x,
							u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y));
					}
					break;
				}
				case kCGPathElementCloseSubpath:
					if (!w->Lines.empty())
					{
						w->Lines.back().Closed = true;
						w->Lines.back().Points.push_back(w->Start);
						w->Current = w->Start;
					}
					break;
				}
			});

			double total = 0;
			for (auto& line : walk.Lines)
			{
				line.Length = 0;
				for (size_t i = 1; i < line.Points.size(); ++i)
					line.Length += hypot(line.Points[i].x - line.Points[i-1].x, line.Points[i].y - line.Points[i-1].y);
				total += line.Length;
			}

			CGMutablePathRef result = CGPathCreateMutable();
			if (total <= 0)
				return result;

			auto extract = [&](double lo, double hi)
			{
				double base = 0;
				for (auto& line : walk.Lines)
				{
					double a = std::max(lo - base, 0.0), b = std::min(hi - base, line.Length);
					if (b > a)
					{
						double walked = 0;
						bool started = false;
						for (size_t i = 1; i < line.Points.size(); ++i)
						{
							CGPoint p = line.Points[i-1], q = line.Points[i];
							double seg = hypot(q.x - p.x, q.y - p.y);
							double s0 = walked, s1 = walked + seg;
							walked = s1;
							if (seg <= 0 || s1 <= a || s0 >= b)
								continue;
							double ta = std::max(a - s0, 0.0) / seg, tb = std::min(b - s0, seg) / seg;
							CGPoint pa = CGPointMake(p.x + (q.x - p.x) * ta, p.y + (q.y - p.y) * ta);
							CGPoint pb = CGPointMake(p.x + (q.x - p.x) * tb, p.y + (q.y - p.y) * tb);
							if (!started)
							{
								CGPathMoveToPoint(result, nullptr, pa.x, pa.y);
								started = true;
							}
							CGPathAddLineToPoint(result, nullptr, pb.x, pb.y);
						}
					}
					base += line.Length;
				}
			};

			if (from <= to)
				extract(from * total, to * total);
			else
			{
				extract(from * total, total);
				extract(0, to * total);
			}
			return (void*)result;
		@}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CreateDashedPath(IntPtr path, float dash, float gap, float phase)
		@{
			CGFloat lengths[] = { dash, gap };
			auto res = CGPathCreateCopyByDashingPath( (CGPathRef)path, nullptr, phase, lengths, 2);
			return (void*)res;
		@}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CreateStrokedPath(IntPtr path, float width,
			int fjoin, int fcap, float miterLimit)
		@{
			//supported by test SurfaceTest.EnumChecks
			CGLineJoin joinMap[] = { kCGLineJoinMiter, kCGLineJoinRound, kCGLineJoinBevel };
			auto join = joinMap[std::max(0,std::min(2,fjoin))];
			CGLineCap capMap[] = { kCGLineCapButt, kCGLineCapRound, kCGLineCapSquare };
			auto cap = capMap[std::max(0,std::min(2,fcap))];

			auto res = CGPathCreateCopyByStrokingPath( (CGPathRef)path, nullptr,
				width, cap, join, miterLimit);
			return (void*)res;
		@}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CGFloatNewArray(int size)
		@{
			return new CGFloat[size];
		@}

		[Foreign(Language.CPlusPlus)]
		static void CGFloatDeleteArray(IntPtr a)
		@{
			return delete[]((CGFloat*)a);
		@}

		[Foreign(Language.CPlusPlus)]
		static void CGFloatSet(IntPtr a, int index, double value)
		@{
			((CGFloat*)a)[index] = (CGFloat)value;
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathSolidColor(IntPtr cp, IntPtr path, float r, float g, float b, float a, bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			CGFloat color[] = {r,g,b,a};
			CGColorRef colorRef = CGColorCreate(ctx->ColorSpace, color);
			CGContextSetFillColorWithColor(ctx->Context, colorRef);

			ctx->FillPath((CGPathRef)path, eoFill);
			CGColorRelease(colorRef);
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathLinearGradient(IntPtr cp, IntPtr path, IntPtr gradient,
			float sx, float sy, float ex, float ey, bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState();

			//clip to path
			ctx->ClipPath((CGPathRef)path, eoFill);

			CGContextDrawLinearGradient(ctx->Context, (CGGradientRef)gradient, CGPoint{sx,sy}, CGPoint{ex,ey},
				kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);

			ctx->RestoreState();
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathRadialGradient(IntPtr cp, IntPtr path, IntPtr gradient,
			float cx, float cy, float fx, float fy, float startRadius, float endRadius, float width, float height, bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState();

			ctx->ClipPath((CGPathRef)path, eoFill);

			const CGGradientDrawingOptions options = kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation;
			const float cap = 160;
			float longest = fmaxf(width, height);
			if (longest <= cap || width < 1 || height < 1)
			{
				CGContextDrawRadialGradient(ctx->Context, (CGGradientRef)gradient, CGPoint{fx,fy}, startRadius, CGPoint{cx,cy}, endRadius, options);
			}
			else
			{
				float s = cap / longest;
				int w = (int)ceilf(width * s), h = (int)ceilf(height * s);
				CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
				CGContextRef bitmap = CGBitmapContextCreate(nullptr, w, h, 8, 0, space,
					kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
				CGContextTranslateCTM(bitmap, 0, h);
				CGContextScaleCTM(bitmap, s, -s);
				CGContextDrawRadialGradient(bitmap, (CGGradientRef)gradient, CGPoint{fx,fy}, startRadius, CGPoint{cx,cy}, endRadius, options);
				CGImageRef image = CGBitmapContextCreateImage(bitmap);

				CGContextSetInterpolationQuality(ctx->Context, kCGInterpolationHigh);
				CGContextTranslateCTM(ctx->Context, 0, height);
				CGContextScaleCTM(ctx->Context, 1, -1);
				CGContextDrawImage(ctx->Context, CGRectMake(0, 0, width, height), image);

				CGImageRelease(image);
				CGContextRelease(bitmap);
				CGColorSpaceRelease(space);
			}

			ctx->RestoreState();
		@}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CreateAngularTable(IntPtr colors, IntPtr stops, int count)
		@{
			const int size = 1024;
			auto table = (uint32_t*)malloc(size * sizeof(uint32_t));
			auto c = (CGFloat*)colors;
			auto o = (CGFloat*)stops;
			for (int i = 0; i < size; ++i)
			{
				CGFloat t = (CGFloat)i / (size - 1);
				CGFloat r, g, b, a;
				if (t <= o[0])
				{
					r = c[0]; g = c[1]; b = c[2]; a = c[3];
				}
				else if (t >= o[count - 1])
				{
					int k = (count - 1) * 4;
					r = c[k]; g = c[k + 1]; b = c[k + 2]; a = c[k + 3];
				}
				else
				{
					int j = 0;
					while (j < count - 2 && t > o[j + 1])
						++j;
					CGFloat span = o[j + 1] - o[j];
					CGFloat f = span > 0 ? (t - o[j]) / span : 1;
					int k0 = j * 4, k1 = (j + 1) * 4;
					r = c[k0] + (c[k1] - c[k0]) * f;
					g = c[k0 + 1] + (c[k1 + 1] - c[k0 + 1]) * f;
					b = c[k0 + 2] + (c[k1 + 2] - c[k0 + 2]) * f;
					a = c[k0 + 3] + (c[k1 + 3] - c[k0 + 3]) * f;
				}
				uint32_t pr = (uint32_t)(r * a * 255 + 0.5);
				uint32_t pg = (uint32_t)(g * a * 255 + 0.5);
				uint32_t pb = (uint32_t)(b * a * 255 + 0.5);
				uint32_t pa = (uint32_t)(a * 255 + 0.5);
				table[i] = pr | (pg << 8) | (pb << 16) | (pa << 24);
			}
			return table;
		@}

		[Foreign(Language.ObjC)]
		static IntPtr CreateMeshImage(byte[] bytes, int size)
		@{
			uArray* arr = [bytes unoArray];
			NSData* data = [NSData dataWithBytes:arr->Ptr() length:arr->Length()];
			CGDataProviderRef provider = CGDataProviderCreateWithCFData((CFDataRef)data);
			CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
			CGImageRef image = CGImageCreate(size, size, 8, 32, (size_t)size * 4, space,
				kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big, provider, NULL, true, kCGRenderingIntentDefault);
			CGColorSpaceRelease(space);
			CGDataProviderRelease(provider);
			return (void*)image;
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathPattern(IntPtr cp, IntPtr path, IntPtr image, float period, float angle, float shiftX, float shiftY, bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState();
			ctx->ClipPath((CGPathRef)path, eoFill);
			CGContextSetInterpolationQuality(ctx->Context, kCGInterpolationHigh);
			CGContextTranslateCTM(ctx->Context, shiftX, shiftY);
			CGContextRotateCTM(ctx->Context, angle);
			CGContextScaleCTM(ctx->Context, 1, -1);
			CGContextDrawTiledImage(ctx->Context, CGRectMake(0, -period, period, period), (CGImageRef)image);
			ctx->RestoreState();
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathMesh(IntPtr cp, IntPtr path, IntPtr image, float width, float height, bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState();
			ctx->ClipPath((CGPathRef)path, eoFill);
			CGContextSetInterpolationQuality(ctx->Context, kCGInterpolationHigh);
			CGContextTranslateCTM(ctx->Context, 0, height);
			CGContextScaleCTM(ctx->Context, 1, -1);
			CGContextDrawImage(ctx->Context, CGRectMake(0, 0, width, height), (CGImageRef)image);
			ctx->RestoreState();
		@}

		[Foreign(Language.CPlusPlus)]
		static void ReleaseAngularTable(IntPtr table)
		@{
			free(table);
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathAngularGradient(IntPtr cp, IntPtr path, IntPtr table,
			float cx, float cy, float startAngle, int width, int height, bool eoFill)
		@{
			if (width <= 0 || height <= 0)
				return;

			auto ctx = (CGLib::Context*)cp;
			auto lut = (const uint32_t*)table;
			const int size = 1024;

			const float cap = 384;
			float scale = fminf(1.0f, cap / fmaxf((float)width, (float)height));
			int w = (int)ceilf(width * scale), h = (int)ceilf(height * scale);
			float rcx = cx * scale, rcy = cy * scale;

			auto pixels = (uint32_t*)malloc((size_t)w * h * sizeof(uint32_t));
			const float turn = 6.2831853071795864f;
			for (int y = 0; y < h; ++y)
			{
				float dy = (y + 0.5f) - rcy;
				for (int x = 0; x < w; ++x)
				{
					float dx = (x + 0.5f) - rcx;
					float t = (atan2f(dy, dx) - startAngle) / turn;
					t -= floorf(t);
					int index = (int)(t * (size - 1) + 0.5f);
					pixels[(size_t)y * w + x] = lut[index];
				}
			}

			CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
			CGContextRef bitmap = CGBitmapContextCreate(pixels, w, h, 8, (size_t)w * 4, space,
				kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
			CGImageRef image = CGBitmapContextCreateImage(bitmap);

			ctx->SaveState();
			ctx->ClipPath((CGPathRef)path, eoFill);
			CGContextSetInterpolationQuality(ctx->Context, kCGInterpolationHigh);
			CGContextTranslateCTM(ctx->Context, 0, height);
			CGContextScaleCTM(ctx->Context, 1, -1);
			CGContextDrawImage(ctx->Context, CGRectMake(0, 0, width, height), image);
			ctx->RestoreState();

			CGImageRelease(image);
			CGContextRelease(bitmap);
			CGColorSpaceRelease(space);
			free(pixels);
		@}

		[Foreign(Language.CPlusPlus)]
		static void FillPathImage(IntPtr cp, IntPtr path, IntPtr image,
			float originX, float originY, float tileSizeX, float tileSizeY,
			bool eoFill)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState(); //no other way to restore clip

			ctx->ClipPath((CGPathRef)path, eoFill);

			CGContextDrawTiledImage(ctx->Context,
				CGRectMake(originX, originY, tileSizeX, tileSizeY), (CGImageRef)image );

			ctx->RestoreState();
		@}

		[Foreign(Language.CPlusPlus)]
		static IntPtr CreateLinearGradient(IntPtr cp, IntPtr colors, IntPtr stops, int count)
		@{
			auto ctx = (CGLib::Context*)cp;
			return CGGradientCreateWithColorComponents(ctx->ColorSpace,
				(CGFloat*)colors, (CGFloat*)stops, count);
		@}

		[Foreign(Language.CPlusPlus)]
		static void ReleaseGradient(IntPtr cp, IntPtr gradient)
		@{
			CGGradientRelease((CGGradientRef)gradient);
		@}

		[Foreign(Language.CPlusPlus)]
		static void ReleaseImage(IntPtr cp, IntPtr gradient)
		@{
			CGImageRelease((CGImageRef)gradient);
		@}

		static bool _transformWarn;
		public override void PushTransform( float4x4 t )
		{
			VerifyBegun();
			SaveContextState(_context);

			//these matrix entries aren't used, so warn if they aren't the identity value
			const float zeroTolerance = 1e-05f;
			if (!_transformWarn && (Math.Abs(t.M13) > zeroTolerance ||
				Math.Abs(t.M14) > zeroTolerance ||
				Math.Abs(t.M23) > zeroTolerance ||
				Math.Abs(t.M24) > zeroTolerance ||
				Math.Abs(t.M31) > zeroTolerance ||
				Math.Abs(t.M32) > zeroTolerance ||
				Math.Abs(t.M34) > zeroTolerance ||
				Math.Abs(t.M43) > zeroTolerance ||
				Math.Abs(t.M44-1) > zeroTolerance))
			{
				//skip M33 since Z scaling of flat objects is okay and common
				Fuse.Diagnostics.UserWarning(
					"iOS/macOS does not support 3d or shear transforms for vector graphics", this );
				_transformWarn = true;
			}

			ConcatTransform(_context, t.M11, t.M12, t.M21, t.M22,
				t.M41 * _pixelsPerPoint, t.M42 * _pixelsPerPoint);
		}

		[Foreign(Language.CPlusPlus)]
		static void SaveContextState(IntPtr cp)
		@{
			auto ctx = (CGLib::Context*)cp;
			ctx->SaveState();
		@}

		[Foreign(Language.CPlusPlus)]
		static void ConcatTransform(IntPtr cp, float m11, float m12, float m21, float m22, float m31, float m32)
		@{
			auto ctx = (CGLib::Context*)cp;
			auto ctm = CGAffineTransformMake(m11, m12, m21, m22, m31, m32);
			CGContextConcatCTM(ctx->Context, ctm);
		@}

		public override void PopTransform()
		{
			VerifyBegun();
			RestoreContextState(_context);
		}

		[Foreign(Language.CPlusPlus)]
		static void RestoreContextState(IntPtr cp)
		@{
			auto ctx = (CGLib::Context*)cp;
			if (!ctx->RestoreState())
			{
				@{Fuse.Diagnostics.InternalError(string, object, string, int, string):call(uString::Utf8("Failed to restore state"), NULL, uString::Utf8(__FILE__), __LINE__, uString::Utf8(""))};
			}
		@}
	}
}
