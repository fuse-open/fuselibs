using Uno;
using Uno.Collections;
using Uno.Collections.EnumerableExtensions;
using Uno.Graphics;
using Uno.UX;

namespace Fuse.Drawing
{
	/**
		The base of the brushes that color a shape from a list of @GradientStops.

		@see LinearGradient
		@see RadialGradient
		@see AngularGradient
	*/
	public abstract class GradientBrush: DynamicBrush, IPropertyListener
	{
		static Selector _stopsName = "Stops";
		static Selector _stopOffsetName = "Offset";
		static Selector _stopColorName = "Color";
		static Selector _interpolationName = "Interpolation";

		void IPropertyListener.OnPropertyChanged(PropertyObject sender, Selector property)
		{
			if (property == _stopOffsetName || property == _stopColorName)
			{
				_invalid = true;
			}
			OnPropertyChanged(_stopsName);
		}

		RootableList<GradientStop> _stops = new RootableList<GradientStop>();

		static GradientStop[] _emptySortedStops = new GradientStop[0];
		public GradientStop[] SortedStops { get { return ToArray(_stops) ?? _emptySortedStops; } }

		[UXContent]
		public IList<GradientStop> Stops { get { return _stops; } }

		LinearGradientInterpolation _interpolation = LinearGradientInterpolation.Linear;
		/**
			Defines how the colors are interpolatied between the points.

			The default is `Linear`.
		*/
		public LinearGradientInterpolation Interpolation
		{
			get { return _interpolation; }
			set
			{
				if (_interpolation == value)
					return;

				_interpolation = value;
				OnPropertyChanged(_interpolationName);
			}
		}

		static int SelectOffset(GradientStop a, GradientStop b)
		{
			return (int)Math.Sign(a.Offset - b.Offset);
		}

		/**
			Check to ensure that stops are in the right order. If they are not, throw an exception, as the code assumes they are ordered correctly.
		*/
		static void ValidateStopsSorted(IList<GradientStop> stops)
		{
			for (int i = 1; i < stops.Count; ++i)
			{
				if (stops[i].Offset < stops[i - 1].Offset)
					throw new Exception(String.Format("Gradient stop offsets must be in order! Expected something bigger or equal to {0}, but got {1}!", stops[i - 1].Offset, stops[i].Offset));
			}
		}

		void OnAdded(GradientStop gs)
		{
			gs.AddPropertyListener(this);
			_invalid = true;

			if (IsPinned)
			{
				OnPropertyChanged(_stopsName);
				ValidateStopsSorted(_stops);
			}
		}

		void OnRemoved(GradientStop gs)
		{
			gs.RemovePropertyListener(this);
			_invalid = true;

			if (IsPinned)
				OnPropertyChanged(_stopsName);
		}

		internal GradientBrush()
		{
		}

		protected override void OnPinned()
		{
			base.OnPinned();
			_stops.RootSubscribe(OnAdded, OnRemoved);
		}

		static GradientBrush()
		{
			_gradientSize = Math.Min( 1028, texture2D.MaxSize );
		}

		static int _gradientSize = 256;

		//public for `draw`
		public framebuffer _gradientBuffer;
		public float2 _gradientStart;
		bool _invalid = true;
		protected override void OnPrepare(DrawContext dc, float2 canvasSize)
		{
			if (_gradientBuffer == null)
			{
				_gradientBuffer = FramebufferPool.Lock( int2(_gradientSize,1), Format.RGBA8888, false );
				_invalid = true;
			}

			if (_invalid)
			{
				_gradientStart = LinearGradientDrawable.Singleton.FillBuffer(dc, this, _gradientBuffer);
				_invalid = false;
			}
		}

		protected override void OnUnpinned()
		{
			_stops.RootUnsubscribe();

			if (_gradientBuffer != null)
			{
				FramebufferPool.Release(_gradientBuffer);
				_gradientBuffer = null;
				_invalid = true;
			}

			base.OnUnpinned();
		}
	}
}
