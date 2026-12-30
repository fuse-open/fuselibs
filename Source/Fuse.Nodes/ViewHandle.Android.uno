using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Uno.UX;
using Uno.IO;

namespace Fuse.Controls.Native
{

	extern(!Android && !iOS)
	public class ViewHandle { }

	[ForeignInclude(Language.Java, "android.view.View", "com.fuse.android.views.TextInnerShadow", "com.fuse.android.views.ViewGroup")]
	extern(Android)
	public class ViewHandle : IDisposable, INativeEffectTarget
	{
		public enum Invalidation
		{
			None,
			OnInvalidateVisual,
		}

		public readonly Java.Object NativeHandle;

		int2 _size = int2(0);
		internal int2 Size
		{
			get { return _size;}
			set
			{
				if (_size != value)
				{
					_size = value;
					OnSizeChanged();
				}
			}
		}

		internal readonly bool NeedsInvalidation;
		internal readonly bool IsLeafView;
		internal readonly bool HandlesInput;

		public ViewHandle(Java.Object nativeHandle) : this(nativeHandle, false, false) { }

		public ViewHandle(Java.Object nativeHandle, bool isLeafView) : this(nativeHandle, isLeafView, false) { }

		public ViewHandle(Java.Object nativeHandle, bool isLeafView, bool handlesInput) : this(nativeHandle, isLeafView, handlesInput, Invalidation.None) { }

		public ViewHandle(Java.Object nativeHandle, bool isLeafView, bool handlesInput, Invalidation invalidation)
		{
			NativeHandle = nativeHandle;
			IsLeafView = isLeafView;
			HandlesInput = handlesInput;
			NeedsInvalidation = invalidation == Invalidation.OnInvalidateVisual;
		}

		public virtual void Dispose() {}

		public override string ToString()
		{
			return "Fuse.Controls.Native.ViewHandle(" + Format() + ")";
		}

		internal protected virtual void OnSizeChanged() {}

		[Foreign(Language.Java)]
		public void SetClipToBounds(bool clipToBounds)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			if (view instanceof android.view.ViewGroup)
			{
				// ClipToBounds clips everything in the element to the element's bounds, as iOS's
				// clipsToBounds does. Android's clipChildren clips each child to the child's own
				// bounds instead, which cut off what reaches outside a child, e.g. a button that
				// hangs over its panel's edge. Clipping to the outline is Android's equivalent.
				android.view.ViewGroup viewGroup = (android.view.ViewGroup)view;
				viewGroup.setClipChildren(false);
				viewGroup.setClipToPadding(false);
				if (clipToBounds)
				{
					view.setOutlineProvider(android.view.ViewOutlineProvider.BOUNDS);
					view.setClipToOutline(true);
				}
				else if (view.getClipToOutline())
				{
					view.setClipToOutline(false);
					view.setOutlineProvider(android.view.ViewOutlineProvider.BACKGROUND);
				}
			}
		@}

		public void ResetState()
		{
			ResetLayoutParams();
			SetOpacity(1.0f);
			SetEnabled(true);
			SetIsVisible(true);
			SetBackgroundColor(0);
			UpdateTransform(1.0f, 1.0f, 0.0f, 0.0f, 0.0f);
		}

