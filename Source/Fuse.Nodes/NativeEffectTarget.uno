using Uno;
using Uno.UX;

namespace Fuse.Controls.Native
{
	public interface INativeEffectTarget
	{
		void ClearEffects();
		bool SetShadow(float4 color, float2 offset, float radius, float spread);
		bool SetInnerShadow(float4 color, float2 offset, float radius, float4 cornerRadius, float[] outline);
		bool SetTextInnerShadow(float4 color, float2 offset, float radius);
		bool SetBlur(float sigma);
		bool SetMask(FileSource file, int mode);
		bool SetColorMatrix(float[] matrix);
		bool SetBlend(int mode);
		bool SetClipPath(float[] outline, float width, float height, float pixelsPerPoint, bool evenOdd);
		bool SetBackdropBlur(float radius, float4 cornerRadius, bool circle, object background);
		bool SetHalftone(float spacing, float intensity, float smoothness, float dotTint, float paperTint);
	}

	public interface INativeEffectShape
	{
		float4 NativeCornerRadius { get; }
		float[] NativeOutline { get; }
		bool NativeOutlineFromText { get; }
	}

	public struct ColorMatrix
	{
		public float4x4 Mix;
		public float4 Offset;

		public static ColorMatrix Identity
		{
			get { return new ColorMatrix { Mix = float4x4.Identity, Offset = float4(0) }; }
		}

		public static ColorMatrix FromArray(float[] m)
		{
			return new ColorMatrix
			{
				Mix = float4x4(
					m[0], m[1], m[2], m[3],
					m[5], m[6], m[7], m[8],
					m[10], m[11], m[12], m[13],
					m[15], m[16], m[17], m[18]),
				Offset = float4(m[4], m[9], m[14], m[19])
			};
		}

		public float[] ToArray()
		{
			var r0 = Mix[0];
			var r1 = Mix[1];
			var r2 = Mix[2];
			var r3 = Mix[3];
			return new float[] {
				r0.X, r0.Y, r0.Z, r0.W, Offset.X,
				r1.X, r1.Y, r1.Z, r1.W, Offset.Y,
				r2.X, r2.Y, r2.Z, r2.W, Offset.Z,
				r3.X, r3.Y, r3.Z, r3.W, Offset.W };
		}

		public static ColorMatrix Concat(ColorMatrix first, ColorMatrix second)
		{
			var result = new ColorMatrix();
			for (int row = 0; row < 4; row++)
			{
				var s = second.Mix[row];
				result.Mix[row] = s.X * first.Mix[0] + s.Y * first.Mix[1] + s.Z * first.Mix[2] + s.W * first.Mix[3];
			}
			var o = second.Offset;
			result.Offset = float4(
				Vector.Dot(second.Mix[0], first.Offset) + o.X,
				Vector.Dot(second.Mix[1], first.Offset) + o.Y,
				Vector.Dot(second.Mix[2], first.Offset) + o.Z,
				Vector.Dot(second.Mix[3], first.Offset) + o.W);
			return result;
		}
	}

	public static class NativeColorMatrix
	{
		public static float[] Concat(float[] first, float[] second)
		{
			return ColorMatrix.Concat(ColorMatrix.FromArray(first), ColorMatrix.FromArray(second)).ToArray();
		}

		public static ColorMatrix Contrast(float contrast)
		{
			var t = 0.5f * (1.0f - contrast);
			return new ColorMatrix { Mix = float4x4(contrast,0,0,0, 0,contrast,0,0, 0,0,contrast,0, 0,0,0,1), Offset = float4(t, t, t, 0) };
		}

		public static ColorMatrix Brightness(float brightness)
		{
			return new ColorMatrix { Mix = float4x4.Identity, Offset = float4(brightness, brightness, brightness, 0) };
		}

		public static ColorMatrix HueRotate(float degrees)
		{
			var radians = degrees * (Math.PIf / 180.0f);
			var c = Math.Cos(radians);
			var s = Math.Sin(radians);
			return new ColorMatrix
			{
				Mix = float4x4(
					0.213f + c * 0.787f - s * 0.213f, 0.715f - c * 0.715f - s * 0.715f, 0.072f - c * 0.072f + s * 0.928f, 0,
					0.213f - c * 0.213f + s * 0.143f, 0.715f + c * 0.285f + s * 0.140f, 0.072f - c * 0.072f - s * 0.283f, 0,
					0.213f - c * 0.213f - s * 0.787f, 0.715f - c * 0.715f + s * 0.715f, 0.072f + c * 0.928f + s * 0.072f, 0,
					0, 0, 0, 1),
				Offset = float4(0)
			};
		}

		public static ColorMatrix Invert(float amount)
		{
			var k = 1.0f - 2.0f * amount;
			return new ColorMatrix { Mix = float4x4(k,0,0,0, 0,k,0,0, 0,0,k,0, 0,0,0,1), Offset = float4(amount, amount, amount, 0) };
		}

		public static ColorMatrix Tint(float4 color)
		{
			var k = 1.0f - color.W;
			return new ColorMatrix { Mix = float4x4(k,0,0,0, 0,k,0,0, 0,0,k,0, 0,0,0,1), Offset = float4(color.W * color.X, color.W * color.Y, color.W * color.Z, 0) };
		}

		public static ColorMatrix Adjust(float brightness, float contrast, float saturation, float hue, float invert, float4 tint)
		{
			var m = ColorMatrix.Identity;
			if (contrast != 1.0f)
				m = ColorMatrix.Concat(m, Contrast(contrast));
			if (brightness != 0.0f)
				m = ColorMatrix.Concat(m, Brightness(brightness));
			if (saturation != 1.0f)
				m = ColorMatrix.Concat(m, Saturation(1.0f - saturation));
			if (hue != 0.0f)
				m = ColorMatrix.Concat(m, HueRotate(hue));
			if (invert != 0.0f)
				m = ColorMatrix.Concat(m, Invert(invert));
			if (tint.W != 0.0f)
				m = ColorMatrix.Concat(m, Tint(tint));
			return m;
		}

		public static ColorMatrix Saturation(float amount)
		{
			var w0 = 0.299f * amount;
			var w1 = 0.587f * amount;
			var w2 = 0.114f * amount;
			var k = 1.0f - amount;
			return new ColorMatrix
			{
				Mix = float4x4(k + w0, w1, w2, 0,  w0, k + w1, w2, 0,  w0, w1, k + w2, 0,  0, 0, 0, 1),
				Offset = float4(0)
			};
		}

		public static ColorMatrix Duotone(float3 shadow, float3 light, float amount)
		{
			var d = light - shadow;
			var k = 1.0f - amount;
			var a = amount;
			return new ColorMatrix
			{
				Mix = float4x4(
					k + a * d.X * 0.299f, a * d.X * 0.587f, a * d.X * 0.114f, 0,
					a * d.Y * 0.299f, k + a * d.Y * 0.587f, a * d.Y * 0.114f, 0,
					a * d.Z * 0.299f, a * d.Z * 0.587f, k + a * d.Z * 0.114f, 0,
					0, 0, 0, 1),
				Offset = float4(a * shadow.X, a * shadow.Y, a * shadow.Z, 0)
			};
		}
	}
}
