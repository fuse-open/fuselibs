using Uno;
using Uno.UX;

namespace Fuse.Drawing
{
	public enum StrokeAdjustment
	{
		None,
		PixelCeil,
		PixelNear,
		PixelFloor,
	}

	public enum StrokeAlignment
	{
		Center,
		Inside,
		Outside,
	}

	/** Which sides of a @Rectangle a @Stroke is drawn on. */
	[Flags]
	public enum StrokeEdges
	{
		None = 0,
		Top = 1,
		Right = 2,
		Bottom = 4,
		Left = 8,
		TopAndRight = Top | Right,
		TopAndBottom = Top | Bottom,
		TopAndLeft = Top | Left,
		RightAndBottom = Right | Bottom,
		RightAndLeft = Right | Left,
		BottomAndLeft = Bottom | Left,
		TopRightAndBottom = Top | Right | Bottom,
		TopRightAndLeft = Top | Right | Left,
		TopBottomAndLeft = Top | Bottom | Left,
		RightBottomAndLeft = Right | Bottom | Left,
		/** All four sides. This is the default. */
		All = 15,
	}

	public class Stroke: PropertyObject, IPropertyListener
	{
		//https://github.com/fusetools/fuselibs-private/issues/3655
		static Selector _shadingName = "Shading";
		void IPropertyListener.OnPropertyChanged(PropertyObject obj, Selector prop)
		{
			if (obj == Brush)
				OnPropertyChanged(_shadingName);
		}

		static Selector _dashedSizeName = "DashedSize";
		[UXOriginSetter("SetDashedSize")]
		/**
			Create a dashed stroke and set the gap between stroke.
		*/
		public float DashedSize
		{
			get
			{
				if (Brush is DashedColor)
					return ((DashedColor)Brush).DashedSize;
				return 0.0f;
			}
			set
			{
				SetDashedSize(value, this);
			}
		}

		public void SetDashedSize(float dashedSize, IPropertyListener origin)
		{
			if (dashedSize != DashedSize && dashedSize > 0)
			{
				if (!(Brush is DashedColor))
					Brush = new DashedColor(Color, dashedSize);
				else
					((DashedColor)Brush).DashedSize = dashedSize;
			}
			else
				Brush = new SolidColor(Color);

			OnPropertyChanged(_dashedSizeName, origin);
		}

		static Selector _brushName = "Brush";
		Brush _brush;
		[UXContent]
		public Brush Brush
		{
			get { return _brush; }
			set
			{
				if (value == _brush)
					return;

				if (IsPinned && _brush != null)
					_brush.Unpin();

				if (IsPinned && _brush is DynamicBrush)
					((DynamicBrush)_brush).RemovePropertyListener(this);
				_brush = value;
				if (IsPinned && _brush is DynamicBrush)
					((DynamicBrush)_brush).AddPropertyListener(this);

				if (IsPinned && _brush != null)
					_brush.Pin();

				OnPropertyChanged(_brushName);
			}
		}

		static Selector _colorName = "Color";
		[UXOriginSetter("SetColor")]
		/**
			The color of the stroke.

			For more information on what notations Color supports, check out [this subpage](articles:ux-markup/literals#colors).
		*/
		public float4 Color
		{
			get
			{
				if (Brush is ISolidColor)
					return ((ISolidColor)Brush).Color;
				if (Brush is DashedColor)
					return ((DashedColor)Brush).Color;
				return float4(0);
			}
			set
			{
				SetColor(value, this);
			}
		}
		public void SetColor(float4 color, IPropertyListener origin)
		{
			if (color != Color)
			{
				if (DashedSize > 0)
				{
					if (!(Brush is DashedColor))
						Brush = new DashedColor(Color, DashedSize);
					else
						((DashedColor)Brush).Color = color;
				}
				else
				{
					if (!(Brush is SolidColor))
						Brush = new SolidColor(color);
					else
						((SolidColor)Brush).Color = color;
				}

				OnPropertyChanged(_colorName, origin);
			}
		}

		static Selector _widthName = "Width";
		float _width = 1.0f;
		public float Width
		{
			get { return _width; }
			set
			{
				_width = value;
				OnPropertyChanged(_widthName);
			}
		}

		static Selector _offsetName = "Offset";
		float _offset = 0.0f;
		public float Offset
		{
			get { return _offset; }
			set
			{
				_offset = value;
				OnPropertyChanged(_offsetName);
			}
		}

