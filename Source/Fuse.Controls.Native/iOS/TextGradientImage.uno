using Uno;
using Uno.Compiler.ExportTargetInterop;

using Fuse.Drawing;

namespace Fuse.Controls.Native.iOS
{
	[Require("source.include", "UIKit/UIKit.h")]
	[Require("source.include", "CoreGraphics/CoreGraphics.h")]
	[Require("source.include", "cmath")]
	[Require("source.include", "cstdlib")]
	extern(iOS) static class TextGradientImage
	{
		/** An image of the brush the size of a text view, to use as the pattern colour of its text. */
		public static ObjC.Object Create(Brush brush, float2 size, float pixelsPerPoint)
		{
			var mesh = brush as MeshGradient;
			if (mesh != null)
				return RenderMesh(mesh.BakePremultipliedBytes(MeshGradient.NativeBakedSize), MeshGradient.NativeBakedSize,
					size.X * pixelsPerPoint, size.Y * pixelsPerPoint, pixelsPerPoint);

			var gradient = brush as GradientBrush;
			if (gradient == null)
			{
				var solid = brush as ISolidColor;
				if (solid == null)
				{
					Fuse.Diagnostics.UserError( "Text can only be filled with a color or a gradient", brush );
					return null;
				}
				var c = solid.Color;
				return Render(0, IntPtr.Zero, IntPtr.Zero, 1, size.X * pixelsPerPoint, size.Y * pixelsPerPoint, pixelsPerPoint,
					0, 0, 0, 0, c.X, c.Y, c.Z, c.W, true);
			}

			var stops = gradient.SortedStops;
			if (stops.Length == 0)
				return null;

			var colors = NewArray(stops.Length * 4);
			var offsets = NewArray(stops.Length);
			for (int i = 0; i < stops.Length; ++i)
			{
				var stop = stops[i];
				SetValue(colors, i * 4 + 0, stop.Color.X);
				SetValue(colors, i * 4 + 1, stop.Color.Y);
				SetValue(colors, i * 4 + 2, stop.Color.Z);
				SetValue(colors, i * 4 + 3, stop.Color.W);
				SetValue(offsets, i, Math.Clamp(stop.Offset, 0.0f, 1.0f));
			}

			var pixels = size * pixelsPerPoint;
			ObjC.Object image = null;

			var linear = brush as LinearGradient;
			var radial = brush as RadialGradient;
			var angular = brush as AngularGradient;
			if (linear != null)
			{
				var ends = linear.GetEffectiveEndPoints(size) * pixelsPerPoint;
				image = Render(0, colors, offsets, stops.Length, pixels.X, pixels.Y, pixelsPerPoint,
					ends[0], ends[1], ends[2], ends[3], 0, 0, 0, 0, false);
			}
			else if (radial != null)
			{
				var center = radial.GetEffectiveCenter(size) * pixelsPerPoint;
				var focus = radial.GetEffectiveFocus(size) * pixelsPerPoint;
				image = Render(1, colors, offsets, stops.Length, pixels.X, pixels.Y, pixelsPerPoint,
					center.X, center.Y, radial.GetEffectiveStartRadius(size) * pixelsPerPoint,
					radial.GetEffectiveEndRadius(size) * pixelsPerPoint, focus.X, focus.Y, 0, 0, false);
			}
			else if (angular != null)
			{
				var center = angular.GetEffectiveCenter(size) * pixelsPerPoint;
				image = Render(2, colors, offsets, stops.Length, pixels.X, pixels.Y, pixelsPerPoint,
					center.X, center.Y, angular.StartAngle, 0, 0, 0, 0, 0, false);
			}
			else
				Fuse.Diagnostics.UserError( "Unsupported gradient for text", brush );

			FreeArray(colors);
			FreeArray(offsets);
			return image;
		}

		[Foreign(Language.CPlusPlus)]
		static IntPtr NewArray(int size)
		@{
			return new CGFloat[size];
		@}

		[Foreign(Language.CPlusPlus)]
		static void FreeArray(IntPtr a)
		@{
			delete[]((CGFloat*)a);
		@}

		[Foreign(Language.CPlusPlus)]
		static void SetValue(IntPtr a, int index, double value)
		@{
			((CGFloat*)a)[index] = (CGFloat)value;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object RenderMesh(byte[] bytes, int meshSize, float width, float height, float scale)
		@{
			int w = (int)ceilf(width), h = (int)ceilf(height);
			if (w <= 0 || h <= 0)
				return nil;

			uArray* arr = [bytes unoArray];
			NSData* data = [NSData dataWithBytes:arr->Ptr() length:arr->Length()];
			CGDataProviderRef provider = CGDataProviderCreateWithCFData((CFDataRef)data);
			CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
			CGImageRef mesh = CGImageCreate(meshSize, meshSize, 8, 32, (size_t)meshSize * 4, space,
				kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big, provider, NULL, true, kCGRenderingIntentDefault);

			CGContextRef ctx = CGBitmapContextCreate(nullptr, w, h, 8, 0, space,
				kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
			CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
			CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), mesh);
			CGImageRef cgImage = CGBitmapContextCreateImage(ctx);
			UIImage* image = [UIImage imageWithCGImage:cgImage scale:scale orientation:UIImageOrientationUp];

			CGImageRelease(cgImage);
			CGContextRelease(ctx);
			CGImageRelease(mesh);
			CGColorSpaceRelease(space);
			CGDataProviderRelease(provider);
			return image;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object Render(int kind, IntPtr colors, IntPtr offsets, int count,
			float width, float height, float scale,
			float p0, float p1, float p2, float p3,
			float r, float g, float b, float a, bool solid)
		@{
			int w = (int)ceilf(width), h = (int)ceilf(height);
			if (w <= 0 || h <= 0)
				return nil;

			CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
			CGContextRef ctx = CGBitmapContextCreate(nullptr, w, h, 8, 0, space,
				kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);

			CGContextTranslateCTM(ctx, 0, h);
			CGContextScaleCTM(ctx, 1, -1);

			if (solid)
			{
				CGContextSetRGBFillColor(ctx, r, g, b, a);
				CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
			}
			else if (kind == 2)
			{
				auto c = (const CGFloat*)colors;
				auto o = (const CGFloat*)offsets;
				const int size = 1024;
				uint32_t lut[size];
				for (int i = 0; i < size; ++i)
				{
					CGFloat t = (CGFloat)i / (size - 1);
					CGFloat cr, cg, cb, ca;
					if (t <= o[0])
					{
						cr = c[0]; cg = c[1]; cb = c[2]; ca = c[3];
					}
					else if (t >= o[count - 1])
					{
						int k = (count - 1) * 4;
						cr = c[k]; cg = c[k + 1]; cb = c[k + 2]; ca = c[k + 3];
					}
					else
					{
						int j = 0;
						while (j < count - 2 && t > o[j + 1])
							++j;
						CGFloat span = o[j + 1] - o[j];
						CGFloat f = span > 0 ? (t - o[j]) / span : 1;
						int k0 = j * 4, k1 = (j + 1) * 4;
						cr = c[k0] + (c[k1] - c[k0]) * f;
						cg = c[k0 + 1] + (c[k1 + 1] - c[k0 + 1]) * f;
						cb = c[k0 + 2] + (c[k1 + 2] - c[k0 + 2]) * f;
						ca = c[k0 + 3] + (c[k1 + 3] - c[k0 + 3]) * f;
					}
					lut[i] = (uint32_t)(cr * ca * 255 + 0.5) | ((uint32_t)(cg * ca * 255 + 0.5) << 8)
						| ((uint32_t)(cb * ca * 255 + 0.5) << 16) | ((uint32_t)(ca * 255 + 0.5) << 24);
				}

				auto pixels = (uint32_t*)CGBitmapContextGetData(ctx);
				size_t stride = CGBitmapContextGetBytesPerRow(ctx) / 4;
				const float turn = 6.2831853071795864f;
				for (int y = 0; y < h; ++y)
				{
					float dy = (y + 0.5f) - p1;
					for (int x = 0; x < w; ++x)
					{
						float t = (atan2f(dy, (x + 0.5f) - p0) - p2) / turn;
						t -= floorf(t);
						pixels[(size_t)y * stride + x] = lut[(int)(t * (size - 1) + 0.5f)];
					}
				}
			}
			else
			{
				CGGradientRef gradient = CGGradientCreateWithColorComponents(space, (const CGFloat*)colors, (const CGFloat*)offsets, count);
				CGGradientDrawingOptions options = kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation;
				if (kind == 0)
					CGContextDrawLinearGradient(ctx, gradient, CGPointMake(p0, p1), CGPointMake(p2, p3), options);
				else
					CGContextDrawRadialGradient(ctx, gradient, CGPointMake(r, g), p2, CGPointMake(p0, p1), p3, options);
				CGGradientRelease(gradient);
			}

			CGImageRef cgImage = CGBitmapContextCreateImage(ctx);
			UIImage* image = [UIImage imageWithCGImage:cgImage scale:scale orientation:UIImageOrientationUp];
			CGImageRelease(cgImage);
			CGContextRelease(ctx);
			CGColorSpaceRelease(space);
			return image;
		@}
	}
}
