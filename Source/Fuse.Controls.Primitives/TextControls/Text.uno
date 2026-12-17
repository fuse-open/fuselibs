using Uno;
using Uno.Collections;
using Uno.UX;

using Fuse.Drawing;
using Fuse.Elements;
using Fuse.Controls.Native;


namespace Fuse.Controls
{
	/** Displays a block of text.

	@include Docs/Text/Brief.md

	@include Docs/Text/Examples.md

	@include Docs/Text/Remarks.md

	@seealso Fuse.Controls.TextInput
	@seealso Fuse.Font
	*/
	public class Text: TextControl, INativeEffectShape
	{
		float4 INativeEffectShape.NativeCornerRadius { get { return float4(0); } }
		float[] INativeEffectShape.NativeOutline { get { return null; } }
		bool INativeEffectShape.NativeOutlineFromText { get { return true; } }

		static Selector _strokeColorName = "StrokeColor";
		float4 _strokeColor = float4(0, 0, 0, 1);

		/**
			The color of the outline of the text. See @StrokeWidth.

			@default #000
		*/
		public float4 StrokeColor
		{
			get { return _strokeColor; }
			set
			{
				if (_strokeColor != value)
				{
					_strokeColor = value;
					OnPropertyChanged(_strokeColorName);
					PushTextStyle();
				}
			}
		}

		static Selector _strokeWidthName = "StrokeWidth";
		float _strokeWidth;

		/**
			The width of the outline of the text, in points. The default is `0`, no outline.

			The outline is centered on the edge of the letters and drawn over the fill, so half of it is inside the letters.

			```xml
			<Text Value="Outline" FontSize="48" Color="#fff" StrokeColor="#1e3a8a" StrokeWidth="4" />
			```

			Outlines and gradient fills are drawn by native text views. Text inside a @GraphicsView is drawn without them,
			and a warning is shown.
		*/
		public float StrokeWidth
		{
			get { return _strokeWidth; }
			set
			{
				if (_strokeWidth != value)
				{
					_strokeWidth = value;
					OnPropertyChanged(_strokeWidthName);
					PushTextStyle();
				}
			}
		}

		Brush _fill;

		/**
			Fills the text with a brush, for example a gradient, instead of a plain `Color`.

			In UX, put the brush inside a @TextFill. A brush written directly inside a @Text would become its background.

			```xml
			<Text Value="Gradient" FontSize="48">
				<TextFill>
					<LinearGradient StartPoint="0,0" EndPoint="1,0">
						<GradientStop Offset="0" Color="#f43f5e" />
						<GradientStop Offset="1" Color="#3b82f6" />
					</LinearGradient>
				</TextFill>
			</Text>
			```

			The brush is sized to the text element, so a gradient spans the whole element, not only the letters.
			It can be a color or a @LinearGradient, @RadialGradient, @AngularGradient or @MeshGradient. Changes to the stops after the text
			is shown are applied to the text.
		*/
		public Brush Fill
		{
			get { return _fill; }
			set
			{
				if (_fill != value)
				{
					UnlistenToFill();
					_fill = value;
					ListenToFill();
					OnPropertyChanged("Fill");
					PushTextStyle();
				}
			}
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			Placed += OnTextPlaced;
			ListenToFill();
		}

		FillListener _fillListener;

		void ListenToFill()
		{
			if (!IsRootingStarted || _fill == null || _fillListener != null)
				return;
			_fillListener = new FillListener(this);
			_fill.Pin();
			_fill.AddPropertyListener(_fillListener);
		}

		void UnlistenToFill()
		{
			if (_fillListener == null)
				return;
			_fill.RemovePropertyListener(_fillListener);
			_fill.Unpin();
			_fillListener = null;
		}

		class FillListener: IPropertyListener
		{
			Text _text;
			public FillListener(Text text) { _text = text; }
			void IPropertyListener.OnPropertyChanged(PropertyObject sender, Selector property)
			{
				_text.PushTextStyle();
			}
		}

		protected override void OnUnrooted()
		{
			Placed -= OnTextPlaced;
			UnlistenToFill();
			base.OnUnrooted();
		}

		void OnTextPlaced(object sender, PlacedArgs args)
		{
			PushTextStyle();
		}

		protected override void PushPropertiesToNativeView()
		{
			base.PushPropertiesToNativeView();
			PushTextStyle();
		}

		bool _graphicsWarning;
		bool _styleApplied;
		void PushTextStyle()
		{
			if (!IsRootingCompleted)
				return;

			var styled = StrokeWidth > 0 || Fill != null;
			if (!styled && !_styleApplied)
				return;

			var style = NativeView as ITextStyle;
			if (style != null)
			{
				_styleApplied = styled;
				style.SetStroke(StrokeColor, StrokeWidth, Viewport.PixelsPerPoint);
				style.SetFill(Fill, ActualSize, Viewport.PixelsPerPoint);
			}
			else if ((StrokeWidth > 0 || Fill != null) && !_graphicsWarning)
			{
				_graphicsWarning = true;
				Fuse.Diagnostics.UserWarning( "Text outlines and fills are only drawn by native text views, not in a GraphicsView", this );
			}
		}

		/** @experimental Does text shaping on a background thread.

		This can be useful if your app has a lot of text since the
		initial loading time for such an app's text elements can be too
		high to do without a noticable delay.

		If this property is set to true, the @WhileLoading trigger is
		active while the text is loading.

		## Example

		The following code displays a green background while a piece of
		text is loading on the background thread, and fades in the text
		when it's available.
		```xml
			<Panel ux:Name="_loading" Background="#0F0" Opacity="0.0"/>
			<Text ux:Name="_text" Value="Some text" LoadAsync="true" >
				<WhileLoading>
					<Change _loading.Opacity="1.0" Duration="0.5" />
					<Change _text.Opacity="0.0"  Duration="0.5" />
				</WhileLoading>
			</Text>
		```
		## Remarks

		This property currently only works when running on an actual
		device and using the Harbuzz text renderer (enabled on desktop
		or by building for device with `-DUSE_HARFBUZZ`).

		*/
		public bool LoadAsync
		{
			get { return InternalLoadAsync; }
			set { InternalLoadAsync = value; }
		}
	}

	/**
		Fills the @Text it is in with a brush, for example a gradient. See @Text.Fill.

		```xml
		<Text Value="Sunset" FontSize="48">
			<TextFill>
				<LinearGradient AngleDegrees="90">
					<GradientStop Offset="0" Color="#fde047" />
					<GradientStop Offset="1" Color="#f97316" />
				</LinearGradient>
			</TextFill>
		</Text>
		```
	*/
	public sealed class TextFill: Behavior
	{
		/** The brush to fill the text with. */
		[UXContent]
		public Brush Brush
		{
			get { return _brush; }
			set
			{
				_brush = value;
				Apply();
			}
		}
		Brush _brush;

		protected override void OnRooted()
		{
			base.OnRooted();
			Apply();
		}

		protected override void OnUnrooted()
		{
			var text = Parent as Text;
			if (text != null && text.Fill == _brush)
				text.Fill = null;
			base.OnUnrooted();
		}

		void Apply()
		{
			var text = Parent as Text;
			if (text != null)
				text.Fill = _brush;
		}
	}
}