		static Selector _adjustmentName = "Adjustment";
		StrokeAdjustment _adjustment = StrokeAdjustment.PixelNear;
		public StrokeAdjustment Adjustment
		{
			get { return _adjustment; }
			set
			{
				if (_adjustment != value)
				{
					_adjustment = value;
					OnPropertyChanged(_adjustmentName);
				}
			}
		}

		static Selector _alignmentName = "Alignment";
		StrokeAlignment _alignment = StrokeAlignment.Inside;
		public StrokeAlignment Alignment
		{
			get { return _alignment; }
			set
			{
				if (_alignment != value)
				{
					_alignment = value;
					OnPropertyChanged(_alignmentName);
				}
			}
		}


		/**
			Combines the Width, Alignment, and Offset to get the logical extents of the stroke.

			@return float2(width, center)
		*/
		public float2 GetDeviceAdjusted( float pixelsPerPoint )
		{
			var ppi = pixelsPerPoint;
			float lo =0, hi = 0;
			switch( Alignment )
			{
				case StrokeAlignment.Outside:
					lo = Math.Ceil( (_offset - 0.5f)*ppi ) / ppi;
					hi = lo + Adjust( _width, ppi );
					break;

				case StrokeAlignment.Inside:
					hi = Math.Floor( (_offset + 0.5f)*ppi ) / ppi;
					lo = hi - Adjust( _width, ppi );
					break;

				case StrokeAlignment.Center:
					lo = AdjustPosition(_offset - _width/2, ppi);
					hi = lo + Adjust( _width, ppi );
					break;
			}

			var r = float2(hi-lo,(hi+lo)/2);
			return r;
		}

		float AdjustPosition(float w, float ppi)
		{
			switch( Adjustment )
			{
				case StrokeAdjustment.None:
					return w;

				case StrokeAdjustment.PixelCeil:
					w = Math.Ceil( w * ppi ) / ppi;
					break;

				case StrokeAdjustment.PixelNear:
					w = Math.Floor( w * ppi + 0.5f ) / ppi;
					break;

				case StrokeAdjustment.PixelFloor:
					w = Math.Floor( w * ppi ) / ppi;
					break;
			}

			return w;
		}

		float Adjust(float w, float ppi)
		{
			w = AdjustPosition(w,ppi);
			//set minimum 1-pixel wide stroke
			w = Math.Max( w, 1/ppi );
			return w;
		}

		static Selector _lineCapName = "LineCap";
		LineCap _lineCap = Fuse.Drawing.LineCap.Butt;
		public LineCap LineCap
		{
			get { return _lineCap; }
			set
			{
				if (value == _lineCap) return;
				_lineCap = value;
				OnPropertyChanged(_lineCapName);
			}
		}

		static Selector _lineJoinName = "LineJoin";
		LineJoin _lineJoin = Fuse.Drawing.LineJoin.Miter;
		public LineJoin LineJoin
		{
			get { return _lineJoin; }
			set
			{
				if (value == _lineJoin) return;
				_lineJoin = value;
				OnPropertyChanged(_lineJoinName);
			}
		}

		static Selector _lineJoinMiterLimitName = "LineJoinMiterLimit";
		float _lineJoinMiterLimit = 1;
		/**
			Clips miter joins at this limit.

			This value is relative to the stroke width.
		*/
		public float LineJoinMiterLimit
		{
			get { return _lineJoinMiterLimit; }
			set
			{
				if (value == _lineJoinMiterLimit) return;
				_lineJoinMiterLimit = value;
				OnPropertyChanged(_lineJoinMiterLimitName);
			}
		}

		static Selector _dashLengthName = "DashLength";
		float _dashLength;
		/**
			The length of the dashes of a dashed stroke, in points. The default is `0`, which draws a solid stroke.

			With `LineCap="Round"` or `"Square"` the caps add half the stroke width to each end of a dash, so a `DashLength` of `0`
			with a `GapLength` draws dots.
		*/
		public float DashLength
		{
			get { return _dashLength; }
			set
			{
				if (value == _dashLength) return;
				_dashLength = value;
				OnPropertyChanged(_dashLengthName);
			}
		}

		static Selector _gapLengthName = "GapLength";
		float _gapLength = -1;
		/**
			The length of the gaps between the dashes, in points. If it is not set it is the same as `DashLength`.
		*/
		public float GapLength
		{
			get { return _gapLength < 0 ? _dashLength : _gapLength; }
			set
			{
				if (value == _gapLength) return;
				_gapLength = value;
				OnPropertyChanged(_gapLengthName);
			}
		}

