using Uno;
using Uno.UX;
using Uno.Collections;
using Fuse.Elements;
using Fuse.Input;

namespace Fuse.Physics
{
	public enum Axis2D
	{
		XY,
		X,
		Y
	}

	/**
		Lets the user move its parent element with a finger or the mouse.

		Add `<Draggable />` to an element and the element follows the pointer while it is pressed.
		When the pointer is released the element keeps the speed it had and slows down with friction,
		so a quick swipe throws the element. The resting position is kept in @Translation, relative to
		where layout placed the element.

		The element follows the pointer also when it, or one of its ancestors, is scaled or rotated.

		## Limiting the movement

		* @Axis locks the movement to the X or Y axis.
		* @Bounds keeps the element inside another element. The element is moved back inside when the
		  bounds element changes size.
		* `Physics.Friction` on the dragged element sets how quickly a throw slows down. The default
		  is `0.05`. Use a higher value to stop sooner, `0` to keep it moving.

		```xml
		<Panel ux:Name="area" Width="300" Height="300">
			<Rectangle Width="60" Height="60" Color="#2196F3" Alignment="TopLeft" Physics.Friction="0.1">
				<Draggable Bounds="area" />
			</Rectangle>
		</Panel>
		```

		## Starting the drag

		* A drag starts as soon as the pointer moves. Inside a @ScrollView that scrolls in the same
		  direction, set @HoldDuration so that a quick swipe scrolls and a press and hold picks the
		  element up.
		* @Handle limits where a drag can start, for example to a grip icon. The whole element moves.

		In this list a task is picked up by holding its grip, and can be dragged out of the list onto a
		`DoneZone`, a `ux:Class` of drop targets elsewhere on the screen:

		```xml
		<ScrollView>
			<StackPanel>
				<Each Items="{tasks}">
					<Panel Height="56" Color="#fff">
						<Text Value="{title}" Margin="16,0" Alignment="CenterLeft" />
						<Panel ux:Name="grip" Width="48" Alignment="Right">
							<Text Value="=" Alignment="Center" />
						</Panel>
						<Draggable Handle="grip" HoldDuration="0.3" DrawOnTop="true" />
						<Dropped ToTargetUxClass="DoneZone" TargetMissAction="Return" />
					</Panel>
				</Each>
			</StackPanel>
		</ScrollView>
		```

		## Dragging out of a ScrollView

		An element is drawn inside its ancestors, so a @ScrollView, or any element with `ClipToBounds`,
		cuts it off at its edge, and elements declared before it are drawn over it. Set @DrawOnTop to
		draw the element above everything else from the start of the drag until it comes to rest.

		The element still belongs to its place in the tree. Once it comes to rest it is drawn inside its
		ancestors again, so if it was left outside the @ScrollView it is clipped away. After a drop
		onto a target outside, move the item in your data, for example from one list to another. Use
		`TargetMissAction="Return"` on @Dropped to send it back when it misses.

		## Reacting to a drag

		* @WhileDragging is active while the user is dragging the element.
		* @DragStarted pulses when a drag begins, @DragEnded when it ends. A tap that does not move the
		  pointer far enough to start a drag pulses neither.
		* @WhileDraggingOver, @WhileDroppingBy and @Dropped react to the element being dragged over,
		  or dropped onto, another element.

		## Moving the element from code

		Set @Translation to move the element. This also stops any throw that is still in motion, so it
		can be used to snap the element back:

		```xml
		<Rectangle Width="60" Height="60" Color="#2196F3">
			<Draggable ux:Name="drag" />
		</Rectangle>
		<Button Text="Reset" Alignment="Bottom">
			<Clicked>
				<Set drag.Translation="0,0" />
			</Clicked>
		</Button>
		```

		## Notes

		* Only one finger drags an element at a time. Other fingers pressed on the same element are
		  ignored until the first one is released.
		* Removing the element while it is being dragged ends the drag. @DragEnded pulses, but
		  @Dropped does not.
		* Users of screen readers or switch controls can't drag. Offer another way to do the same
		  thing, such as a button that uses the @Drop action.
		* The physics simulation only runs while something is moving. Once every element has come to
		  rest, and every @PointAttractor and @Spring has stopped pulling, it stops until the next drag,
		  until @Translation changes, or until the layout of a dragged element, its @Bounds, an
		  attractor or a spring end changes. A custom @ForceField keeps the simulation running.

		@mount Physics
	*/
	public class Draggable : Behavior, IRule, IIdleRule, IGesture
	{
		Body _body;
		Gesture _gesture;

