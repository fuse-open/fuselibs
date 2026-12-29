using Uno;
using Uno.UX;

using Fuse.Elements;
using Fuse.Input;
using Fuse.Scripting;
using Fuse.Triggers;
using Fuse.Internal;

namespace Fuse.Gestures.Internal
{
	delegate void TwoFingerEventHandler();
	delegate void TwoFingerZoomHandler(float factor);
	delegate void TwoFingerRotateHandler(float angle);
	delegate void TwoFingerTransformedHandler(InteractiveTransform target);
	delegate float2 TwoFingerMoveFilter(float2 move);

	sealed class TwoFinger : IGesture
	{
		float _keyZoomRangeUp = 200;
		float _keyZoomRangeDown = 100;
		float _startThresholdDistance = 20;

		int _attachCount = 1;
		Visual _node;

		TwoFinger(Visual n)
		{
			_node = n;
		}

		bool _allowKeyControl = true;
		bool _allowSingleTouch = false;

		/* used for pan gesture to enable translating element using just one finger */
		public bool SingleTouch
		{
			get
			{
				return _allowSingleTouch;
			}
			set
			{
				if (value != _allowSingleTouch)
				{
					_allowSingleTouch = value;
				}
			}
		}

		static readonly PropertyHandle _property = Fuse.Properties.CreateHandle();
		static public TwoFinger Attach(Visual n)
		{
			object v;
			if (n.Properties.TryGet(_property, out v))
			{
				var t = v as TwoFinger;
				t._attachCount++;
				return t;
			}

			var nt = new TwoFinger(n);
			n.Properties.Set(_property, nt);
			nt.OnRooted();
			return nt;
		}

		public void Detach()
		{
			_attachCount--;
			if (_attachCount == 0)
			{
				OnUnrooted();
				_node.Properties.Clear(_property);
			}
		}

		Gesture _gesture;
		void OnRooted()
		{
			_gesture = Input.Gestures.Add( this, _node, GestureType.Multi );
		}

		void OnUnrooted()
		{
			_gesture.Dispose();
			_gesture = null;
		}

		public event TwoFingerEventHandler Started;
		public event TwoFingerEventHandler Ended;
		public event TwoFingerZoomHandler Zoomed;
		public event TwoFingerRotateHandler Rotated;
		public event TwoFingerEventHandler Translated;
		public event TwoFingerTransformedHandler Transformed;

		public TwoFingerMoveFilter SingleTouchFilter;

		public float2 WindowCenter { get; private set; }
		public double Timestamp { get; private set; }
		public bool IsForcedEnd { get; private set; }

		public void NotifyTransformed(InteractiveTransform target)
		{
			if (Transformed != null)
				Transformed(target);
		}

		void IGesture.OnLostCapture(bool forced)
		{
			_point[0].Down = _point[1].Down = -1;
			_mode = Mode.None;
			if (_begun)
			{
				_begun = false;
				IsForcedEnd = forced;
				if (Ended != null)
					Ended();
			}
		}

		class Point
		{
			public int Down = -1;
			public float2 Start, Current;
			public float2 WindowStart, WindowCurrent;

			public void Restart()
			{
				Start = Current;
				WindowStart = WindowCurrent;
			}
		}
		Point[] _point = new[]{ new Point(), new Point() };

		enum Mode
		{
			None,
			Single,
			Double,
			KeyZoom,
			KeyPan,
		}
		Mode _mode = Mode.None;

		Mode CurrentMode
		{
			get
			{
				if (_point[0].Down == -1)
					return Mode.None;
				if (_point[1].Down != -1)
					return Mode.Double;
				if (_allowKeyControl && Keyboard.IsKeyPressed(Uno.Platform.Key.ControlKey))
					return Mode.KeyZoom;
				if (_allowSingleTouch)
					return Mode.Single;
				if (_allowKeyControl && Keyboard.IsKeyPressed(Uno.Platform.Key.ShiftKey))
					return Mode.KeyPan;
				return Mode.None;
			}
		}

		void UpdateMode()
		{
			var mode = CurrentMode;
			if (mode == _mode)
				return;
			_mode = mode;
			if (_begun)
				Restart();
		}

		void Restart()
		{
			_point[0].Restart();
			_point[1].Restart();
			UpdateCenter();
			if (Started != null)
				Started();
		}

