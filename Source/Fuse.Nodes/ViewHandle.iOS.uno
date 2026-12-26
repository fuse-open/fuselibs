using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Uno.UX;
using Uno.IO;

namespace Fuse.Controls.Native
{


	[Require("source.include", "UIKit/UIKit.h")]
	[Require("source.include", "iOS/Helpers.h")]
	[Require("source.include", "iOS/CanvasViewGroup.h")]
	[Require("source.include", "iOS/BackdropBlurView.h")]
	[Require("source.include", "iOS/HalftoneView.h")]
	[Require("source.include", "iOS/InnerShadowView.h")]
	[Require("xcode.framework", "Metal")]
	[Require("xcode.framework", "CoreVideo")]
	[Require("source.include", "CoreGraphics/CoreGraphics.h")]
	[Require("source.include", "QuartzCore/QuartzCore.h")]
	[Require("source.include", "objc/message.h")]
	extern(iOS) public class ViewHandle : IDisposable, INativeEffectTarget
	{
		public enum InputMode
		{
			Automatic,
			Manual
		}

		public enum Invalidation
		{
			None,
			OnInvalidateVisual,
		}

		public readonly ObjC.Object NativeHandle;

		internal readonly bool IsLeafView;
		internal readonly bool NeedsInvalidation;

		internal bool NeedsRenderBounds;

		readonly InputMode _inputMode;

		public ViewHandle(ObjC.Object nativeHandle, InputMode inputMode = InputMode.Automatic) : this(nativeHandle, false, inputMode) { }

		public ViewHandle(ObjC.Object nativeHandle, bool isLeafView, InputMode inputMode = InputMode.Automatic, Invalidation invalidation = Invalidation.None)
		{
			NativeHandle = nativeHandle;
			IsLeafView = isLeafView;
			NeedsInvalidation = invalidation == Invalidation.OnInvalidateVisual;
			_inputMode = inputMode;
			InitAnchorPoint();
			IsEnabled = true;
			HitTestEnabled = true;
		}

		public override string ToString()
		{
			return "Fuse.Controls.Native.ViewHandle(" + Format() + ")";
		}

		public virtual void Dispose() {}

		internal bool HandlesInput
		{
			get { return _inputMode == InputMode.Manual; }
		}

		float2 _position = float2(0.0f);
		float2 _size = float2(0.0f);
		internal protected float2 Position
		{
			get { return _position; }
			private set
			{
				_position = value;
				OnPositionChanged();
			}
		}
		internal protected float2 Size
		{
			get { return _size; }
			private set
			{
				_size = value;
				OnSizeChanged();
			}
		}

		public virtual ObjC.Object HitTestHandle
		{
			get { return GetHitTesthandle(); }
		}

		[Foreign(Language.ObjC)]
		ObjC.Object GetHitTesthandle()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			if ([view isKindOfClass:[ShapeView class]])
			{
				auto sv = (ShapeView*)view;
				return [sv childrenView];
			}
			else return view;
		@}

		internal bool IsEnabled { get; set; }
		internal bool HitTestEnabled { get; set; }

		internal protected virtual void OnPositionChanged() {}
		internal protected virtual void OnSizeChanged() {}