		float2 _translation;

		/**
			The offset of the element from its layout position, in the parent's coordinates.

			Updated while the element is dragged or thrown. Setting it moves the element right away and
			stops any throw still in motion.
		*/
		[UXOriginSetter("SetTranslation")]
		public float2 Translation
		{
			get { return _translation; }
			set { SetTranslation(value, null); }
		}

		static Selector _translationName = "Translation";
		public void SetTranslation(float2 value, IPropertyListener origin)
		{
			if (_translation != value)
			{
				_translation = value;
				OnPropertyChanged(_translationName);
			}
		}

		[WeakReference]
		Element _bounds;

		/**
			Keeps the dragged element inside this element.

			The element can't be dragged or thrown past the edges of `Bounds`, and is moved back inside
			if `Bounds` or the element is laid out again.
		*/
		public Element Bounds
		{
			get { return _bounds; }
			set
			{
				if (_bounds == value)
					return;
				if (_body != null && _bounds != null)
					_bounds.Placed -= OnPlaced;
				_bounds = value;
				if (_body != null)
				{
					if (_bounds != null)
						_bounds.Placed += OnPlaced;
					_body.World.Wake();
				}
			}
		}

		void OnPlaced(object sender, PlacedArgs args)
		{
			if (_body != null)
				_body.World.Wake();
		}

		/**
			Sets the draggable behavior to be locked to a single axis.
			Can be set to X, Y or XY (the default, unconstrained)
		*/
		public Axis2D Axis { get; set; }

		[WeakReference]
		Element _handle;

		/**
			The element the user presses to drag.

			By default the whole element is the drag area. Set `Handle` to an element, such as a grip
			icon, to start drags only from there. The whole element still moves.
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
					_unrooting = true;
					_gesture.Dispose();
					_unrooting = false;
					_gesture = Input.Gestures.Add(this, GestureTarget, GestureType.Multi);
				}
			}
		}

		/**
			How long, in seconds, the pointer must be held still before a drag can start.

			Defaults to `0`: the drag starts as soon as the pointer moves. Set it, for example to `0.4`,
			for elements inside a @ScrollView that scrolls in the same direction. A quick swipe then
			scrolls, and the user presses and holds to pick the element up. The drag starts when the
			time has passed, so @WhileDragging and @DragStarted react before the pointer moves.
		*/
		public float HoldDuration { get; set; }

		/**
			Whether the element is drawn above all other content while it is dragged.

			Defaults to `false`. When `true`, the element is drawn on top of everything else and is not
			clipped by its ancestors from the start of a drag until it has come to rest, and while a
			@Drop action, `Snap` or `Return` moves it. It can then be dragged out of a @ScrollView or
			any element with `ClipToBounds`. It is drawn with its own opacity and effects, but without
			those of its ancestors. A @NativeViewHost still clips the native views inside it to its own
			bounds.
		*/
		public bool DrawOnTop { get; set; }

		/**
			How the drop target under the dragged element is found.

			Defaults to `Overlap`: a target counts when the dragged element overlaps it, and with several
			targets the one with the largest overlap wins. With `Pointer`, a target counts when the
			finger or mouse is over its visible part, and with several targets the smallest one under
			the pointer wins. `AreaThreshold` is then ignored. `Pointer` suits large dragged elements
			and small or tightly packed targets, where the user expects the drop to happen where they
			point.

			It applies to @WhileDraggingOver and @Dropped in the dragged element. The target is picked
			where the pointer is released, and @WhileDraggingOver turns off when the drag ends.
		*/
		public DragTargetMode TargetMode { get; set; }

		/**
			The name of a group of draggable elements that can be dragged together.

			When the user drags an element whose @Selected is `true`, every other element with the same
			`Group` and `Selected="true"` moves along with it. @GroupLayout sets whether they keep their
			distance to the dragged one or gather under it. They scale and rotate around the same point
			as the dragged element, and are drawn and thrown with it. @WhileDragging is active in all of
			them and @WhileFollowing only in the ones that move along, while @DragStarted and @DragEnded
			pulse only in the dragged one.

			On release, the dragged element decides what happens. When it is dropped onto a target, each
			moved element whose own @Dropped accepts the target is dropped onto it too, and the target's
			`Handler` is called once per element, with `args.groupIndex` and `args.groupSize`. The
			`TargetHitAction` of the dragged element's `Dropped` applies to all of them. Elements that
			can't be dropped there move back. When the dragged element misses every target, they all
			follow its `TargetMissAction`.

			```xml
			<Panel ux:Class="MailRow" Height="56">
				<Draggable Group="mail" Selected="{selected}" DrawOnTop="true" />
				<Dropped ToTargetUxClass="Folder" Data="{id}" TargetMissAction="Return" TargetHitAction="Return" />
			</Panel>
			```

			Dragging an element that isn't selected moves only that element.
		*/
		public string Group
		{
			get { return _group; }
			set
			{
				_group = value;
				UpdateGrouped();
			}
		}