		void UpdateCenter()
		{
			switch (_mode)
			{
				case Mode.Single:
				case Mode.KeyPan:
					WindowCenter = _point[0].WindowCurrent;
					break;
				case Mode.Double:
					WindowCenter = (_point[0].WindowCurrent + _point[1].WindowCurrent) / 2;
					break;
				case Mode.KeyZoom:
					WindowCenter = _point[0].WindowStart;
					break;
			}
		}

		GestureRequest IGesture.OnPointerPressed(PointerPressedArgs args)
		{
			if (_point[1].Down != -1)
				return GestureRequest.Ignore;

			return GestureRequest.Capture;
		}

		GesturePriorityConfig IGesture.Priority
		{
			get { return new GesturePriorityConfig( GesturePriority.Normal, Significance ); }
		}

		float Significance
		{
			get
			{
				var move = _point[0].WindowCurrent - _point[0].WindowStart;
				switch (_mode)
				{
					case Mode.None:
						return 0;
					case Mode.Double:
						return Vector.Length(move) + Vector.Length(_point[1].WindowCurrent - _point[1].WindowStart);
					case Mode.Single:
						if (SingleTouchFilter != null)
							move = SingleTouchFilter(move);
						break;
				}
				return Vector.Length(move);
			}
		}

		bool _begun;
		void IGesture.OnCaptureChanged( PointerEventArgs args, CaptureType type, CaptureType prev )
		{
			if (PointFromArgs(args) == null)
			{
				var p = _point[0].Down == -1 ? _point[0] : _point[1];
				p.Down = args.PointIndex;
				SetCurrent(p, args);
				_point[0].Restart();
				_point[1].Restart();
				UpdateMode();
			}

			if (CaptureTypeHelper.BecameHard(prev,type))
			{
				_begun = true;
				Timestamp = args.Timestamp;
				Restart();
			}
		}

		void SetCurrent(Point p, PointerEventArgs args)
		{
			p.WindowCurrent = args.WindowPoint;
			p.Current = FromWindow(args.WindowPoint);
		}

		float2 FromWindow(float2 p)
		{
			if(_node.Parent == null)
				return p;
			//use parent on the assumption that element itself might be moving/transforming
			return _node.Parent.WindowToLocal(p);
		}

		Point PointFromArgs(PointerEventArgs args)
		{
			if (args.PointIndex == _point[0].Down)
				return _point[0];
			if (args.PointIndex == _point[1].Down)
				return _point[1];
			return null;
		}

		GestureRequest IGesture.OnPointerMoved(PointerMovedArgs args)
		{
			var p = PointFromArgs(args);
			if (p == null)
				return GestureRequest.Cancel;

			UpdateMode();
			SetCurrent(p, args);
			Timestamp = args.Timestamp;

			if (_begun)
				Emit();

			return GestureRequest.Capture;
		}

		void Emit()
		{
			float scale = 1;
			float angle = 0;

			if (_mode == Mode.Double)
			{
				var start = _point[0].Start - _point[1].Start;
				var current = _point[0].Current - _point[1].Current;
				scale = Math.Max(1, Vector.Length(current)) / Math.Max(1, Vector.Length(start));
				angle = Math.Atan2(current.Y, current.X) - Math.Atan2(start.Y, start.X);
			}
			else if (_mode == Mode.KeyZoom)
			{
				var l = _point[0].Current - _point[0].Start;
				scale = l.Y < 0 ? (-l.Y / _keyZoomRangeUp + 1) :
					(_keyZoomRangeDown / (_keyZoomRangeDown + l.Y));
				if (Math.Abs(l.X) + Math.Abs(l.Y) > 10)
					angle = Math.Atan2(l.Y < 0 ? l.Y : -l.Y, l.Y < 0 ? l.X : -l.X) + Math.PIf/2;
			}

			UpdateCenter();

			if (Zoomed != null)
				Zoomed(scale);
			if (Rotated != null)
				Rotated(angle);
			if (Translated != null)
				Translated();
		}

		GestureRequest IGesture.OnPointerReleased(PointerReleasedArgs args)
		{
			Timestamp = args.Timestamp;
			var p = PointFromArgs(args);
			if (p == null || _point[1].Down == -1 || !_begun || (!_allowSingleTouch && Translated != null))
				return GestureRequest.Cancel;

			if (p == _point[0])
			{
				_point[0] = _point[1];
				_point[1] = p;
			}
			p.Down = -1;
			UpdateMode();
			return GestureRequest.Ignore;
		}
	}

}
