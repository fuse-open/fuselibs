using Uno;
using Uno.Graphics;
using Uno.UX;
using Fuse.Controls.Native;
using Fuse.Elements;
using Fuse.Nodes;
using Fuse.Drawing;

namespace Fuse.Effects
{
	/** Draws a shadow on the inside edges of an @Element, as if the element were a hole cut into the surface.
		@examples Docs/InnerShadow/Examples.md
		@remarks Docs/InnerShadow/Remarks.md
	*/
	public sealed class InnerShadow : BasicEffect
	{
		public InnerShadow() : base(EffectType.Composition)
		{
		}

		float _size = 8;
		/** The size of the shadow, in points. */
		public float Size
		{
			get { return _size; }
			set { if (_size != value) { _size = value; OnRenderingChanged(); } }
		}

		float _angle = 90;
		/** The angle, in degrees, at which light is hitting the element. `90` puts the shadow along the top edge. */
		public float Angle
		{
			get { return _angle; }
			set { if (_angle != value) { _angle = value; OnRenderingChanged(); } }
		}

		float _distance = 2;
		/** How far, in points, the shadow is shifted from the edges. */
		public float Distance
		{
			get { return _distance; }
			set { if (_distance != value) { _distance = value; OnRenderingChanged(); } }
		}

		float4 _color = float4(0, 0, 0, 0.5f);
		/** The colour of the shadow. */
		public float4 Color
		{
			get { return _color; }
			set { if (_color != value) { _color = value; OnRenderingChanged(); } }
		}

		float2 Offset
		{
			get
			{
				float th = Angle * (Math.PIf / 180);
				return float2(-Math.Cos(th), Math.Sin(th)) * Distance;
			}
		}

		float Sigma { get { return Math.Max(Size / 2, 1e-5f); } }
		float Padding { get { return Math.Ceil((Sigma * 3 + Distance) * Element.AbsoluteZoom) / Element.AbsoluteZoom; } }

		public override bool Active { get { return Color.W > 0.0f; } }

		public override bool UsesNativeShape { get { return true; } }

		public override bool ApplyNative(INativeEffectTarget target)
		{
			if (!Active)
				return true;
			var shape = Element as INativeEffectShape;
			if (shape == null)
				return false;
			if (shape.NativeOutlineFromText)
				return target.SetTextInnerShadow(Color, Offset, Size);
			return target.SetInnerShadow(Color, Offset, Size, shape.NativeCornerRadius, shape.NativeOutline);
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			if (!Active)
				return;

			var padding = Padding;
			var temp = Element.CaptureRegion(dc, elementRect, float2(padding));
			if (temp == null)
				return;

			var blur = EffectHelpers.Instance.Blur(temp.ColorBuffer, dc, Sigma * Element.AbsoluteZoom);
			var size = float2(temp.Size.X, temp.Size.Y) / Element.AbsoluteZoom;
			Drawer.Instance.Draw(dc, Element, elementRect.Minimum - padding, size, temp.ColorBuffer, blur.ColorBuffer, float2(Offset.X, -Offset.Y) / size, Color);

			if defined(FUSELIBS_DEBUG_DRAW_RECTS)
				DrawRectVisualizer.Capture(elementRect.Minimum - padding, size, Element.WorldTransform, dc);

			FramebufferPool.Release(blur);
			FramebufferPool.Release(temp);
		}

		class Drawer
		{
			static Drawer _instance;
			public static Drawer Instance
			{
				get { return _instance ?? (_instance = new Drawer()); }
			}

			public void Draw(DrawContext dc, Element element, float2 position, float2 size, texture2D original, texture2D blurred, float2 offset, float4 color)
			{
				draw Fuse.Drawing.Planar.Image
				{
					DrawContext: dc;
					Visual: element;
					Position: position;
					Invert: true;
					Size: size;
					Texture: original;

					float outside: Math.Clamp(1.0f - sample(blurred, TexCoord - offset, SamplerState.LinearClamp).W, 0.0f, 1.0f) * color.W;
					PixelColor: float4(TextureColor.XYZ * (1.0f - outside) + color.XYZ * outside * TextureColor.W, TextureColor.W);

					apply PreMultipliedAlphaCompositing;
					DepthTestEnabled: false;
				};
			}
		}
	}
}