		string _group;
		bool _inGroup;

		void UpdateGrouped()
		{
			var on = _body != null && _group != null;
			if (on == _inGroup)
				return;
			_inGroup = on;
			if (on)
				_grouped.Add(this);
			else
				_grouped.Remove(this);
		}

		/** Whether this element moves along when another selected element of the same @Group is dragged. */
		public bool Selected { get; set; }

		/**
			How the other selected elements of the @Group are placed while this element is dragged.

			Defaults to `Keep`: they move by the same amount as this element and keep their distance to
			it. With `Stack` they slide under this element, each one @StackOffset further than the one
			above it, and are drawn below it. Set @DrawOnTop on them so that they are not clipped on the
			way. Use @WhileFollowing in the other elements to change how they look while they move along.

			```xml
			<Draggable Group="mail" Selected="{selected}" GroupLayout="Stack" StackOffset="0,6" DrawOnTop="true" />
			```
		*/
		public DragGroupLayout GroupLayout { get; set; }

		float2 _stackOffset = float2(0, 6);

		/**
			The distance, in points, between each element of a stack when @GroupLayout is `Stack`.

			Defaults to `0,6`: each element sits 6 points lower than the one above it.
		*/
		public float2 StackOffset
		{
			get { return _stackOffset; }
			set { _stackOffset = value; }
		}

		int _stackIndex;
		const float StackSpeed = 14;

		static List<Draggable> _grouped = new List<Draggable>();
		List<Draggable> _followers;
		Draggable _leader;

		internal IList<Draggable> Followers { get { return _followers; } }

		internal Body Body { get { return _body; } }

		bool _hasPointer;

		internal bool HasPointer
		{
			get { return _leader != null ? _leader._hasPointer : _hasPointer; }
		}

		internal float2 PointerWindowPosition
		{
			get { return _leader != null ? _leader._point.Current.XY : _point.Current.XY; }
		}

		Visual GestureTarget
		{
			get { return _handle != null ? (Visual)_handle : Parent; }
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			_point = new Point();
			_forceMotion = float3(0);
			_body = Body.Pin(Parent);
			_body.World.AddRule(this);

			_gesture = Input.Gestures.Add(this, GestureTarget, GestureType.Multi);
			UpdateGrouped();

			_placedElement = Parent as Element;
			if (_placedElement != null)
				_placedElement.Placed += OnPlaced;
			if (_bounds != null)
				_bounds.Placed += OnPlaced;
		}

		Element _placedElement;

		protected override void OnUnrooted()
		{
			if (_placedElement != null)
				_placedElement.Placed -= OnPlaced;
			_placedElement = null;
			if (_bounds != null)
				_bounds.Placed -= OnPlaced;
			_unrooting = true;
			_gesture.Dispose();
			_gesture = null;
			_unrooting = false;
			StopHold();
			SetOnTop(false);
			if (_leader != null)
			{
				if (_leader._followers != null)
					_leader._followers.Remove(this);
				StopFollowing();
			}
			_hasPointer = false;

			_body.World.RemoveRule(this);
			_body.Unpin();
			_body = null;
			UpdateGrouped();
			_forceMotion = float3(0);
			base.OnUnrooted();
		}

		float3 GetPointerPosition(Fuse.Input.PointerEventArgs args)
		{
			return float3(args.WindowPoint, 0);
		}

		float3 ToMotionSpace(float3 windowPoint)
		{
			var space = Parent != null ? Parent.Parent : null;
			if (space == null)
				return windowPoint;
			return float3(space.WindowToLocal(windowPoint.XY), 0);
		}

		bool _hasLock;

		class Point {
			public int Down = -1;
			public float3 Start, Current, Previous;
		}

		Point _point = new Point();

		GesturePriorityConfig IGesture.Priority
		{
			get
			{
				var moved = _point.Current - _point.Start;
				switch (Axis)
				{
					case Axis2D.X: moved.Y = 0; break;
					case Axis2D.Y: moved.X = 0; break;
				}
				float sig = _point.Down == -1 ? 0f : Vector.Length(moved);
				if (HoldDuration > 0 && !_hasLock)
					sig = _holdReady ? 100f : 0f;

				return new GesturePriorityConfig( GesturePriority.Low, sig );
			}
		}

