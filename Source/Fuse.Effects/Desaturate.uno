using Uno;
using Uno.Graphics;
using Uno.UX;
using Fuse.Controls.Native;
using Fuse.Nodes;
using Fuse.Elements;

namespace Fuse.Effects
{
	/** Desaturates an @Element.
		@examples Docs/Desaturate/Examples.md
		@remarks Docs/Desaturate/Remarks.md
	*/
	public sealed class Desaturate : BasicEffect
	{
		public Desaturate() : base(EffectType.Composition)
		{
		}

		float _amount = 1;
		/**
			The amount of desaturation to apply.
			When `1`, the @Element will be completely grayscale.
		*/
		public float Amount
		{
			get { return _amount; }
			set
			{
				if (_amount != value)
				{
					_amount = value;
					OnRenderingChanged();
				}
			}
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			return target.SetColorMatrix(NativeColorMatrix.Saturation(Amount).ToArray());
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			var original = Element.CaptureRegion(dc, elementRect, int2(0));
			if (original == null)
				return;

			Drawer.Instance.Draw(dc, Element, elementRect, original.ColorBuffer, Amount);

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

			public void Draw(DrawContext dc, Element element, Rect elementRect, texture2D texture, float amount)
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
							float3 Primaries: float3(0.299f, 0.587f, 0.114f); // CCIR 601
							float Luminance: Math.Sqrt(Vector.Dot(TextureColor.XYZ * TextureColor.XYZ, Primaries)); // HSP Color Model
							PixelColor: float4(Math.Lerp(TextureColor.XYZ, float3(Luminance), amount), TextureColor.W);
						};
			}
		}
	}
}
