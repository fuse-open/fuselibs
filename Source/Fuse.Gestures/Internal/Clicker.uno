using Uno;
using Uno.UX;
using Uno.Diagnostics;
using Fuse;
using Fuse.Input;

namespace Fuse.Gestures
{
	delegate void ClickerEventHandler(PointerEventArgs args, int count);

	public enum ClickerPointerIndex
	{
		//activates only on the primary pointer index
		Primary,
		//activates on any pointer index (only one activation per gesture at a time)
		Any,
	}

	public abstract class ClickerTrigger : Fuse.Triggers.Trigger
	{
		internal Clicker Clicker;
		protected override void OnRooted()
		{
			base.OnRooted();
			Clicker = Clicker.AttachClicker(Parent, GesturePriority);
		}

		protected override void OnUnrooted()
		{
			Clicker.Detach();
			Clicker = null;
			base.OnUnrooted();
		}

		ClickerPointerIndex _pointerIndex = ClickerPointerIndex.Primary;
		public ClickerPointerIndex PointerIndex
		{
			get { return _pointerIndex; }
			set { _pointerIndex = value; }
		}

		//As we have no signifiicance we can return a high priority, forcing other gestures to be sure they
		//recognize themselves before stealing from clicker.
		GesturePriority _gesturePriority = GesturePriority.Highest;
		/**
			Alters the priority of the click trigger.

			The highest of all priorities for clicked triggers on a node will be used as the priority, as they all share the same fundamental behaviour. You must therefore override all ClickerTrigger and WhileClickerTrigger GesturePriority's values to have a consistent behaviour.

			The default is `Highest`.
		*/
		public GesturePriority GesturePriority
		{
			get { return _gesturePriority; }
			set { _gesturePriority = value; }
		}

		protected bool Accept(PointerEventArgs args)
		{
			//in rare event combinations this might happen if an element is unrooted prior to gesture completion
			if (!IsRootingCompleted)
				return false;

			if (PointerIndex == ClickerPointerIndex.Any)
				return true;
			return args.IsPrimary;
		}
	}

	public abstract class WhileClickerTrigger : Fuse.Triggers.WhileTrigger
	{
		internal Clicker Clicker;
		protected override void OnRooted()
		{
			base.OnRooted();
			Clicker = Clicker.AttachClicker(Parent, GesturePriority);
		}

		protected override void OnUnrooted()
		{
			Clicker.Detach();
			Clicker = null;
			base.OnUnrooted();
		}

		GesturePriority _gesturePriority = GesturePriority.Highest;
		/**
			Alters the priority of the WhileClicker trigger.

			See the note on @ClickerTrigger.GesturePriority

			The default is `Highest`.
		*/
		public GesturePriority GesturePriority
		{
			get { return _gesturePriority; }
			set { _gesturePriority = value; }
		}
	}

	class Clicker : IGesture
	{
		public event ClickerEventHandler TappedEvent;
		public event ClickerEventHandler SingleTappedEvent;
		public event ClickerEventHandler ClickedEvent;
		public event ClickerEventHandler SingleClickedEvent;
		public event ClickerEventHandler LongPressedEvent;
		public event ClickerEventHandler PressingEvent;

		public int ExclusiveLongPressCount;

		float _maxTapDistanceMoved = 25;
		float _maxTapTimeHeld = 0.3f;
		float _maxDoubleInterval = 0.3f;
		float _longPressTimeout = 0.5f;

		GesturePriority _priority;

		int _attachCount = 1;
		Visual _visual;

		Clicker(Visual visual)
		{
			_visual = visual;
		}
		static readonly PropertyHandle _clickerProperty = Fuse.Properties.CreateHandle();
		static public Clicker AttachClicker(Visual elm, GesturePriority priority)
		{
			object v;
			if (elm.Properties.TryGet(_clickerProperty, out v))
			{
				var c = v as Clicker;
				c._priority = (GesturePriority)( Math.Max((int)c._priority, (int)priority));
				c._attachCount++;
				return c;
			}

			var nc = new Clicker(elm);
			nc._priority = priority;
			elm.Properties.Set(_clickerProperty, nc);
			nc.OnRooted();
			return nc;
		}

		public void Detach()
		{
			_attachCount--;
			if (_attachCount == 0)
			{
				OnUnrooted();
				_visual.Properties.Clear(_clickerProperty);
			}
		}

		Gesture _gesture;
		void OnRooted()
		{
			_gesture = Input.Gestures.Add( this, _visual, GestureType.Any );
		}

		void OnUnrooted()
		{
			_gesture.Dispose();
			_gesture = null;
			_pendingTap = null;
			_pendingClick = null;
			ReleaseUpdate();
		}

		float2 _startCoord;

		float2 _pressedPosition;
		internal float2 PressedPosition { get { return _pressedPosition; } }

		double _startTime;

		int _tapCount, _clickCount;
		double _lastUpTime;
		bool _maybeTap, _maybeLongPress;
		bool _ignoreClick;
		bool _isDown;
		PointerEventArgs _pendingTap, _pendingClick;
		bool _hasUpdate;
		bool _hovering;

		PointerEventArgs _lastArgs;