		void IGesture.OnLostCapture(bool forced)
		{
			_point.Down = -1;
			StopHold();
			_holdReady = false;
			EndDrag();
		}

		bool _holdReady;
		bool _holdWaiting;
		double _pressTime;
		PointerEventArgs _lastArgs;

		void StartHold(PointerEventArgs args)
		{
			_holdReady = false;
			_pressTime = Time.FrameTime;
			_lastArgs = args;
			if (!_holdWaiting)
			{
				UpdateManager.AddAction(HoldUpdate);
				_holdWaiting = true;
			}
		}

		void StopHold()
		{
			_lastArgs = null;
			if (_holdWaiting)
			{
				UpdateManager.RemoveAction(HoldUpdate);
				_holdWaiting = false;
			}
		}

		void HoldUpdate()
		{
			if (_point.Down == -1 || _gesture == null)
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

		bool _onTop;

		void SetOnTop(bool on)
		{
			if (_onTop == on)
				return;
			var element = Parent as Element;
			if (element == null)
				return;
			_onTop = on;
			if (on)
				Element.AddDrawOnTop(element);
			else
				Element.RemoveDrawOnTop(element);
		}

		bool _unrooting;

		void EndDrag()
		{
			if (!_hasLock)
				return;
			_hasLock = false;
			_body.ReleasePointer();
			if (_followers != null)
			{
				foreach (var f in _followers)
					f.StopFollowing();
			}
			_body.UnlockMotion(!_unrooting);
			WhileDragging.End(_body.Visual);
			if (_hasPointer)
			{
				_hasPointer = false;
				if (TargetMode == DragTargetMode.Pointer)
					DraggableTrigger.DragEnded(_body.Visual);
			}
			if (_followers != null)
			{
				if (_unrooting)
				{
					foreach (var f in _followers)
						f._body.AnimateTo(float2(0));
				}
				_followers = null;
			}
		}

		void StartFollowers()
		{
			if (Group == null || !Selected)
				return;
			foreach (var d in _grouped)
			{
				if (d == this || d._body == null || !d.Selected || d.Group != Group || d._hasLock)
					continue;
				if (!d._body.TryFollow(this))
					continue;
				d._leader = this;
				d._forceMotion = float3(0);
				d._body.SetPivot(_body.Pivot);
				if (_followers == null)
					_followers = new List<Draggable>();
				_followers.Add(d);
				d._stackIndex = GroupLayout == DragGroupLayout.Stack ? _followers.Count : 0;
				WhileDragging.Begin(d._body.Visual);
				WhileFollowing.Begin(d._body.Visual);
			}
			if (_followers == null)
				return;
			for (int i = _followers.Count - 1; i >= 0; i--)
			{
				var d = _followers[i];
				if (d.DrawOnTop)
					d.SetOnTop(true);
			}
		}

		void StopFollowing()
		{
			if (_leader == null)
				return;
			_leader = null;
			_stackIndex = 0;
			if (_body != null)
			{
				_body.StopFollowing();
				WhileDragging.End(_body.Visual);
				WhileFollowing.End(_body.Visual);
			}
		}

		void Follow(float3 current, float3 previous)
		{
			var delta = ToMotionSpace(current) - ToMotionSpace(previous);
			switch (Axis)
			{
				case Axis2D.X:
					delta.Y = 0;
					break;
				case Axis2D.Y:
					delta.X = 0;
					break;
			}
			_forceMotion += delta;
		}


		GestureRequest IGesture.OnPointerPressed(PointerPressedArgs args)
		{
			if (_point.Down > -1) {
				return GestureRequest.Cancel;
			}

			_point.Down = args.PointIndex;
			_point.Current = _point.Start = _point.Previous = GetPointerPosition(args);
			if (HoldDuration > 0)
				StartHold(args);

			return GestureRequest.Capture;
		}

		GestureRequest IGesture.OnPointerReleased(PointerReleasedArgs args)
		{
			StopHold();
			EndDrag();
			return GestureRequest.Cancel;
		}

		void IGesture.OnCaptureChanged(PointerEventArgs args, CaptureType type, CaptureType prev )
		{
			if (CaptureTypeHelper.BecameHard(prev, type))
			{
				_hasLock = _body.TryLockMotion(this);

				if (!_hasLock) return;

				_body.World.Wake();

				_point.Down = args.PointIndex;
				_point.Current = GetPointerPosition(args);
				_hasPointer = true;

				_body.SetPointerPosition(_point.Start);

				WhileDragging.Begin(_body.Visual);
				StartFollowers();
				if (DrawOnTop)
					SetOnTop(true);
			}
		}


		float3 _forceMotion;

		GestureRequest IGesture.OnPointerMoved(PointerMovedArgs args)
		{
			_point.Current = GetPointerPosition(args);

			if (HoldDuration > 0 && !_hasLock && !_holdReady)
			{
				_lastArgs = args;
				if (Vector.Length(_point.Current - _point.Start) > Gesture.HardCaptureSignificanceThreshold)
				{
					StopHold();
					return GestureRequest.Cancel;
				}
				return GestureRequest.Capture;
			}

			if (_hasLock) {
				var delta = ToMotionSpace(_point.Current) - ToMotionSpace(_point.Previous);
				if (_followers != null)
				{
					foreach (var f in _followers)
						f.Follow(_point.Current, _point.Previous);
				}
				_point.Previous = _point.Current;

				switch(Axis)
				{
					case Axis2D.X:
						delta.Y = 0;
						break;
					case Axis2D.Y:
						delta.X = 0;
						break;
				}

				_forceMotion += delta;
				_body.World.Wake();
			}

			return GestureRequest.Capture;
		}

		void IRule.Update(double deltaTime, World world)
		{
			_body.Move(_forceMotion);
			if (deltaTime > 0)
				_body.ApplyForce(_forceMotion*0.3f / (float)deltaTime);
			if (_leader != null && _stackIndex > 0 && _leader._body != null)
				_body.MoveToward(_leader._body.PivotWindowPosition + _leader.StackOffset * _stackIndex,
					Math.Min(1f, (float)deltaTime * StackSpeed));
			_body.ConstrainToBounds(Bounds);

			_forceMotion = float3(0);

			if (DrawOnTop && !_onTop && _body.HasGoal)
				SetOnTop(true);
			else if (_onTop && !_hasLock && _body.IsAtRest)
				SetOnTop(false);
		}

		bool IIdleRule.IsIdle
		{
			get { return _forceMotion.X == 0 && _forceMotion.Y == 0 && _forceMotion.Z == 0 && !_onTop; }
		}
	}

