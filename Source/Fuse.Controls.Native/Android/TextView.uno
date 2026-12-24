
using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native.Android
{
	extern(!Android) public class TextView { }
	extern(Android) public class TextView : LeafView, ITextView, ITextStyle
	{
		public TextView(Java.Object handle) : base(handle) { }

		public TextView() : this(Create()) { }

		public string Value
		{
			set { SetText(Handle, value); }
		}

		public int MaxLength
		{
			set
			{
				// TODO: fix the value == 0 crap
				SetMaxLength(Handle, (value == 0) ? int.MaxValue : value);
			}
		}

		int ITextView.MaxLines
		{
			set
			{
				if (value > 0) SetMaxLines(Handle, value);
			}
		}

		public TextWrapping TextWrapping
		{
			set { SetTextWrapping(Handle, value == Fuse.Controls.TextWrapping.Wrap); }
		}

		public float LineSpacing
		{
			set { SetLineSpacing(Handle, value); }
		}

		public float FontSize
		{
			set { SetFontSize(Handle, value); }
		}

		public Font Font
		{
			set
			{
				var typeface = (value != Fuse.Font.PlatformDefault)
					? TypefaceCache.GetTypeface(value)
					: Typeface.Default;
				SetFont(Handle, typeface.Handle);
			}
		}

		public TextAlignment TextAlignment
		{
			set
			{
				switch (value)
				{
					case Fuse.Controls.TextAlignment.Left: SetTextAlignment(Handle, 0x00000003); break;
					case Fuse.Controls.TextAlignment.Center: SetTextAlignment(Handle, 0x00000001); break;
					case Fuse.Controls.TextAlignment.Right: SetTextAlignment(Handle, 0x00000005); break;
				}
			}
		}

		float4 _baseColor = float4(0, 0, 0, 1);

		public float4 TextColor
		{
			set
			{
				_baseColor = value;
				SetTextColor(Handle, (int)Color.ToArgb(value));
			}
		}

		TextTruncation ITextView.TextTruncation
		{
			set
			{
				if (value == TextTruncation.Standard)
					SetTextTruncation(Handle);
			}
		}

		[Foreign(Language.Java)]
		static Java.Object Create()
		@{
			return new com.fuse.android.views.StrokedTextView(com.fuse.Activity.getRootActivity());
		@}

		void ITextStyle.SetStroke(float4 color, float width, float pixelsPerPoint)
		{
			SetStroke(Handle, (int)Color.ToArgb(color), width * pixelsPerPoint);
		}

		void ITextStyle.SetFill(Fuse.Drawing.Brush brush, float2 size, float pixelsPerPoint)
		{
			if (brush == null)
			{
				SetFillShader(Handle, 0, null, null, 0, 0, 0, 0, 0);
				SetTextColor(Handle, (int)Color.ToArgb(_baseColor));
				return;
			}

			var mesh = brush as Fuse.Drawing.MeshGradient;
			if (mesh != null)
			{
				var meshPixels = size * pixelsPerPoint;
				SetFillMesh(Handle, mesh.BakeArgb(Fuse.Drawing.MeshGradient.NativeBakedSize), Fuse.Drawing.MeshGradient.NativeBakedSize, meshPixels.X, meshPixels.Y);
				return;
			}

			var gradient = brush as Fuse.Drawing.GradientBrush;
			if (gradient == null)
			{
				var solid = brush as Fuse.Drawing.ISolidColor;
				SetFillShader(Handle, 0, null, null, 0, 0, 0, 0, 0);
				if (solid != null)
					SetTextColor(Handle, (int)Color.ToArgb(solid.Color));
				else
				{
					SetTextColor(Handle, (int)Color.ToArgb(_baseColor));
					Fuse.Diagnostics.UserError( "Text can only be filled with a color or a gradient", brush );
				}
				return;
			}

			var stops = gradient.SortedStops;
			if (stops.Length < 2)
			{
				SetFillShader(Handle, 0, null, null, 0, 0, 0, 0, 0);
				SetTextColor(Handle, (int)Color.ToArgb(stops.Length == 1 ? stops[0].Color : _baseColor));
				return;
			}

			var colors = new int[stops.Length];
			var offsets = new float[stops.Length];
			for (int i = 0; i < stops.Length; ++i)
			{
				colors[i] = (int)Color.ToArgb(stops[i].Color);
				offsets[i] = Math.Clamp(stops[i].Offset, 0.0f, 1.0f);
			}

			var linear = brush as Fuse.Drawing.LinearGradient;
			var radial = brush as Fuse.Drawing.RadialGradient;
			var angular = brush as Fuse.Drawing.AngularGradient;
			if (linear != null)
			{
				var ends = linear.GetEffectiveEndPoints(size) * pixelsPerPoint;
				SetFillShader(Handle, 1, colors, offsets, ends[0], ends[1], ends[2], ends[3], 0);
			}
			else if (radial != null)
			{
				var center = radial.GetEffectiveCenter(size) * pixelsPerPoint;
				var endRadius = radial.GetEffectiveEndRadius(size) * pixelsPerPoint;
				var startRadius = radial.GetEffectiveStartRadius(size) * pixelsPerPoint;
				var focus = radial.GetEffectiveFocus(size) * pixelsPerPoint;
				var focal = radial.HasFocalPoint && SdkInt() >= 34;
				if (startRadius > 0 && endRadius > startRadius && !focal)
				{
					var ratio = startRadius / endRadius;
					var ringColors = new int[stops.Length + 1];
					var ringOffsets = new float[stops.Length + 1];
					ringColors[0] = colors[0];
					for (int i = 0; i < stops.Length; ++i)
					{
						ringColors[i + 1] = colors[i];
						ringOffsets[i + 1] = ratio + offsets[i] * (1 - ratio);
					}
					colors = ringColors;
					offsets = ringOffsets;
				}
				if (focal)
					SetFocalFillShader(Handle, colors, offsets, focus.X, focus.Y, startRadius, center.X, center.Y, endRadius);
				else
					SetFillShader(Handle, 2, colors, offsets, center.X, center.Y, endRadius, 0, 0);
			}
			else if (angular != null)
			{
				var center = angular.GetEffectiveCenter(size) * pixelsPerPoint;
				SetFillShader(Handle, 3, colors, offsets, center.X, center.Y, 0, 0,
					Math.RadiansToDegrees(angular.StartAngle));
			}
		}


		[Foreign(Language.Java)]
		static void SetStroke(Java.Object handle, int color, float widthInPixels)
		@{
			if (handle instanceof com.fuse.android.views.StrokedTextView)
				((com.fuse.android.views.StrokedTextView)handle).setStroke(color, widthInPixels);
		@}

		[Foreign(Language.Java)]
		static void SetFillMesh(Java.Object handle, int[] argb, int meshSize, float width, float height)
		@{
			android.graphics.Bitmap bitmap = android.graphics.Bitmap.createBitmap(argb.copyArray(), meshSize, meshSize, android.graphics.Bitmap.Config.ARGB_8888);
			android.graphics.BitmapShader shader = new android.graphics.BitmapShader(bitmap, android.graphics.Shader.TileMode.CLAMP, android.graphics.Shader.TileMode.CLAMP);
			android.graphics.Matrix matrix = new android.graphics.Matrix();
			matrix.setScale(Math.max(width, 1) / meshSize, Math.max(height, 1) / meshSize);
			shader.setLocalMatrix(matrix);
			if (handle instanceof com.fuse.android.views.StrokedTextView)
			{
				((android.widget.TextView)handle).getPaint().setFilterBitmap(true);
				((com.fuse.android.views.StrokedTextView)handle).setFillShader(shader);
			}
		@}

		[Foreign(Language.Java)]
		static int SdkInt()
		@{
			return android.os.Build.VERSION.SDK_INT;
		@}

		[Foreign(Language.Java)]
		static void SetFocalFillShader(Java.Object handle, int[] colors, float[] stops,
			float focusX, float focusY, float startRadius, float centerX, float centerY, float radius)
		@{
			int[] source = colors.copyArray();
			long[] packed = new long[source.length];
			for (int i = 0; i < packed.length; i++)
				packed[i] = android.graphics.Color.pack(source[i]);
			android.graphics.Shader shader = new android.graphics.RadialGradient(focusX, focusY, startRadius, centerX, centerY, Math.max(radius, 0.0001f), packed, stops.copyArray(), android.graphics.Shader.TileMode.CLAMP);
			if (handle instanceof com.fuse.android.views.StrokedTextView)
				((com.fuse.android.views.StrokedTextView)handle).setFillShader(shader);
		@}

		[Foreign(Language.Java)]
		static void SetFillShader(Java.Object handle, int kind, int[] colors, float[] stops,
			float a, float b, float c, float d, float startDegrees)
		@{
			android.graphics.Shader shader = null;
			if (kind == 1)
				shader = new android.graphics.LinearGradient(a, b, c, d, colors.copyArray(), stops.copyArray(), android.graphics.Shader.TileMode.CLAMP);
			else if (kind == 2)
				shader = new android.graphics.RadialGradient(a, b, Math.max(c, 0.0001f), colors.copyArray(), stops.copyArray(), android.graphics.Shader.TileMode.CLAMP);
			else if (kind == 3)
			{
				android.graphics.SweepGradient sweep = new android.graphics.SweepGradient(a, b, colors.copyArray(), stops.copyArray());
				android.graphics.Matrix matrix = new android.graphics.Matrix();
				matrix.setRotate(startDegrees, a, b);
				sweep.setLocalMatrix(matrix);
				shader = sweep;
			}
			if (handle instanceof com.fuse.android.views.StrokedTextView)
				((com.fuse.android.views.StrokedTextView)handle).setFillShader(shader);
		@}

		[Foreign(Language.Java)]
		static void SetText(Java.Object handle, string text)
		@{
			((android.widget.TextView)handle).setText(text);
			if (handle instanceof android.widget.EditText) {
				((android.widget.EditText)handle).setSelection(text.length());
			}
		@}

		[Foreign(Language.Java)]
		static void SetTextWrapping(Java.Object handle, bool wrap)
		@{
			android.widget.TextView tv = (android.widget.TextView)handle;
			tv.setHorizontallyScrolling( (wrap) ? false : true );
			tv.setSingleLine( (wrap) ? false : true );
		@}

		[Foreign(Language.Java)]
		static void SetTextTruncation(Java.Object handle)
		@{
			android.widget.TextView tv = (android.widget.TextView)handle;
			tv.setEllipsize(android.text.TextUtils.TruncateAt.END);
			tv.setHorizontallyScrolling(false);
			tv.setSingleLine();
		@}

		[Foreign(Language.Java)]
		static void SetLineSpacing(Java.Object handle, float spacing)
		@{
			android.widget.TextView tv = (android.widget.TextView)handle;
			float pixels = android.util.TypedValue.applyDimension(android.util.TypedValue.COMPLEX_UNIT_DIP,
				spacing, tv.getResources().getDisplayMetrics());
			tv.setLineSpacing(pixels, 1.0f);
		@}

		[Foreign(Language.Java)]
		static void SetMaxLines(Java.Object handle, int line)
		@{
			android.widget.TextView tv = (android.widget.TextView)handle;
			tv.setEllipsize(android.text.TextUtils.TruncateAt.END);
			tv.setHorizontallyScrolling(false);
			tv.setMaxLines(line);
		@}

		[Foreign(Language.Java)]
		static void SetFontSize(Java.Object handle, float size)
		@{
			((android.widget.TextView)handle).setTextSize(android.util.TypedValue.COMPLEX_UNIT_DIP, size);
		@}

		[Foreign(Language.Java)]
		static void SetFont(Java.Object handle, Java.Object fontHandle)
		@{
			((android.widget.TextView)handle).setTypeface(((android.graphics.Typeface)fontHandle));
		@}

		[Foreign(Language.Java)]
		static void SetTextAlignment(Java.Object handle, int alignment)
		@{
			((android.widget.TextView)handle).setTextAlignment(android.view.View.TEXT_ALIGNMENT_GRAVITY);
			((android.widget.TextView)handle).setGravity(alignment);
		@}

		[Foreign(Language.Java)]
		static void SetTextColor(Java.Object handle, int color)
		@{
			((android.widget.TextView)handle).setTextColor(color);
		@}

		[Foreign(Language.Java)]
		static void SetMaxLength(Java.Object handle, int maxLength)
		@{
			android.widget.TextView t = (android.widget.TextView)handle;
			android.text.InputFilter[] filters = new android.text.InputFilter[1];
			filters[0] = new android.text.InputFilter.LengthFilter(maxLength);
			t.setFilters(filters);
		@}

	}
}