		GestureRequest IGesture.OnPointerPressed(PointerPressedArgs args)
		{
			_lastArgs = args;

			var delta = args.Timestamp - _lastUpTime;
			if (delta > _maxDoubleInterval)
			{
				FirePendingTap();
				FirePendingClick();
				_tapCount = 0;
				_clickCount = 0;
			}

			_pressedPosition = _visual.WindowToLocal(args.WindowPoint);
			_startCoord = args.WindowPoint;
			_startTime = args.Timestamp;
			_maybeTap = true;
			_maybeLongPress = true;
			_ignoreClick = false;
			_isDown = true;
			_lastArgs = args;
			return GestureRequest.Capture;
		}

		void IGesture.OnCaptureChanged(PointerEventArgs args, CaptureType how, CaptureType prev)
		{
			if (LongPressedEvent != null)
				RequireUpdate();

			if (PressingEvent != null)
				PressingEvent(args, 1);

			_hovering = true;
		}

		GestureRequest IGesture.OnPointerMoved(PointerMovedArgs args)
		{
			var distance = Vector.Length(args.WindowPoint - _startCoord);
			var deltaTime = args.Timestamp - _startTime;
			if (distance > _maxTapDistanceMoved || deltaTime > _maxTapTimeHeld)
				_maybeTap = false;
			if (distance > _maxTapDistanceMoved)
				_maybeLongPress = false;

			//give up capture if it can no longer be our gesture
			if (!NeedCapture())
				return GestureRequest.Cancel;

			var hoverNow = _visual.GetHitWindowPoint(args.WindowPoint) != null;
			if (hoverNow != _hovering)
			{
				if (PressingEvent != null)
					PressingEvent(args, hoverNow ? 1 : 0);
				_hovering = hoverNow;
			}

			_lastArgs = args;
			return GestureRequest.Capture;
		}

		bool NeedCapture()
		{
			return (_maybeTap && (TappedEvent != null || SingleTappedEvent != null)) ||
				ClickedEvent != null || SingleClickedEvent != null ||
				(_maybeLongPress && LongPressedEvent != null) ||
				PressingEvent != null;
		}

		GestureRequest IGesture.OnPointerReleased(PointerReleasedArgs args)
		{
			var deltaTime = args.Timestamp - _startTime;
			if (_maybeTap && deltaTime <= _maxTapTimeHeld)
			{
				_tapCount++;
				if (TappedEvent != null)
					TappedEvent(args, _tapCount);
				_pendingTap = _tapCount == 1 && SingleTappedEvent != null ? args : null;
				if (_pendingTap != null)
					RequireUpdate();
			}
			else
			{
				_tapCount = 0;
				FirePendingTap();
			}

			var hoverNow = _visual.GetHitWindowPoint(args.WindowPoint) != null;
			if (hoverNow && !_ignoreClick)
			{
				_clickCount++;
				if (ClickedEvent != null)
					ClickedEvent(args, _clickCount);
				_pendingClick = _clickCount == 1 && SingleClickedEvent != null ? args : null;
				if (_pendingClick != null)
					RequireUpdate();
			}
			else
			{
				_clickCount = 0;
				FirePendingClick();
			}

			if (_hovering && PressingEvent != null)
				PressingEvent(args, 0);
			_hovering = false;

			_lastUpTime = args.Timestamp;
			_lastArgs = args;
			return GestureRequest.Cancel;
		}

		void Update()
		{
			if (_isDown && _maybeLongPress && LongPressedEvent != null &&
				Time.FrameTime - _startTime > _longPressTimeout)
			{
				_maybeLongPress = false;
				_ignoreClick = ExclusiveLongPressCount > 0;
				LongPressedEvent(_lastArgs, 0);
				StopPressing();
			}

			if (!_isDown && HasPending && Time.FrameTime - _lastUpTime > _maxDoubleInterval)
			{
				FirePendingTap();
				FirePendingClick();
			}

			if (!HasPending && !(_isDown && _maybeLongPress && LongPressedEvent != null))
				ReleaseUpdate();
		}

		bool HasPending { get { return _pendingTap != null || _pendingClick != null; } }

		void FirePendingClick()
		{
			var args = _pendingClick;
			_pendingClick = null;
			if (args != null && SingleClickedEvent != null)
				SingleClickedEvent(args, 1);
		}

		void FirePendingTap()
		{
			var args = _pendingTap;
			_pendingTap = null;
			if (args != null && SingleTappedEvent != null)
				SingleTappedEvent(args, 1);
		}

		void DoneCapture()
		{
			_isDown = false;
			if (!HasPending)
				ReleaseUpdate();
			StopPressing();
		}

		void StopPressing()
		{
			if (_hovering && PressingEvent != null)
				PressingEvent(_lastArgs, 0);
			_hovering = false;
		}

		void RequireUpdate()
		{
			if (_hasUpdate)
				return;
			_hasUpdate = true;
			UpdateManager.AddAction(Update);
		}

		void ReleaseUpdate()
		{
			if (_hasUpdate)
			{
				UpdateManager.RemoveAction(Update);
				_hasUpdate = false;
			}
		}

		void IGesture.OnLostCapture(bool forced)
		{
			DoneCapture();
			if (forced)
			{
				_tapCount = 0;
				_clickCount = 0;
			}
		}

		GesturePriorityConfig IGesture.Priority
		{
			get
			{
				return new GesturePriorityConfig(
					GesturePriority.Highest,
					//0 will prevent it from ever getting a hard capture
					0 );
			}
		}
	}
}