		[Foreign(Language.Java)]
		public static void CopyState(ViewHandle sourceHandle, ViewHandle destHandle)
		@{
			android.view.View source = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(sourceHandle).NativeHandle:get()};
			android.view.View dest = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(destHandle).NativeHandle:get()};
			dest.setVisibility(source.getVisibility());
			dest.setEnabled(source.isEnabled());
			dest.setAlpha(source.getAlpha());
			dest.setBackgroundDrawable(source.getBackground());
			dest.setLayoutParams(source.getLayoutParams());
			dest.setPivotX(0);
			dest.setPivotY(0);
			dest.setScaleX(source.getScaleX());
			dest.setScaleY(source.getScaleY());
			dest.setRotation(source.getRotation());
			dest.setRotationX(source.getRotationX());
			dest.setRotationY(source.getRotationY());
		@}

		[Foreign(Language.Java)]
		public void ResetLayoutParams()
		@{
			((android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()}).setLayoutParams(new android.widget.FrameLayout.LayoutParams(android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.MATCH_PARENT));
		@}

		[Foreign(Language.Java)]
		public void SetBackgroundColor(int color)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			view.setBackgroundColor(color);
		@}

		public void SetBackgroundGradient(int kind, float[] colors, float[] offsets, float a, float b, float c, float d, float width, float height, float density)
		{
			SetBackgroundGradientImpl(kind, colors, offsets, a, b, c, d, density);
		}

		[Foreign(Language.Java)]
		void SetBackgroundGradientImpl(int kind, float[] colorsArray, float[] offsetsArray, float a, float b, float c, float d, float density)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			float[] components = colorsArray.copyArray();
			float[] offsets = offsetsArray.copyArray();
			int[] colors = new int[offsets.length];
			for (int i = 0; i < colors.length; i++)
				colors[i] = android.graphics.Color.argb(
					Math.round(components[i * 4 + 3] * 255f), Math.round(components[i * 4] * 255f),
					Math.round(components[i * 4 + 1] * 255f), Math.round(components[i * 4 + 2] * 255f));
			android.graphics.Shader shader;
			if (kind == 1)
				shader = new android.graphics.LinearGradient(a * density, b * density, c * density, d * density, colors, offsets, android.graphics.Shader.TileMode.CLAMP);
			else if (kind == 2)
				shader = new android.graphics.RadialGradient(a * density, b * density, Math.max(c * density, 0.0001f), colors, offsets, android.graphics.Shader.TileMode.CLAMP);
			else {
				android.graphics.SweepGradient sweep = new android.graphics.SweepGradient(a * density, b * density, colors, offsets);
				android.graphics.Matrix matrix = new android.graphics.Matrix();
				matrix.setRotate((float)Math.toDegrees(c), a * density, b * density);
				sweep.setLocalMatrix(matrix);
				shader = sweep;
			}
			android.graphics.drawable.ShapeDrawable drawable = new android.graphics.drawable.ShapeDrawable(new android.graphics.drawable.shapes.RectShape());
			drawable.getPaint().setShader(shader);
			view.setBackground(drawable);
		@}

		public void ClearEffects()
		{
			_backdropBackground = null;
			ClearBackdrop();
			_blurSigma = 0;
			_halftone = null;
			if (_colorMatrix != null)
			{
				_colorMatrix = null;
				ClearColorMatrix();
			}
			if (_blend != 0)
			{
				_blend = 0;
				SetBlendImpl(0);
			}
			ClearShadow();
			ClearInnerShadow();
		}

		public bool SetShadow(float4 color, float2 offset, float radius, float spread)
		{
			var argb = ((int)(color.W * 255.0f + 0.5f) << 24)
				| ((int)(color.X * 255.0f + 0.5f) << 16)
				| ((int)(color.Y * 255.0f + 0.5f) << 8)
				| (int)(color.Z * 255.0f + 0.5f);
			var spreadFactor = 1.0f / Math.Max(1.0f - spread, 1e-4f);
			return SetShadowImpl(argb, offset.X, offset.Y, radius / 2.0f, spreadFactor * spreadFactor);
		}

		public bool SetInnerShadow(float4 color, float2 offset, float radius, float4 cornerRadius, float[] outline)
		{
			var argb = ((int)(color.W * 255.0f + 0.5f) << 24)
				| ((int)(color.X * 255.0f + 0.5f) << 16)
				| ((int)(color.Y * 255.0f + 0.5f) << 8)
				| (int)(color.Z * 255.0f + 0.5f);
			var corners = new float[] {
				cornerRadius.X, cornerRadius.X, cornerRadius.Y, cornerRadius.Y,
				cornerRadius.Z, cornerRadius.Z, cornerRadius.W, cornerRadius.W };
			return SetInnerShadowImpl(argb, offset.X, offset.Y, radius / 2.0f, corners, outline);
		}

		[Foreign(Language.Java)]
		bool SetInnerShadowImpl(int color, float dx, float dy, float sigma, float[] corners, float[] outline)
		@{
			return ViewGroup.setInnerShadow((View)@{ViewHandle:of(_this).NativeHandle:get()}, color, dx, dy, sigma, corners.copyArray(), outline == null ? null : outline.copyArray());
		@}

		[Foreign(Language.Java)]
		void ClearInnerShadow()
		@{
			ViewGroup.clearInnerShadow((View)@{ViewHandle:of(_this).NativeHandle:get()});
			TextInnerShadow.clear((View)@{ViewHandle:of(_this).NativeHandle:get()});
		@}

		public bool SetTextInnerShadow(float4 color, float2 offset, float radius)
		{
			var argb = ((int)(color.W * 255.0f + 0.5f) << 24)
				| ((int)(color.X * 255.0f + 0.5f) << 16)
				| ((int)(color.Y * 255.0f + 0.5f) << 8)
				| (int)(color.Z * 255.0f + 0.5f);
			return SetTextInnerShadowImpl(argb, offset.X, offset.Y, radius / 2.0f);
		}

		[Foreign(Language.Java)]
		bool SetTextInnerShadowImpl(int color, float dx, float dy, float sigma)
		@{
			return TextInnerShadow.set((View)@{ViewHandle:of(_this).NativeHandle:get()}, color, dx, dy, sigma);
		@}

		public Func<object, ViewHandle> ResolveView;

		float _backdropRadius;
		float4 _backdropCorners;
		bool _backdropCircle;
		object _backdropBackground;
		bool _backdropRetryPending;

		public bool SetBackdropBlur(float radius, float4 cornerRadius, bool circle, object background)
		{
			if (ResolveView == null)
				return false;
			_backdropRadius = radius;
			_backdropCorners = cornerRadius;
			_backdropCircle = circle;
			_backdropBackground = background;
			if (!ApplyBackdrop() && !_backdropRetryPending)
			{
				_backdropRetryPending = true;
				UpdateManager.AddDeferredAction(RetryBackdrop);
			}
			return true;
		}

		void RetryBackdrop()
		{
			_backdropRetryPending = false;
			if (_backdropBackground != null)
				ApplyBackdrop();
		}

		bool ApplyBackdrop()
		{
			var backgroundHandle = ResolveView(_backdropBackground);
			if (backgroundHandle == null)
				return false;
			return SetBackdropBlurImpl(backgroundHandle.NativeHandle, _backdropRadius, _backdropCorners.X, _backdropCorners.Y, _backdropCorners.Z, _backdropCorners.W, _backdropCircle);
		}

		[Foreign(Language.Java)]
		bool SetBackdropBlurImpl(Java.Object background, float sigma, float topLeft, float topRight, float bottomRight, float bottomLeft, bool circle)
		@{
			return ViewGroup.setBackdrop((View)@{ViewHandle:of(_this).NativeHandle:get()}, (View)background, sigma, new float[] { topLeft, topLeft, topRight, topRight, bottomRight, bottomRight, bottomLeft, bottomLeft }, circle);
		@}

		[Foreign(Language.Java)]
		void ClearBackdrop()
		@{
			ViewGroup.clearBackdrop((View)@{ViewHandle:of(_this).NativeHandle:get()});
		@}

		float _blurSigma;
		float[] _halftone;

		public bool SetBlur(float sigma)
		{
			_blurSigma = sigma;
			return (ApplyRenderEffects() & 1) != 0;
		}

		public bool SetHalftone(float spacing, float intensity, float smoothness, float dotTint, float paperTint)
		{
			_halftone = new float[] { spacing, intensity, smoothness, dotTint, paperTint };
			return (ApplyRenderEffects() & 2) != 0;
		}

		int ApplyRenderEffects()
		{
			return ApplyRenderEffectsImpl(_blurSigma, _halftone);
		}

		float[] _colorMatrix;

		public bool SetColorMatrix(float[] matrix)
		{
			_colorMatrix = _colorMatrix == null ? matrix : NativeColorMatrix.Concat(_colorMatrix, matrix);
			SetColorMatrixImpl(_colorMatrix);
			return true;
		}

		int _blend;

		public bool SetClipPath(float[] outline, float width, float height, float pixelsPerPoint, bool evenOdd)
		{
			return SetClipPathImpl(outline, width, height, pixelsPerPoint, evenOdd);
		}

		[Foreign(Language.Java)]
		bool SetClipPathImpl(float[] outline, float width, float height, float pixelsPerPoint, bool evenOdd)
		@{
			return ViewGroup.setClipPath((View)@{ViewHandle:of(_this).NativeHandle:get()}, outline.copyArray(), width, height, pixelsPerPoint, evenOdd);
		@}

		public bool SetBlend(int mode)
		{
			if (!SetBlendImpl(mode))
				return false;
			_blend = mode;
			return true;
		}

		[Foreign(Language.Java)]
		bool SetBlendImpl(int mode)
		@{
			return ViewGroup.setBlend((View)@{ViewHandle:of(_this).NativeHandle:get()}, mode);
		@}

		[Foreign(Language.Java)]
		void SetColorMatrixImpl(float[] matrix)
		@{
			ViewGroup.setColorMatrix((View)@{ViewHandle:of(_this).NativeHandle:get()}, matrix.copyArray());
		@}

		[Foreign(Language.Java)]
		void ClearColorMatrix()
		@{
			ViewGroup.clearColorMatrix((View)@{ViewHandle:of(_this).NativeHandle:get()});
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

		[Foreign(Language.Java)]
		bool SetMaskImpl(string path, int mode)
		@{
			return ViewGroup.setMask((View)@{ViewHandle:of(_this).NativeHandle:get()}, path, mode);
		@}

		[Foreign(Language.Java)]
		int ApplyRenderEffectsImpl(float blurSigma, float[] halftone)
		@{
			return ViewGroup.setRenderEffects((View)@{ViewHandle:of(_this).NativeHandle:get()}, blurSigma, halftone == null ? null : halftone.copyArray());
		@}

		[Foreign(Language.Java)]
		bool SetShadowImpl(int color, float dx, float dy, float sigma, float spreadScale)
		@{
			return ViewGroup.setShadow((View)@{ViewHandle:of(_this).NativeHandle:get()}, color, dx, dy, sigma, spreadScale);
		@}

		[Foreign(Language.Java)]
		void ClearShadow()
		@{
			ViewGroup.clearShadow((View)@{ViewHandle:of(_this).NativeHandle:get()});
			ViewGroup.clearMask((View)@{ViewHandle:of(_this).NativeHandle:get()});
			ViewGroup.clearBlur((View)@{ViewHandle:of(_this).NativeHandle:get()});
		@}

		[Foreign(Language.Java)]
		public void SetOpacity(float value)
		@{
			((android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()}).setAlpha(value);
		@}

		[Foreign(Language.Java)]
		public void SetEnabled(bool value)
		@{
			((android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()}).setEnabled(value);
		@}

		[Foreign(Language.Java)]
		public void SetIsVisible(bool isVisible)
		@{
			android.view.View handle = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			handle.setVisibility( (isVisible) ? android.view.View.VISIBLE : android.view.View.INVISIBLE );
		@}

		[Foreign(Language.Java)]
		void InvalidateImpl()
		@{
			android.view.View handle = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			handle.invalidate();
		@}

		public void Invalidate()
		{
			if (NeedsInvalidation)
				InvalidateImpl();
		}

		[Foreign(Language.Java)]
		public string Format()
		@{
			java.lang.Object handle = @{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return handle.toString();
		@}

		public void UpdateViewRect(float4x4 transform, float2 size, float density)
		{
			float3 scale;
			float4 rotation;
			float3 translation;

			Matrix.Decompose(transform, out scale, out rotation, out translation);

			var r = Quaternion.ToEulerAngleDegrees(rotation).XYZ;

			var actualPosition = (int2)Math.Floor(translation.XY * density + 0.5f);
			var actualSize = Size = (int2)Math.Floor(size * density + 0.5f);

			UpdateTransform(scale.X, scale.Y, r.Z, r.X, r.Y);
			UpdateViewRect(actualPosition.X, actualPosition.Y, actualSize.X, actualSize.Y);
		}

		[Foreign(Language.Java)]
		public bool IsViewGroup()
		@{
			java.lang.Object handle = @{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return handle instanceof com.fuse.android.views.ViewGroup ||
				handle instanceof com.fuse.android.views.FuseScrollView;
		@}

		[Foreign(Language.Java)]
		public void SetHitTestEnabled(bool enabled)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			if (view instanceof com.fuse.android.views.ViewGroup) {
				com.fuse.android.views.ViewGroup viewgroup = (com.fuse.android.views.ViewGroup)view;
				viewgroup.HitTestEnabled = enabled;
			}
		@}

		[Foreign(Language.Java)]
		public void InsertChild(ViewHandle childHandle)
		@{
			android.view.ViewGroup parent = (android.view.ViewGroup)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			android.view.View child = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			parent.addView(child);
		@}

		[Foreign(Language.Java)]
		public void InsertChild(ViewHandle childHandle, int index)
		@{
			android.view.ViewGroup parent = (android.view.ViewGroup)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			android.view.View child = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			parent.addView(child, index);
		@}

		[Foreign(Language.Java)]
		public void RemoveChild(ViewHandle childHandle)
		@{
			android.view.ViewGroup parent = (android.view.ViewGroup)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			android.view.View child = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			parent.removeView(child);
		@}

		[Foreign(Language.Java)]
		public int IndexOfChild(ViewHandle childHandle)
		@{
			android.view.ViewGroup parent = (android.view.ViewGroup)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			android.view.View child = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(childHandle).NativeHandle:get()};
			return parent.indexOfChild(child);
		@}

		public int ChildCount
		{
			get { return GetChildCount(); }
		}

		[Foreign(Language.Java)]
		int GetChildCount()
		@{
			android.view.ViewGroup parent = (android.view.ViewGroup)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			return parent.getChildCount();
		@}

		[Foreign(Language.Java)]
		public void BringToFront()
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			view.bringToFront();
		@}

		public void UpdateViewRect(int x, int y, int w, int h)
		{
			Size = int2(w, h);
			UpdateViewRectImpl(x, y, w, h);
		}

		[Foreign(Language.Java)]
		void UpdateViewRectImpl(int x, int y, int w, int h)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			com.fuse.android.views.ViewGroup.UpdateChildRect(view, x, y, w, h);
		@}

		[Foreign(Language.Java)]
		public void UpdateTransform(
			float scaleX,
			float scaleY,
			float rotation,
			float rotationX,
			float rotationY)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			view.setPivotX(0);
			view.setPivotY(0);
			if (!Float.isNaN(scaleX))
				view.setScaleX(scaleX);
			if (!Float.isNaN(scaleY))
				view.setScaleY(scaleY);
			if (!Float.isNaN(rotation))
				view.setRotation(rotation);
			if (!Float.isNaN(rotationX))
				view.setRotationX(rotationX);
			if (!Float.isNaN(rotationY))
				view.setRotationY(rotationY);
		@}

		[Foreign(Language.Java)]
		public void SetClipBounds(int left, int top, int right, int bottom)
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			view.setClipBounds(new android.graphics.Rect(left, top, right, bottom));
		@}

		[Foreign(Language.Java)]
		public void ClearClipBounds()
		@{
			android.view.View view = (android.view.View)@{Fuse.Controls.Native.ViewHandle:of(_this).NativeHandle:get()};
			view.setClipBounds(null);
		@}

		public virtual float2 Measure(LayoutParams lp, float density)
		{
			var handle = NativeHandle;
			var w = lp.HasX ? lp.X : (lp.HasMaxX ? lp.MaxX : 0.0f);
			var h = lp.HasY ? lp.Y : (lp.HasMaxY ? lp.MaxY : 0.0f);
			Measure(handle, (int)(w * density), (int)(h * density), lp.HasX, lp.HasY, lp.HasMaxX, lp.HasMaxY);
			var res = float2(GetMeasuredWidth(handle) / density, GetMeasuredHeight(handle) / density);
			return res;
		}

		[Foreign(Language.Java)]
		static void Measure(Java.Object handle, int w, int h, bool hasX, bool hasY, bool hasMaxX, bool hasMaxY)
		@{
			int wSpec = hasX ? android.view.View.MeasureSpec.makeMeasureSpec(w, android.view.View.MeasureSpec.EXACTLY) : (hasMaxX ? android.view.View.MeasureSpec.makeMeasureSpec(w, android.view.View.MeasureSpec.AT_MOST) : 0);
			int hSpec = hasY ? android.view.View.MeasureSpec.makeMeasureSpec(h, android.view.View.MeasureSpec.EXACTLY) : (hasMaxY ? android.view.View.MeasureSpec.makeMeasureSpec(h, android.view.View.MeasureSpec.AT_MOST) : 0);
			android.view.View view = (android.view.View)handle;
			view.measure(wSpec, hSpec);
		@}

		[Foreign(Language.Java)]
		static int GetMeasuredWidth(Java.Object handle)
		@{
			return ((android.view.View)handle).getMeasuredWidth();
		@}

		[Foreign(Language.Java)]
		static int GetMeasuredHeight(Java.Object handle)
		@{
			return ((android.view.View)handle).getMeasuredHeight();
		@}
	}

	extern(Android) internal static class ViewFactory
	{
		public static ViewHandle InstantiateViewGroup()
		{
			return new ViewHandle(InstantiateViewGroupImpl(), false);
		}

		[Foreign(Language.Java)]
		static Java.Object InstantiateViewGroupImpl()
		@{
			android.widget.FrameLayout frameLayout = new com.fuse.android.views.ViewGroup(com.fuse.Activity.getRootActivity());
			frameLayout.setFocusable(true);
			frameLayout.setFocusableInTouchMode(true);
			frameLayout.setClipChildren(false);
			frameLayout.setClipToPadding(false);
			frameLayout.setLayoutParams(new android.widget.FrameLayout.LayoutParams(android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.MATCH_PARENT));
			return frameLayout;
		@}
	}
}