		[Foreign(Language.ObjC)]
		public void SetAccessibilityIdentifier(string name)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[view setAccessibilityIdentifier:name];
		@}

		[Foreign(Language.ObjC)]
		void InitAnchorPoint()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[[view layer] setAnchorPoint: { 0.0f, 0.0f }];
		@}

		[Foreign(Language.ObjC)]
		public void SetClipToBounds(bool clipToBounds)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[view setClipsToBounds:clipToBounds];
		@}

		bool _hasClip;

		public void ClearEffects()
		{
			SetBlend(0);
			if (_hasClip)
			{
				_hasClip = false;
				ClearClipPath();
			}
			ClearHalftone();
			ClearInnerShadow();
			ClearBackdropBlur();
			ClearShadow();
		}

		public bool SetShadow(float4 color, float2 offset, float radius, float spread)
		{
			var scale = 1.0f / Math.Max(1.0f - spread, 1e-4f);
			SetShadowImpl(color.X, color.Y, color.Z, Math.Min(1.0f, color.W * scale), offset.X, offset.Y, radius * 0.5f);
			return true;
		}

		public bool SetInnerShadow(float4 color, float2 offset, float radius, float4 cornerRadius, float[] outline)
		{
			return SetInnerShadowImpl(color.X, color.Y, color.Z, color.W, offset.X, offset.Y, radius * 0.5f, cornerRadius.X, cornerRadius.Y, cornerRadius.Z, cornerRadius.W, outline, outline == null ? -1 : outline.Length);
		}

		[Foreign(Language.ObjC)]
		bool SetInnerShadowImpl(float r, float g, float b, float a, float offsetX, float offsetY, float radius, float tl, float tr, float br, float bl, float[] outline, int outlineCount)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			InnerShadowView* shadow = [[InnerShadowView alloc] init];
			shadow.red = r;
			shadow.green = g;
			shadow.blue = b;
			shadow.shadowAlpha = a;
			shadow.shadowOffsetValue = CGSizeMake(offsetX, offsetY);
			shadow.radius = radius;
			shadow.topLeft = tl;
			shadow.topRight = tr;
			shadow.bottomRight = br;
			shadow.bottomLeft = bl;
			if (outlineCount >= 0)
			{
				NSMutableArray* values = [NSMutableArray arrayWithCapacity:outlineCount];
				for (int i = 0; i < outlineCount; i++)
					[values addObject:[NSNumber numberWithFloat:[outline[i] floatValue]]];
				shadow.outline = values;
			}
			shadow.frame = view.bounds;
			[view addSubview:shadow];
			[shadow apply];
			return true;
		@}

		[Foreign(Language.ObjC)]
		void ClearInnerShadow()
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			for (UIView* subview in [view.subviews copy])
			{
				if ([subview isKindOfClass:[InnerShadowView class]])
					[subview removeFromSuperview];
			}
		@}

		public bool SetTextInnerShadow(float4 color, float2 offset, float radius)
		{
			return SetTextInnerShadowImpl(color.X, color.Y, color.Z, color.W, offset.X, offset.Y, radius * 0.5f);
		}

		[Foreign(Language.ObjC)]
		bool SetTextInnerShadowImpl(float r, float g, float b, float a, float offsetX, float offsetY, float radius)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			if (![view isKindOfClass:[UILabel class]])
				return false;
			InnerShadowView* shadow = [[InnerShadowView alloc] init];
			shadow.red = r;
			shadow.green = g;
			shadow.blue = b;
			shadow.shadowAlpha = a;
			shadow.shadowOffsetValue = CGSizeMake(offsetX, offsetY);
			shadow.radius = radius;
			shadow.label = (UILabel*)view;
			shadow.frame = view.bounds;
			[view addSubview:shadow];
			[shadow apply];
			return true;
		@}

		public bool SetBlur(float sigma)
		{
			return AddFilter("gaussianBlur", "inputRadius", sigma);
		}

		public bool SetBackdropBlur(float radius, float4 cornerRadius, bool circle, object background)
		{
			return SetBackdropBlurImpl(radius, cornerRadius.X, circle);
		}

		[Foreign(Language.ObjC)]
		bool SetBackdropBlurImpl(float radius, float cornerRadius, bool circle)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			BackdropBlurView* blurView = [[BackdropBlurView alloc] init];
			blurView.radius = radius;
			blurView.shapeCornerRadius = cornerRadius;
			blurView.isCircle = circle;
			blurView.frame = view.bounds;
			[view insertSubview:blurView atIndex:0];
			[blurView applyRadius];
			return true;
		@}

		[Foreign(Language.ObjC)]
		void ClearBackdropBlur()
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			for (UIView* subview in [view.subviews copy])
			{
				if ([subview isKindOfClass:[BackdropBlurView class]])
					[subview removeFromSuperview];
			}
		@}

		public bool SetHalftone(float spacing, float intensity, float smoothness, float dotTint, float paperTint)
		{
			return SetHalftoneImpl(spacing, intensity, smoothness, dotTint, paperTint);
		}

		[Foreign(Language.ObjC)]
		bool SetHalftoneImpl(float spacing, float intensity, float smoothness, float dotTint, float paperTint)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			HalftoneView* halftone = [[HalftoneView alloc] initWithHost:view];
			halftone.spacing = spacing;
			halftone.intensity = intensity;
			halftone.smoothness = smoothness;
			halftone.dotTint = dotTint;
			halftone.paperTint = paperTint;
			[view addSubview:halftone];
			return true;
		@}

		[Foreign(Language.ObjC)]
		void ClearHalftone()
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			for (UIView* subview in [view.subviews copy])
			{
				if ([subview isKindOfClass:[HalftoneView class]])
				{
					[(HalftoneView*)subview detach];
					[subview removeFromSuperview];
				}
			}
		@}

		public bool SetColorMatrix(float[] matrix)
		{
			return AddColorMatrixFilter(matrix);
		}

		public bool SetClipPath(float[] outline, float width, float height, float pixelsPerPoint, bool evenOdd)
		{
			_hasClip = true;
			return SetClipPathImpl(outline, outline.Length, width, height, evenOdd);
		}

		[Foreign(Language.ObjC)]
		bool SetClipPathImpl(float[] outline, int count, float width, float height, bool evenOdd)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			CGMutablePathRef path = CGPathCreateMutable();
			for (int i = 0; i + 6 < count; i += 7)
			{
				int type = (int)[outline[i] floatValue];
				CGFloat v1 = [outline[i + 1] floatValue], v2 = [outline[i + 2] floatValue];
				if (type == 0) CGPathMoveToPoint(path, NULL, v1, v2);
				else if (type == 1) CGPathAddLineToPoint(path, NULL, v1, v2);
				else if (type == 2) CGPathAddCurveToPoint(path, NULL, [outline[i + 3] floatValue], [outline[i + 4] floatValue], [outline[i + 5] floatValue], [outline[i + 6] floatValue], v1, v2);
				else CGPathCloseSubpath(path);
			}
			CAShapeLayer* mask = [CAShapeLayer layer];
			mask.frame = CGRectMake(0, 0, width, height);
			mask.path = path;
			mask.fillRule = evenOdd ? kCAFillRuleEvenOdd : kCAFillRuleNonZero;
			mask.fillColor = [UIColor blackColor].CGColor;
			view.layer.mask = mask;
			CGPathRelease(path);
			return true;
		@}

		[Foreign(Language.ObjC)]
		void ClearClipPath()
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			view.layer.mask = nil;
		@}

		[Foreign(Language.ObjC)]
		public bool SetBlend(int mode)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			NSArray* names = @[[NSNull null], @"multiplyBlendMode", @"screenBlendMode", @"plusL", @"overlayBlendMode",
				@"darkenBlendMode", @"lightenBlendMode", @"colorDodgeBlendMode", @"colorBurnBlendMode", @"hardLightBlendMode",
				@"softLightBlendMode", @"differenceBlendMode", @"exclusionBlendMode", @"hueBlendMode", @"saturationBlendMode",
				@"colorBlendMode", @"luminosityBlendMode"];
			NSString* name = (mode > 0 && mode < (int)names.count) ? names[mode] : nil;
			if (name != nil)
				for (UIView* v = view.superview; v != nil; v = v.superview)
					[v.layer setValue:[NSNumber numberWithBool:NO] forKey:@"allowsGroupBlending"];
			view.layer.compositingFilter = name;
			return true;
		@}

		static int _maskImageCount;

		public bool SetMask(FileSource file, int mode)
		{
			var path = Directory.GetUserDirectory(UserDirectory.Data) + "/maskImage" + (_maskImageCount++);
			File.WriteAllBytes(path, file.ReadAllBytes());
			var result = SetMaskImpl(path, mode);
			File.Delete(path);
			return result;
		}

		[Foreign(Language.ObjC)]
		bool SetMaskImpl(string path, int mode)
		@{
			NSData* data = [NSData dataWithContentsOfFile:path];
			UIImage* image = data != nil ? [UIImage imageWithData:data] : nil;
			if (image == nil || image.CGImage == nil)
				return false;

			CGImageRef cgImage = image.CGImage;
			if (mode == 1)
			{
				size_t w = CGImageGetWidth(cgImage);
				size_t h = CGImageGetHeight(cgImage);
				CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
				CGContextRef rgbContext = CGBitmapContextCreate(NULL, w, h, 8, w * 4, rgb, kCGImageAlphaPremultipliedLast);
				CGColorSpaceRelease(rgb);
				if (rgbContext == NULL)
					return false;
				CGContextDrawImage(rgbContext, CGRectMake(0, 0, w, h), cgImage);
				CGContextRef alphaContext = CGBitmapContextCreate(NULL, w, h, 8, w, NULL, kCGImageAlphaOnly);
				if (alphaContext == NULL)
				{
					CGContextRelease(rgbContext);
					return false;
				}
				const uint8_t* source = (const uint8_t*)CGBitmapContextGetData(rgbContext);
				uint8_t* destination = (uint8_t*)CGBitmapContextGetData(alphaContext);
				size_t sourceRow = CGBitmapContextGetBytesPerRow(rgbContext);
				size_t destinationRow = CGBitmapContextGetBytesPerRow(alphaContext);
				for (size_t y = 0; y < h; y++)
					for (size_t x = 0; x < w; x++)
						destination[y * destinationRow + x] = source[y * sourceRow + x * 4];
				CGImageRef alphaImage = CGBitmapContextCreateImage(alphaContext);
				CGContextRelease(rgbContext);
				CGContextRelease(alphaContext);
				UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
				CALayer* mask = [CALayer layer];
				mask.contents = (__bridge id)alphaImage;
				mask.contentsGravity = kCAGravityResize;
				mask.frame = view.bounds;
				view.layer.mask = mask;
				CGImageRelease(alphaImage);
				return true;
			}

			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			CALayer* mask = [CALayer layer];
			mask.contents = (__bridge id)cgImage;
			mask.contentsGravity = kCAGravityResize;
			mask.frame = view.bounds;
			view.layer.mask = mask;
			if (mode == 2)
			{
				CALayer* overlay = [CALayer layer];
				overlay.name = @"fuseMaskOverlay";
				overlay.contents = (__bridge id)cgImage;
				overlay.contentsGravity = kCAGravityResize;
				overlay.frame = view.bounds;
				overlay.compositingFilter = @"multiplyBlendMode";
				[view.layer addSublayer:overlay];
			}
			return true;
		@}

		[Foreign(Language.ObjC)]
		bool AddFilter(string type, string key, float value)
		@{
			static Class filterClass = nil;
			static SEL filterSelector = nil;
			if (filterClass == nil)
			{
				UIVisualEffectView* effectView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
				for (UIView* subview in effectView.subviews)
				{
					if ([[NSStringFromClass([subview class]) lowercaseString] containsString:@"backdrop"])
					{
						id existing = subview.layer.filters.firstObject;
						NSString* selectorName = [[[@[@"Type:", @"With", @"filter"] reverseObjectEnumerator] allObjects] componentsJoinedByString:@""];
						SEL selector = NSSelectorFromString(selectorName);
						if (existing != nil && [[existing class] respondsToSelector:selector])
						{
							filterClass = [existing class];
							filterSelector = selector;
						}
						break;
					}
				}
			}
			if (filterClass == nil)
				return false;

			id filter = ((id (*)(id, SEL, id))objc_msgSend)(filterClass, filterSelector, type);
			if (filter == nil)
				return false;

			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			[filter setValue:[NSNumber numberWithFloat:value] forKey:key];
			NSArray* filters = view.layer.filters != nil ? view.layer.filters : @[];
			view.layer.filters = [filters arrayByAddingObject:filter];
			return true;
		@}

		[Foreign(Language.ObjC)]
		bool AddColorMatrixFilter(float[] m)
		@{
			static Class filterClass = nil;
			static SEL filterSelector = nil;
			if (filterClass == nil)
			{
				UIVisualEffectView* effectView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
				for (UIView* subview in effectView.subviews)
				{
					if ([[NSStringFromClass([subview class]) lowercaseString] containsString:@"backdrop"])
					{
						id existing = subview.layer.filters.firstObject;
						NSString* selectorName = [[[@[@"Type:", @"With", @"filter"] reverseObjectEnumerator] allObjects] componentsJoinedByString:@""];
						SEL selector = NSSelectorFromString(selectorName);
						if (existing != nil && [[existing class] respondsToSelector:selector])
						{
							filterClass = [existing class];
							filterSelector = selector;
						}
						break;
					}
				}
			}
			if (filterClass == nil)
				return false;

			id filter = ((id (*)(id, SEL, id))objc_msgSend)(filterClass, filterSelector, @"colorMatrix");
			if (filter == nil)
				return false;

			float values[20];
			for (int i = 0; i < 20; i++)
				values[i] = [m[i] floatValue];
			NSValue* matrix = [NSValue valueWithBytes:values objCType:"{CAColorMatrix=ffffffffffffffffffff}"];
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			[filter setValue:matrix forKey:@"inputColorMatrix"];
			NSArray* filters = view.layer.filters != nil ? view.layer.filters : @[];
			view.layer.filters = [filters arrayByAddingObject:filter];
			return true;
		@}

		[Foreign(Language.ObjC)]
		void ClearShadow()
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			view.layer.shadowOpacity = 0;
			view.layer.filters = nil;
			view.layer.mask = nil;
			for (CALayer* sublayer in [view.layer.sublayers copy])
			{
				if ([sublayer.name isEqualToString:@"fuseMaskOverlay"])
					[sublayer removeFromSuperlayer];
			}
		@}

		[Foreign(Language.ObjC)]
		void SetShadowImpl(float r, float g, float b, float a, float offsetX, float offsetY, float radius)
		@{
			UIView* view = (UIView*)@{ViewHandle:of(_this).NativeHandle:get()};
			CGColorRef color = CGColorCreateSRGB(r, g, b, 1.0);
			view.layer.shadowColor = color;
			CGColorRelease(color);
			view.layer.shadowOpacity = a;
			view.layer.shadowOffset = CGSizeMake(offsetX, offsetY);
			view.layer.shadowRadius = radius;
		@}

		[Foreign(Language.ObjC)]
		public void SetOpacity(float value)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[view setAlpha: (CGFloat)value];
		@}

		public void SetHitTestEnabled(bool value)
		{
			HitTestEnabled = value;
			SetEnabledImpl(HitTestEnabled && IsEnabled);
		}

		public void SetEnabled(bool value)
		{
			IsEnabled = value;
			SetEnabledImpl(HitTestEnabled && IsEnabled);
		}

		[Foreign(Language.ObjC)]
		void SetEnabledImpl(bool value)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[view setUserInteractionEnabled:value];
		@}

		[Foreign(Language.ObjC)]
		public void SetIsVisible(bool isVisible)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[view setHidden: !isVisible];
		@}

		[Foreign(Language.ObjC)]
		public string Format()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return [view description];
		@}

		[Foreign(Language.ObjC)]
		public bool IsUIControl()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return [view isKindOfClass:[UIControl class]];
		@}

		[Foreign(Language.ObjC)]
		public void InsertChild(ViewHandle childHandle)
		@{
			UIView* parent = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			UIView* child = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			[parent addSubview:child];
		@}

		[Foreign(Language.ObjC)]
		public void InsertChild(ViewHandle childHandle, int index)
		@{
			UIView* parent = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			UIView* child = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			[parent insertSubview:child atIndex:index];
		@}

		[Foreign(Language.ObjC)]
		public void RemoveChild(ViewHandle childHandle)
		@{
			UIView* child = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			[child removeFromSuperview];
		@}

		[Foreign(Language.ObjC)]
		public int IndexOfChild(ViewHandle childHandle)
		@{
			UIView* parent = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			UIView* child = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			NSUInteger index = [[parent subviews] indexOfObject:child];
			return index == NSNotFound ? -1 : (int)index;
		@}

		public int ChildCount
		{
			get { return GetChildCount(); }
		}

		[Foreign(Language.ObjC)]
		int GetChildCount()
		@{
			UIView* parent = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return (int)[[parent subviews] count];
		@}

		[Foreign(Language.ObjC)]
		public void BringToFront()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			auto parent = [view superview];
			if (parent != NULL)
				[parent bringSubviewToFront:view];
		@}

		[Foreign(Language.ObjC)]
		public void SendToBack()
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			auto parent = [view superview];
			if (parent != NULL)
				[parent sendSubviewToBack:view];
		@}

		public virtual void Invalidate()
		{
			InvalidateNative();
		}

		[Foreign(Language.ObjC)]
		protected void InvalidateNative()
		@{
			if (@{Fuse.Controls.Native.ViewHandle:of(_this).NeedsInvalidation})
			{
				UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
				[view setNeedsDisplay];
			}
		@}

		public void SetBackgroundColor(float4 c)
		{
			ClearBackgroundGradient(NativeHandle);
			SetBackground(NativeHandle, c.X, c.Y, c.Z, c.W);
		}

		[Foreign(Language.ObjC)]
		static void SetBackground(ObjC.Object handle, float r, float g, float b, float a)
		@{
			UIView* view = (UIView*)handle;
			[view setBackgroundColor:[UIColor colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a]];
		@}

		[Foreign(Language.ObjC)]
		static void ClearBackgroundGradient(ObjC.Object handle)
		@{
			UIView* view = (UIView*)handle;
			for (CALayer* layer in [view.layer.sublayers copy])
				if ([layer.name isEqualToString:@"fuseBackground"])
					[layer removeFromSuperlayer];
		@}

		public void SetBackgroundGradient(int kind, float[] colors, float[] offsets, float a, float b, float c, float d, float width, float height, float density)
		{
			SetBackgroundGradientImpl(NativeHandle, kind, colors, offsets, offsets.Length, a, b, c, d, width, height);
		}

		[Foreign(Language.ObjC)]
		static void SetBackgroundGradientImpl(ObjC.Object handle, int kind, float[] colors, float[] offsets, int count, float a, float b, float c, float d, float width, float height)
		@{
			UIView* view = (UIView*)handle;
			[view setBackgroundColor:[UIColor clearColor]];
			CAGradientLayer* layer = nil;
			for (CALayer* existing in view.layer.sublayers)
				if ([existing.name isEqualToString:@"fuseBackground"])
					layer = (CAGradientLayer*)existing;
			if (layer == nil)
			{
				layer = [CAGradientLayer layer];
				layer.name = @"fuseBackground";
				[view.layer insertSublayer:layer atIndex:0];
			}

			[CATransaction begin];
			[CATransaction setDisableActions:YES];
			layer.frame = CGRectMake(0, 0, width, height);
			NSMutableArray* cgColors = [NSMutableArray arrayWithCapacity:count];
			NSMutableArray* locations = [NSMutableArray arrayWithCapacity:count];
			for (int i = 0; i < count; i++)
			{
				UIColor* color = [UIColor colorWithRed:[colors[i * 4] floatValue] green:[colors[i * 4 + 1] floatValue] blue:[colors[i * 4 + 2] floatValue] alpha:[colors[i * 4 + 3] floatValue]];
				[cgColors addObject:(id)color.CGColor];
				[locations addObject:[NSNumber numberWithFloat:[offsets[i] floatValue]]];
			}
			layer.colors = cgColors;
			layer.locations = locations;
			if (kind == 1)
			{
				layer.type = kCAGradientLayerAxial;
				layer.startPoint = CGPointMake(a / width, b / height);
				layer.endPoint = CGPointMake(c / width, d / height);
			}
			else if (kind == 2)
			{
				layer.type = kCAGradientLayerRadial;
				layer.startPoint = CGPointMake(a / width, b / height);
				layer.endPoint = CGPointMake((a + c) / width, (b + c) / height);
			}
			else
			{
				layer.type = kCAGradientLayerConic;
				layer.startPoint = CGPointMake(a / width, b / height);
				layer.endPoint = CGPointMake(a / width + cos(c) * 0.5, b / height + sin(c) * 0.5);
			}
			[CATransaction commit];
		@}

		public void UpdateViewRect(float4x4 transform, float2 size, float density)
		{
			SetTransform(transform);
			SetSize(size);
		}

		public void SetSize(float2 size)
		{
			SetSize(size.X, size.Y);
			Size = size;
		}

		internal void SetSizeAndVisualBounds(float2 size, VisualBounds bounds)
		{
			var r = bounds.FlatRect;
			SetSizeAndBounds(size.X, size.Y, r.Position.X, r.Position.Y, r.Width, r.Height);
			Size = size;
		}

		[Foreign(Language.ObjC)]
		void SetSizeAndBounds(float w, float h, float bx, float by, float bw, float bh)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			auto t = [[view layer] transform];
			[[view layer] setTransform:CATransform3DIdentity];
			[view setCenter: CGPointZero];
			[view setFrame: { { 0.0f, 0.0f }, { w, h } } ];
			if (view.layer.mask != nil)
			{
				view.layer.mask.frame = view.bounds;
				for (CALayer* sublayer in view.layer.sublayers)
				{
					if ([sublayer.name isEqualToString:@"fuseMaskOverlay"])
						sublayer.frame = view.bounds;
				}
			}

			if ([[view superview] isKindOfClass:[UIScrollView class]])
			{
				auto sv = (UIScrollView*)[view superview];
				[sv setContentSize: CGSizeMake(w, h)];
			}

			if ([view isKindOfClass:[CanvasViewGroup class]])
			{
				CanvasViewGroup* cvg = (CanvasViewGroup*)view;
				[cvg setRenderBounds: CGRectMake(bx, by, bw, bh)];
			}

			[[view layer] setTransform:t];
		@}

		[Foreign(Language.ObjC)]
		void SetSize(float w, float h)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			auto t = [[view layer] transform];
			[[view layer] setTransform:CATransform3DIdentity];
			[view setCenter: CGPointZero];
			[view setFrame: { { 0.0f, 0.0f }, { w, h } } ];
			if (view.layer.mask != nil)
			{
				view.layer.mask.frame = view.bounds;
				for (CALayer* sublayer in view.layer.sublayers)
				{
					if ([sublayer.name isEqualToString:@"fuseMaskOverlay"])
						sublayer.frame = view.bounds;
				}
			}

			if ([[view superview] isKindOfClass:[UIScrollView class]])
			{
				auto sv = (UIScrollView*)[view superview];
				[sv setContentSize: CGSizeMake(w, h)];
			}

			[[view layer] setTransform:t];
		@}

		public void SetTransform(float4x4 t)
		{
			SetTransform(
				t.M11, t.M12, t.M13, t.M14,
				t.M21, t.M22, t.M23, t.M24,
				t.M31, t.M32, t.M33, t.M34,
				t.M41, t.M42, t.M43, t.M44);
			Position = float2(t.M41, t.M42);
		}

		[Foreign(Language.ObjC)]
		void SetTransform(
			float m11, float m12, float m13, float m14,
			float m21, float m22, float m23, float m24,
			float m31, float m32, float m33, float m34,
			float m41, float m42, float m43, float m44)
		@{
			CATransform3D transform = {
				m11, m12, m13, m14,
				m21, m22, m23, m24,
				m31, m32, m33, m34,
				m41, m42, m43, m44
			};
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			[[view layer] setTransform:transform];
		@}

		public float2 Measure(LayoutParams lp, float density)
		{
			var fillSize = lp.Size;
			if (!lp.HasX)
				fillSize.X = lp.HasMaxX ? lp.MaxX : 1e6f;
			if (!lp.HasY)
				fillSize.Y = lp.HasMaxY ? lp.MaxY : 1e6f;

			var maxSize = iOSDevice.CompensateForOrientation(fillSize);

			float resW;
			float resH;
			SizeThatFits(maxSize.X, maxSize.Y, out resW, out resH);
			var result = float2(resW, resH);

			return iOSDevice.CompensateForOrientation(result);
		}

		[Foreign(Language.ObjC)]
		void SizeThatFits(float w, float h, out float resW, out float resH)
		@{
			UIView* view = (UIView*)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			CGSize size = { w, h };
			CGSize result = [view sizeThatFits:size];
			*resW = (float)result.width;
			*resH = (float)result.height;
		@}
	}

	extern(iOS) internal static class ViewFactory
	{
		public static ViewHandle InstantiateViewGroup()
		{
			return new ViewHandle(InstantiateViewGroupImpl(), false);
		}

		[Foreign(Language.ObjC)]
		static ObjC.Object InstantiateViewGroupImpl()
		@{
			UIControl* control = [[UIControl alloc] init];
			[control setOpaque:false];
			[control setMultipleTouchEnabled:true];
			return control;
		@}
	}
}