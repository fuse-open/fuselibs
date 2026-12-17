using Uno;
using Uno.UX;

namespace Fuse.Drawing
{
	/**
		An angular (conic) gradient @Brush.

		The colors sweep around a center point, like the hands of a clock. @GradientStop offset 0 is at the start angle and offset 1 is one full turn clockwise from it.

		```xml
		<Circle Width="160" Height="160">
			<AngularGradient>
				<GradientStop Offset="0" Color="#f43f5e" />
				<GradientStop Offset="0.5" Color="#3b82f6" />
				<GradientStop Offset="1" Color="#f43f5e" />
			</AngularGradient>
		</Circle>
		```

		`CenterPoint` is given as a proportion of the size of the shape the brush is applied to; the default `0.5, 0.5` is the middle.
		The angle is measured like the angle of a @LinearGradient and the angles of @Circle: `0` points to the right and the angle grows clockwise. Set `StartAngleDegrees="-90"` to start at the top.

		If the first and last stop have different colors there is a visible seam where the sweep starts and ends.

		This brush works on strokes as well as fills, which makes it a good fit for progress rings.
	*/
	public sealed class AngularGradient: GradientBrush
	{
		static Selector _centerPointName = "CenterPoint";
		float2 _centerPoint = float2(0.5f);

		/**
			The center of the gradient, as a proportion of the size of the shape. The default is `0.5, 0.5`.
		*/
		public float2 CenterPoint
		{
			get { return _centerPoint; }
			set
			{
				if (_centerPoint != value)
				{
					_centerPoint = value;
					OnPropertyChanged(_centerPointName);
				}
			}
		}

		static Selector _startAngleName = "StartAngle";
		float _startAngle;

		/** The angle, in radians, where offset 0 is placed. `0` points to the right and the angle grows clockwise. */
		public float StartAngle
		{
			get { return _startAngle; }
			set
			{
				if (_startAngle != value)
				{
					_startAngle = value;
					OnPropertyChanged(_startAngleName);
				}
			}
		}

		/** The angle, in degrees, where offset 0 is placed. */
		public float StartAngleDegrees
		{
			get { return Math.RadiansToDegrees(_startAngle); }
			set { StartAngle = Math.DegreesToRadians(value); }
		}

		public AngularGradient()
		{
		}

		public AngularGradient(params GradientStop[] stops)
		{
			foreach (var s in stops) Stops.Add(s);
		}

		public float2 GetEffectiveCenter(float2 size)
		{
			return CenterPoint * size;
		}

		float2 gradientCenter: GetEffectiveCenter(CanvasSize);

		float2 pixelPosition: req(TexCoord as float2) pixel TexCoord * CanvasSize;

		float turn: (Math.Atan2(pixelPosition.Y - gradientCenter.Y, pixelPosition.X - gradientCenter.X) - StartAngle) / (2 * Math.PIf);

		float tc: (turn - Math.Floor(turn) - _gradientStart.X) / _gradientStart.Y;

		FinalColor: sample(_gradientBuffer.ColorBuffer,float2(tc,0.5f), Uno.Graphics.SamplerState.LinearClamp);
	}
}
