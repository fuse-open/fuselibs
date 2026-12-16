using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.UX;
using Fuse.Controls.Native;
using Fuse.Nodes;
using Fuse.Elements;

namespace Fuse.Effects
{
	/** Ready-made colour transforms for @ColorTransform. */
	public enum ColorPreset
	{
		/** No preset: the colours are transformed by the `Matrix`, if there is one. */
		None,
		/** Turns the colours into shades of grey. */
		Grayscale,
		/** The brown tones of an old photograph. */
		Sepia,
		/** Inverts the colours and keeps the alpha. */
		Invert,
		/** Shifts the colours towards red and yellow. */
		Warm,
		/** Shifts the colours towards blue. */
		Cool
	}

	/** Transforms the colours of an @Element with a colour matrix, given as a `Preset` or as a `Matrix`.
		@examples Docs/ColorTransform/Examples.md
		@remarks Docs/ColorTransform/Remarks.md
	*/
	public sealed class ColorTransform : BasicEffect
	{
		public ColorTransform() : base(EffectType.Composition)
		{
		}

		ColorPreset _preset;
		/** A ready-made colour transform. Setting it replaces the `Matrix`, and setting the `Matrix` replaces the preset. */
		public ColorPreset Preset
		{
			get { return _preset; }
			set
			{
				if (_preset != value)
				{
					_preset = value;
					_matrixText = null;
					_values = PresetValues(value);
					_matrixValid = false;
					OnRenderingChanged();
				}
			}
		}

		static float[] PresetValues(ColorPreset preset)
		{
			switch (preset)
			{
				case ColorPreset.Grayscale:
					return NativeColorMatrix.Saturation(1).ToArray();
				case ColorPreset.Sepia:
					return new float[] { 0.393f, 0.769f, 0.189f, 0, 0, 0.349f, 0.686f, 0.168f, 0, 0, 0.272f, 0.534f, 0.131f, 0, 0, 0, 0, 0, 1, 0 };
				case ColorPreset.Invert:
					return NativeColorMatrix.Invert(1).ToArray();
				case ColorPreset.Warm:
					return new float[] { 1.1f, 0, 0, 0, 0.02f, 0, 1.0f, 0, 0, 0, 0, 0, 0.85f, 0, -0.02f, 0, 0, 0, 1, 0 };
				case ColorPreset.Cool:
					return new float[] { 0.88f, 0, 0, 0, -0.02f, 0, 1.0f, 0, 0, 0, 0, 0, 1.12f, 0, 0.02f, 0, 0, 0, 1, 0 };
				default:
					return null;
			}
		}

		string _matrixText;
		float[] _values;
		/** The matrix as 20 numbers separated by commas or spaces: four rows of red, green, blue, alpha and an offset. @see ColorTransform */
		public string Matrix
		{
			get { return _matrixText; }
			set
			{
				if (_matrixText != value)
				{
					_matrixText = value;
					_preset = ColorPreset.None;
					_values = Parse(value);
					_matrixValid = false;
					OnRenderingChanged();
				}
			}
		}

		float _amount = 1;
		/** How much of the matrix is applied. `0` changes nothing and `1` applies the whole matrix. Values in between mix the matrix with the identity. */
		public float Amount
		{
			get { return _amount; }
			set
			{
				if (_amount != value)
				{
					_amount = value;
					_matrixValid = false;
					OnRenderingChanged();
				}
			}
		}

		static float[] Parse(string text)
		{
			if (string.IsNullOrEmpty(text))
				return null;

			var result = new float[20];
			var count = 0;
			var start = -1;
			for (int i = 0; i <= text.Length; i++)
			{
				var separator = i == text.Length || text[i] == ',' || text[i] == ' ' || text[i] == '\t' || text[i] == '\n' || text[i] == '\r';
				if (!separator)
				{
					if (start < 0)
						start = i;
					continue;
				}
				if (start < 0)
					continue;

				float v = 0;
				if (count >= 20 || !float.TryParse(text.Substring(start, i - start), out v))
				{
					Fuse.Diagnostics.UserWarning("ColorTransform.Matrix needs 20 numbers", null);
					return null;
				}
				result[count++] = v;
				start = -1;
			}

			if (count != 20)
			{
				Fuse.Diagnostics.UserWarning("ColorTransform.Matrix needs 20 numbers, got " + count, null);
				return null;
			}
			return result;
		}

		public override bool Active
		{
			get { return _values != null && _amount != 0; }
		}

		bool _matrixValid;
		float[] _blended;
		float[] Blended
		{
			get
			{
				if (!_matrixValid)
				{
					if (_blended == null)
						_blended = new float[20];
					for (int i = 0; i < 20; i++)
					{
						var identity = (i == 0 || i == 6 || i == 12 || i == 18) ? 1f : 0f;
						_blended[i] = identity + (_values[i] - identity) * _amount;
					}
					_matrixValid = true;
				}
				return _blended;
			}
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			if (!Active)
				return true;
			return target.SetColorMatrix(Blended);
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			if (!Active)
				return;

			var original = Element.CaptureRegion(dc, elementRect, int2(0));
			if (original == null)
				return;

			var m = Blended;
			Drawer.Instance.Draw(dc, Element, elementRect, original.ColorBuffer,
				float4(m[0], m[1], m[2], m[3]), float4(m[5], m[6], m[7], m[8]),
				float4(m[10], m[11], m[12], m[13]), float4(m[15], m[16], m[17], m[18]),
				float4(m[4], m[9], m[14], m[19]));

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

			public void Draw(DrawContext dc, Element element, Rect elementRect, texture2D texture,
				float4 red, float4 green, float4 blue, float4 alpha, float4 offset)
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
					float4 result: Math.Clamp(float4(
						Vector.Dot(TextureColor, red) + offset.X,
						Vector.Dot(TextureColor, green) + offset.Y,
						Vector.Dot(TextureColor, blue) + offset.Z,
						Vector.Dot(TextureColor, alpha) + offset.W), 0.0f, 1.0f);
					PixelColor: result;
				};
			}
		}
	}
}
