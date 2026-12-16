using Uno;
using Uno.UX;
using Fuse.Controls.Native;

namespace Fuse.Effects
{
	/** How an @Element is combined with what is behind it. See @Blend. */
	public enum BlendMode
	{
		/** The element covers what is behind it. */
		Normal,
		/** The colors are multiplied, which darkens. White has no effect. */
		Multiply,
		/** The inverse of `Multiply`, which lightens. Black has no effect. */
		Screen,
		/** The colors are added, which lightens and can burn out to white. */
		Add,
		/** `Multiply` on the dark colors behind and `Screen` on the light ones, which increases the contrast. */
		Overlay,
		/** The darker of the element and what is behind it, for each color. */
		Darken,
		/** The lighter of the element and what is behind it, for each color. */
		Lighten,
		/** Brightens what is behind the element according to the element. */
		ColorDodge,
		/** Darkens what is behind the element according to the element. */
		ColorBurn,
		/** Like `Overlay` with the element and what is behind it swapped, a strong spotlight. */
		HardLight,
		/** A soft version of `HardLight`, like a diffuse spotlight. */
		SoftLight,
		/** The difference between the colors, so equal colors give black. */
		Difference,
		/** Like `Difference` with less contrast. */
		Exclusion,
		/** The hue of the element with the saturation and luminosity of what is behind it. */
		Hue,
		/** The saturation of the element with the hue and luminosity of what is behind it. */
		Saturation,
		/** The hue and saturation of the element with the luminosity of what is behind it. */
		Color,
		/** The luminosity of the element with the hue and saturation of what is behind it. */
		Luminosity,
	}

	/** Blends an @Element with what is behind it, instead of covering it.

		```xml
		<Panel Background="#f97316">
			<Rectangle Width="120" Height="120" Color="#3b82f6">
				<Blend Mode="Multiply" />
			</Rectangle>
		</Panel>
		```

		The modes are the ones of CSS `mix-blend-mode`, plus `Add`. They all work on iOS. Android supports `Multiply`, `Screen`, `Add`, `Overlay`, `Darken`, `Lighten`,
		`ColorDodge` and `ColorBurn`; for the other modes the element is drawn normally and a warning is given. Before Android 10 (API 29) only the first six of those are available.

		The platform blends the whole element, with its children, as one against what is behind it. Blending is only done for native views: inside
		a @GraphicsView the element is drawn normally, with a warning.

		A blended element is rendered through a layer, so it is not free: use it where the look needs it.
	*/
	public sealed class Blend : BasicEffect
	{
		public Blend() : base(EffectType.Underlay)
		{
		}

		BlendMode _mode = BlendMode.Multiply;
		/** The way the element is combined with what is behind it. The default is `Multiply`. */
		public BlendMode Mode
		{
			get { return _mode; }
			set
			{
				if (_mode != value)
				{
					_mode = value;
					OnRenderingChanged();
				}
			}
		}

		public override string NativeUnsupportedHint
		{
			get { return "On Android older than 10 only Multiply, Screen, Add, Overlay, Darken and Lighten are supported"; }
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			return target.SetBlend((int)_mode);
		}

		bool _warned;

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			if (_warned)
				return;
			_warned = true;
			Fuse.Diagnostics.UserWarning( "Blend is only applied to native views, not in a GraphicsView", this );
		}
	}
}
