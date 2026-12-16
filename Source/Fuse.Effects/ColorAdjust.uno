using Uno;
using Uno.Graphics;
using Uno.UX;
using Fuse.Controls.Native;
using Fuse.Nodes;
using Fuse.Elements;

namespace Fuse.Effects
{
	/** Adjusts the colours of an @Element: brightness, contrast, saturation, hue, inversion and a tint.
		@examples Docs/ColorAdjust/Examples.md
		@remarks Docs/ColorAdjust/Remarks.md
	*/
	public sealed class ColorAdjust : BasicEffect
	{
		public ColorAdjust() : base(EffectType.Composition)
		{
		}

		float _brightness = 0;
		/** Added to every colour channel. `0` changes nothing, `1` is white and `-1` is black. */
		public float Brightness
		{
			get { return _brightness; }
			set { if (_brightness != value) { _brightness = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		float _contrast = 1;
		/** Scales the colours away from middle grey. `1` changes nothing, `0` is flat grey and values above `1` increase the contrast. */
		public float Contrast
		{
			get { return _contrast; }
			set { if (_contrast != value) { _contrast = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		float _saturation = 1;
		/** `1` changes nothing, `0` is grayscale and values above `1` make the colours more intense. */
		public float Saturation
		{
			get { return _saturation; }
			set { if (_saturation != value) { _saturation = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		float _hue = 0;
		/** Rotates the hue, in degrees. */
		public float Hue
		{
			get { return _hue; }
			set { if (_hue != value) { _hue = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		float _invert = 0;
		/** `1` inverts the colours (the alpha is kept), `0` changes nothing. */
		public float Invert
		{
			get { return _invert; }
			set { if (_invert != value) { _invert = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		float4 _tint = float4(0);
		/** Mixes the colours towards this colour. The alpha of the colour is the amount: a fully opaque tint turns every pixel into that colour and keeps the element's own alpha. */
		public float4 Tint
		{
			get { return _tint; }
			set { if (_tint != value) { _tint = value; _matrixValid = false; OnRenderingChanged(); } }
		}

		public override bool Active
		{
			get
			{
				return _brightness != 0 || _contrast != 1 || _saturation != 1 || _hue != 0 || _invert != 0 || _tint.W != 0;
			}
		}

		bool _matrixValid;
		ColorMatrix _matrix;
		ColorMatrix Matrix
		{
			get
			{
				if (!_matrixValid)
				{
					_matrix = NativeColorMatrix.Adjust(_brightness, _contrast, _saturation, _hue, _invert, _tint);
					_matrixValid = true;
				}
				return _matrix;
			}
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			if (!Active)
				return true;
			return target.SetColorMatrix(Matrix.ToArray());
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			if (!Active)
				return;

			var original = Element.CaptureRegion(dc, elementRect, int2(0));
			if (original == null)
				return;

			var m = Matrix;
			Drawer.Instance.Draw(dc, Element, elementRect, original.ColorBuffer,
				float4(m.Mix[0].XYZ, m.Offset.X), float4(m.Mix[1].XYZ, m.Offset.Y), float4(m.Mix[2].XYZ, m.Offset.Z));

			if defined(FUSELIBS_DEBUG_DRAW_RECTS)
				DrawRectVisualizer.Capture(elementRect.Minimum, elementRect.Size, Element.WorldTransform, dc);

			FramebufferPool.Release(original);
		}

		class Drawer
		{
			static Drawer _instance;
			public static Drawer Instance
			{
				get { return _instance ?? (_instance = new Drawer()); }
			}

			public void Draw(DrawContext dc, Element element, Rect elementRect, texture2D texture, float4 red, float4 green, float4 blue)
			{
				draw Fuse.Drawing.Planar.Image
				{
					DrawContext: dc;
					Visual: element;
					Position: elementRect.Minimum;
					Invert: true;
					Size: elementRect.Size;
					Texture: texture;
					TextureColor: float4(prev TextureColor.XYZ / Math.Max(prev TextureColor.W, 1e-5f), prev TextureColor.W);
					PixelColor: float4(Math.Clamp(float3(
						Vector.Dot(TextureColor.XYZ, red.XYZ) + red.W,
						Vector.Dot(TextureColor.XYZ, green.XYZ) + green.W,
						Vector.Dot(TextureColor.XYZ, blue.XYZ) + blue.W), 0.0f, 1.0f), TextureColor.W);
				};
			}
		}
	}
}