		static Selector _dashOffsetName = "DashOffset";
		float _dashOffset;
		/**
			How far into the dash pattern the stroke starts, in points. Animating this makes the dashes travel along the shape.
		*/
		public float DashOffset
		{
			get { return _dashOffset; }
			set
			{
				if (value == _dashOffset) return;
				_dashOffset = value;
				OnPropertyChanged(_dashOffsetName);
			}
		}

		static Selector _edgesName = "Edges";
		StrokeEdges _edges = StrokeEdges.All;
		/**
			The sides of a @Rectangle the stroke is drawn on. The default is `All`.

			Use it to draw only a bottom line, a left accent bar and so on. Every combination of sides has a name that lists
			them in the order top, right, bottom, left, for example `TopAndBottom`, `RightAndLeft` or `TopRightAndLeft`.
			Neighbouring sides join into one line along the corner between them. A side ends in the middle of a rounded corner,
			cut straight across.

			```xml
			<Rectangle Color="#fff">
				<Stroke Edges="Bottom" Width="1" Color="#e5e7eb" />
				<Stroke Edges="Left" Width="4" Color="#3b82f6" />
			</Rectangle>
			```

			Shapes other than @Rectangle draw the whole outline. A stroke with `Edges` set is drawn through the surface, also in a @GraphicsView.
		*/
		public StrokeEdges Edges
		{
			get { return _edges; }
			set
			{
				if (value == _edges) return;
				_edges = value;
				OnPropertyChanged(_edgesName);
			}
		}

		/** True if the stroke goes all the way around the shape. */
		public bool HasAllEdges
		{
			get { return _edges == StrokeEdges.All; }
		}

		static Selector _trimStartName = "TrimStart";
		float _trimStart;
		/**
			Where the visible part of the stroke starts, from `0` (the start of the shape's outline) to `1` (the end).

			Together with `TrimEnd` this draws only part of the outline. Animating them makes a line draw itself or a ring fill up.
			If `TrimEnd` is smaller than `TrimStart` the visible part wraps past the end of the outline.
		*/
		public float TrimStart
		{
			get { return _trimStart; }
			set
			{
				if (value == _trimStart) return;
				_trimStart = value;
				OnPropertyChanged(_trimStartName);
			}
		}

		static Selector _trimEndName = "TrimEnd";
		float _trimEnd = 1;
		/**
			Where the visible part of the stroke ends, from `0` to `1`. The default is `1`.

			A @Rectangle starts in the top-left corner, a @Circle and an @Ellipse at 3 o'clock, and all of them go clockwise.
			To start a ring at the top, rotate the circle by -90 degrees.
		*/
		public float TrimEnd
		{
			get { return _trimEnd; }
			set
			{
				if (value == _trimEnd) return;
				_trimEnd = value;
				OnPropertyChanged(_trimEndName);
			}
		}

		/** True if only part of the outline is stroked. */
		public bool IsTrimmed
		{
			get { return _trimStart != 0 || _trimEnd != 1; }
		}

		/** True if the stroke is drawn as dashes. */
		public bool IsDashed
		{
			get { return GapLength > 0 && (DashLength > 0 || LineCap != Fuse.Drawing.LineCap.Butt); }
		}

		public Stroke() { }

		public Stroke(Brush brush, float width = 1.0f, LineCap lineCap = Fuse.Drawing.LineCap.Butt, LineJoin lineJoin = Fuse.Drawing.LineJoin.Miter)
		{
			Brush = brush;
			Width = width;
			LineCap = lineCap;
			LineJoin = lineJoin;
		}

		int _pinCount;
		public void Pin()
		{
			_pinCount++;
			if (_pinCount == 1)
				OnPinned();
		}

		public void Unpin()
		{
			_pinCount--;
			if (_pinCount == 0)
				OnUnpinned();
		}

		public bool IsPinned { get { return _pinCount > 0; } }

		protected void OnPinned()
		{
			if (Brush != null)
			{
				Brush.Pin();
				var db = Brush as DynamicBrush;
				if (db != null)
					db.AddPropertyListener(this);
			}
		}

		protected void OnUnpinned()
		{
			if (Brush != null)
			{
				Brush.Unpin();
				var db = Brush as DynamicBrush;
				if (db != null)
					db.RemovePropertyListener(this);
			}
		}

		public void Prepare(DrawContext dc, float2 canvasSize)
		{
			if (Brush != null)
				Brush.Prepare(dc, canvasSize);
		}
	}
}
