using Uno;
using Uno.UX;

namespace Fuse.Drawing
{
	/**
		A radial gradient @Brush.

		The colors spread out from a center point in circles. @GradientStop offset 0 is at the center and offset 1 is `EndRadius` away from it. Beyond that the last color continues.

		```xml
		<Rectangle Width="200" Height="200">
			<RadialGradient>
				<GradientStop Offset="0" Color="#fff" />
				<GradientStop Offset="1" Color="#3b82f6" />
			</RadialGradient>
		</Rectangle>
		```

		`CenterPoint` is given as a proportion of the size of the shape the brush is applied to, so `0.5, 0.5` (the default) is the middle and `0, 0` the top-left corner.
		`EndRadius` is a proportion of the shorter side of the shape, so the default of `0.5` makes the circle touch the sides of a square.
		With a `StartRadius` the first color is used up to that distance and the gradient starts there, which gives a ring.

		```xml
		<Circle Width="120" Height="120">
			<RadialGradient CenterPoint="0.3,0.3" EndRadius="0.8">
				<GradientStop Offset="0" Color="#fff" />
				<GradientStop Offset="0.4" Color="#fbbf24" />
				<GradientStop Offset="1" Color="#b45309" />
			</RadialGradient>
		</Circle>
		```

		This brush works on strokes as well as fills.
	*/
	public sealed class RadialGradient: GradientBrush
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

		static Selector _focalPointName = "FocalPoint";
		float2 _focalPoint;
		bool _hasFocalPoint;

		/**
			The point where offset 0 is placed, as a proportion of the size of the shape. By default it is the `CenterPoint`.

			The circles of the gradient are drawn from this point out to the circle around `CenterPoint` with radius `EndRadius`. With a focal point
			off the center the colors bunch up on the side the focus is moved towards, which gives an off-center highlight in a round shape, like
			the light on a sphere. The focal point is kept inside the outer circle.

			```xml
			<Circle Width="120" Height="120">
				<RadialGradient FocalPoint="0.3,0.3">
					<GradientStop Offset="0" Color="#fff" />
					<GradientStop Offset="0.4" Color="#fbbf24" />
					<GradientStop Offset="1" Color="#b45309" />
				</RadialGradient>
			</Circle>
			```

			With a `StartRadius` the first color is used up to that distance around the focal point. On Android the focal point needs Android 14 (API 34) or newer,
			before that the gradient is centered.
		*/
		public float2 FocalPoint
		{
			get { return _hasFocalPoint ? _focalPoint : _centerPoint; }
			set
			{
				if (!_hasFocalPoint || _focalPoint != value)
				{
					_hasFocalPoint = true;
					_focalPoint = value;
					OnPropertyChanged(_focalPointName);
				}
			}
		}

		public bool HasFocalPoint
		{
			get { return _hasFocalPoint && _focalPoint != _centerPoint; }
		}

		static Selector _startRadiusName = "StartRadius";
		float _startRadius;

		/**
			The distance from the center where offset 0 is placed, as a proportion of the shorter side of the shape. The default is `0`.
		*/
		public float StartRadius
		{
			get { return _startRadius; }
			set
			{
				if (_startRadius != value)
				{
					_startRadius = value;
					OnPropertyChanged(_startRadiusName);
				}
			}
		}

		static Selector _endRadiusName = "EndRadius";
		float _endRadius = 0.5f;

		/**
			The distance from the center where offset 1 is placed, as a proportion of the shorter side of the shape. The default is `0.5`.
		*/
		public float EndRadius
		{
			get { return _endRadius; }
			set
			{
				if (_endRadius != value)
				{
					_endRadius = value;
					OnPropertyChanged(_endRadiusName);
				}
			}
		}

		public RadialGradient()
		{
		}

		public RadialGradient(params GradientStop[] stops)
		{
			foreach (var s in stops) Stops.Add(s);
		}

		public float2 GetEffectiveCenter(float2 size)
		{
			return CenterPoint * size;
		}

		public float2 GetEffectiveFocus(float2 size)
		{
			var center = GetEffectiveCenter(size);
			if (!HasFocalPoint)
				return center;
			var focus = _focalPoint * size;
			var delta = focus - center;
			var limit = (GetEffectiveEndRadius(size) - GetEffectiveStartRadius(size)) * 0.98f;
			var length = Vector.Length(delta);
			return length > limit && length > 0 ? center + delta * (limit / length) : focus;
		}

		public float GetEffectiveStartRadius(float2 size)
		{
			return Math.Max(StartRadius, 0) * Math.Min(size.X, size.Y);
		}

		public float GetEffectiveEndRadius(float2 size)
		{
			return Math.Max(EndRadius * Math.Min(size.X, size.Y), GetEffectiveStartRadius(size) + 0.0001f);
		}

		float2 gradientCenter: GetEffectiveCenter(CanvasSize);
		float gradientStart: GetEffectiveStartRadius(CanvasSize);
		float gradientLength: GetEffectiveEndRadius(CanvasSize) - GetEffectiveStartRadius(CanvasSize);

		float2 pixelPosition: req(TexCoord as float2) pixel TexCoord * CanvasSize;

		float2 gradientFocus: GetEffectiveFocus(CanvasSize);
		float focalActive: HasFocalPoint ? 1.0f : 0.0f;
		float2 focalDelta: gradientCenter - gradientFocus;
		float2 focalPosition: pixelPosition - gradientFocus;
		float focalA: Math.Min(Vector.Dot(focalDelta, focalDelta) - gradientLength * gradientLength, -0.0001f);
		float focalB: Vector.Dot(focalPosition, focalDelta) + gradientStart * gradientLength;
		float focalC: Vector.Dot(focalPosition, focalPosition) - gradientStart * gradientStart;
		float focalT: (focalB - Math.Sqrt(Math.Max(focalB * focalB - focalA * focalC, 0.0f))) / focalA;
		float centeredT: (Vector.Length(pixelPosition - gradientCenter) - gradientStart) / gradientLength;

		float tc: ((focalActive > 0.5f ? focalT : centeredT) - _gradientStart.X) / _gradientStart.Y;

		FinalColor: sample(_gradientBuffer.ColorBuffer,float2(tc,0.5f), Uno.Graphics.SamplerState.LinearClamp);
	}
}