	/** How the other selected elements of a @Draggable group are placed while one is dragged. */
	public enum DragGroupLayout
	{
		/** They move by the same amount as the dragged element and keep their distance to it. */
		Keep,
		/** They gather under the dragged element, each one @Draggable.StackOffset from the one above. */
		Stack
	}

	/** How @Draggable finds the drop target. */
	public enum DragTargetMode
	{
		/** The target the dragged element overlaps the most. */
		Overlap,
		/** The smallest target under the pointer. */
		Pointer
	}

	/**
		Active while the element is being dragged.

		It activates when the pointer has moved far enough to start the drag and deactivates when the
		pointer is released, before the element has stopped moving.

		@examples Docs/WhileDragging.md
	*/
	public class WhileDragging : Fuse.Triggers.Trigger
	{
		internal static void Begin(Visual n)
		{
			for (var v = n.FirstChild<WhileDragging>(); v != null; v = v.NextSibling<WhileDragging>())
				v.Activate();
		}

		internal static void End(Visual n)
		{
			for (var v = n.FirstChild<WhileDragging>(); v != null; v = v.NextSibling<WhileDragging>())
				v.Deactivate();
		}
	}

	/**
		Active while the element moves along with another selected element of its @Draggable.Group.

		It is not active in the element the user drags. Use it to give the elements that move along
		their own look, for example to fade them or tilt them in a stack.

		```xml
		<Panel ux:Name="row" Height="56">
			<Draggable Group="mail" Selected="{selected}" DrawOnTop="true" />
			<WhileFollowing>
				<Change row.Opacity="0.7" Duration="0.15" />
			</WhileFollowing>
		</Panel>
		```
	*/
	public class WhileFollowing : Fuse.Triggers.Trigger
	{
		internal static void Begin(Visual n)
		{
			for (var v = n.FirstChild<WhileFollowing>(); v != null; v = v.NextSibling<WhileFollowing>())
				v.Activate();
		}

		internal static void End(Visual n)
		{
			for (var v = n.FirstChild<WhileFollowing>(); v != null; v = v.NextSibling<WhileFollowing>())
				v.Deactivate();
		}
	}
}