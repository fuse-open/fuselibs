using Uno;
using Uno.UX;
using Fuse.Elements;
using Fuse.Input;

namespace Fuse.Gestures
{
	/**
		Makes its parent element an item that can be dragged to a new place in a @Reorder.

		Place it in each item of a panel that has a @Reorder, usually inside an `Each`. See @Reorder
		for a full example.

		* @Value is the item's key, passed back to the `Reordered` handler.
		* @Handle limits where a drag can start, for example to a grip icon. The whole item moves.
		* @HoldDuration starts a drag only after a press and hold, so that a quick swipe still
		  scrolls a @ScrollView that scrolls the same way.
		* @WhileReordering, @ReorderStarted and @ReorderEnded react to the item being dragged.

		@mount Gestures
	*/
	public class Reorderable : Behavior, IGesture
	{
		/** The item's key, passed to the `Reordered` handler of the @Reorder as `value`. */
		public string Value
		{
			get { return _value; }
			set
			{
				if (_value == value)
					return;
				_value = value;
				if (_reorder != null && IsRootingCompleted)
					_reorder.ItemValueChanged(this);
			}
		}
		string _value;

		bool _enabled = true;
		/** Whether the item can be dragged. Other items still move past it. Defaults to `true`. */
		public bool Enabled
		{
			get { return _enabled; }
			set { _enabled = value; }
		}

		bool _drawOnTop = true;
		/**
			Whether the item is drawn above all other content while it is dragged and until it has
			landed. Defaults to `true`, so the item isn't hidden by its neighbours or clipped by a
			@ScrollView.
		*/
		public bool DrawOnTop
		{
			get { return _drawOnTop; }
			set { _drawOnTop = value; }
		}

		/**
			How long, in seconds, the pointer must be held still before a drag can start.

			Defaults to `0`: the drag starts as soon as the pointer moves.
		*/
		public float HoldDuration { get; set; }

		[WeakReference]
		Element _handle;

		/**
			The element the user presses to drag.

			By default the whole item is the drag area. The whole item still moves.
		*/
		public Element Handle
		{
			get { return _handle; }
			set
			{
				if (_handle == value)
					return;
				_handle = value;
				if (_gesture != null)
				{
					_gesture.Dispose();
					_gesture = Input.Gestures.Add(this, GestureTarget, GestureType.Multi);
				}
			}
		}

		Gesture _gesture;

		internal Element Item { get { return Parent as Element; } }

		Reorder _reorder;

		internal Reorder Reorder
		{
			get
			{
				var item = Parent;
				var container = item != null ? item.Parent : null;
				if (_reorder != null && _reorder.Parent == container && _reorder.IsRootingCompleted)
					return _reorder;
				var found = container != null ? container.FirstChild<Reorder>() : null;
				_reorder = IsRootingStarted ? found : null;
				return found;
			}
		}

		Visual GestureTarget
		{
			get { return _handle != null ? (Visual)_handle : Parent; }
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			_down = -1;
			_gesture = Input.Gestures.Add(this, GestureTarget, GestureType.Multi);
			_reorder = Reorder;
			if (_reorder != null)
				_reorder.ItemAdded(this);
		}

		protected override void OnUnrooted()
		{
			StopHold();
			var r = _reorder;
			_reorder = null;
			if (r != null)
				r.ItemRemoved(this);
			_dragging = false;
			_gesture.Dispose();
			_gesture = null;
			base.OnUnrooted();
		}

		internal void MoveBy(int offset)
		{
			var r = Reorder;
			if (r == null)
			{
				Fuse.Diagnostics.UserError("Reorderable needs a Reorder in the panel that holds its item", this);
				return;
			}
			r.MoveBy(this, offset);
		}

		int _down = -1;
		float2 _start, _current, _startLocal;
		bool _dragging;
		bool _holdReady;
		bool _holdWaiting;
		Action _holdUpdate;
		double _pressTime;
		PointerEventArgs _lastArgs;

		bool CanStart
		{
			get
			{
				if (!_enabled)
					return false;
				var r = Reorder;
				return r != null && r.Enabled && !r.IsDragging;
			}
		}

		GesturePriorityConfig IGesture.Priority
		{
			get
			{
				float sig = _down == -1 ? 0f : Vector.Length(_current - _start);
				if (HoldDuration > 0 && !_dragging)
					sig = _holdReady ? 100f : 0f;
				return new GesturePriorityConfig(GesturePriority.Low, sig);
			}
		}

		GestureRequest IGesture.OnPointerPressed(PointerPressedArgs args)
		{
			if (_down > -1 || !CanStart)
				return GestureRequest.Cancel;
			_down = args.PointIndex;
			_start = _current = args.WindowPoint;
			var item = Parent as Visual;
			var container = item != null ? item.Parent : null;
			_startLocal = container != null ? container.WindowToLocal(_start) : _start;
			if (HoldDuration > 0)
				StartHold(args);
			return GestureRequest.Capture;
		}

		GestureRequest IGesture.OnPointerMoved(PointerMovedArgs args)
		{
			_current = args.WindowPoint;
			if (HoldDuration > 0 && !_dragging && !_holdReady)
			{
				_lastArgs = args;
				if (Vector.Length(_current - _start) > Gesture.HardCaptureSignificanceThreshold)
				{
					StopHold();
					return GestureRequest.Cancel;
				}
				return GestureRequest.Capture;
			}
			if (_dragging)
			{
				var r = Reorder;
				if (r != null)
					r.MoveDrag(this, _current);
			}
			return GestureRequest.Capture;
		}

		GestureRequest IGesture.OnPointerReleased(PointerReleasedArgs args)
		{
			StopHold();
			EndDrag(false);
			return GestureRequest.Cancel;
		}

		void IGesture.OnCaptureChanged(PointerEventArgs args, CaptureType type, CaptureType prev)
		{
			if (!CaptureTypeHelper.BecameHard(prev, type) || _dragging)
				return;
			var r = Reorder;
			if (r == null || !CanStart)
				return;
			_current = args.WindowPoint;
			_dragging = r.BeginDrag(this, _startLocal, _current);
			if (_dragging)
				r.MoveDrag(this, _current);
		}

		void IGesture.OnLostCapture(bool forced)
		{
			_down = -1;
			StopHold();
			_holdReady = false;
			EndDrag(true);
		}

		void EndDrag(bool cancelled)
		{
			_down = -1;
			_holdReady = false;
			if (!_dragging)
				return;
			_dragging = false;
			var r = Reorder;
			if (r != null)
				r.EndDrag(this, cancelled);
		}

		void StartHold(PointerEventArgs args)
		{
			_holdReady = false;
			_pressTime = Time.FrameTime;
			_lastArgs = args;
			if (!_holdWaiting)
			{
				if (_holdUpdate == null)
					_holdUpdate = HoldUpdate;
				UpdateManager.AddAction(_holdUpdate);
				_holdWaiting = true;
			}
		}

		void StopHold()
		{
			_lastArgs = null;
			if (_holdWaiting)
			{
				UpdateManager.RemoveAction(_holdUpdate);
				_holdWaiting = false;
			}
		}

		void HoldUpdate()
		{
			if (_down == -1 || _gesture == null)
			{
				StopHold();
				return;
			}
			if (Time.FrameTime - _pressTime < HoldDuration)
				return;
			var args = _lastArgs;
			StopHold();
			_holdReady = true;
			_gesture.RequestCapture(args);
		}
	}
}
