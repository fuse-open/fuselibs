using Uno;
using Uno.Platform;

using Fuse.Input;
using Fuse.Triggers;

namespace Fuse.Gestures
{
	/**
		Triggers when a pointer is pressed on a visual.
		As opposed to @Clicked or @Tapped, this trigger triggers immediately when a
		pointer is pressed on the visual. It does not wait for a pointer release or minimum
		amount of press time.
	*/
	public class Pressed : Fuse.Triggers.Trigger
	{
		protected override void OnRooted()
		{
			base.OnRooted();
			Pointer.Pressed.AddHandler(Parent, OnPressed);
		}

		protected override void OnUnrooted()
		{
			Pointer.Pressed.RemoveHandler(Parent, OnPressed);
			base.OnUnrooted();
		}

		void OnPressed(object s, object a)
		{
			Pulse();
		}
	}

	/** Active while at least one pointer is pressed on a visual.

		If `Capture` is `true` then this behaves more like a normal gesture and captures the pointer.
		Moving the pointer away from the element will cause the trigger to deactivate, but another visual will be prevented from capturing it.
		This should be used when you wish to track the same pressing status as a @Clicked gesture.

		# Example
		In this example, a panel will double in size when it is pressed:
		```xml
			<Panel Width="50" Height="50">
				<WhilePressed>
					<Scale Factor="2" Duration="0.2"/>
				</WhilePressed>
			</Panel>
		```
	*/
	public class WhilePressed : WhileTrigger
	{
		public bool Capture { get; set; }

		float2 _pressedPosition;
		/** Holds the initiall press-down position of the pointer that activated the trigger (read-only).

			This can be used with a `{SnapshotProperty}` binding to place things in response to the pointer position. If the trigger
			isn't active at the time of reading, this property returns `(0,0)`;

			This property does not emit changed events, it is only intended for snapshotting.

			This property is read-only. Writing to it does nothing.

			## Example
			```xml
				<Panel Color="Red">
					<WhilePressed ux:Name="wpGesture">
						<Rectangle ux:Name="rect" Alignment="TopLeft" Offset="{SnapshotProperty wpGesture.PressedPosition}" Width="20" Height="20" Color="White">
							<RemovingAnimation>
								<Change rect.Opacity="0" Duration="1" />
							</RemovingAnimation>
						</Rectangle>
					</WhilePressed>
				</Panel>
			```
		*/
		public float2 PressedPosition
		{
			get { return Clicker != null ? Clicker.PressedPosition : _pressedPosition; }

			// To make this visible to UX
			set {}
		}

		Clicker Clicker;

		PointerType _pointerType = (PointerType)0;
		public PointerType PointerType
		{
			get { return _pointerType; }
			set { _pointerType = value; }
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			if (Capture)
			{
				Clicker = Clicker.AttachClicker(Parent, GesturePriority.Normal);
				Clicker.PressingEvent += OnClickerPressing;
			}
			else
			{
				Pointer.Entered.AddHandler(Parent, OnPointerEntered);
				Pointer.Left.AddHandler(Parent, OnPointerLeft);
				Pointer.Pressed.AddHandler(Parent, CheckStatus);
				//global to ensure we get the up regardless of capture status
				Pointer.Released.AddGlobalHandler(CheckStatus);
				Parent.IsContextEnabledChanged += CheckStatus;
				_inside = false;
			}

			SetActive(false);
		}

		protected override void OnUnrooted()
		{
			if (Capture)
			{
				Clicker.PressingEvent -= OnClickerPressing;
				Clicker.Detach();
				Clicker = null;
			}
			else
			{
				Pointer.Entered.RemoveHandler(Parent, OnPointerEntered);
				Pointer.Left.RemoveHandler(Parent, OnPointerLeft);
				Pointer.Pressed.RemoveHandler(Parent, CheckStatus);
				Pointer.Released.RemoveGlobalHandler(CheckStatus);
				Parent.IsContextEnabledChanged -= CheckStatus;
			}

			base.OnUnrooted();
		}

		void OnClickerPressing(Fuse.Input.PointerEventArgs args, int count)
		{
			var q = PointerType == (PointerType)0 || PointerType == args.PointerType;
			var on = count > 0;
			if (q)
				SetActive(on);
		}

		bool _inside;
		void OnPointerEntered(object sender, object args)
		{
			_inside = true;
			CheckStatus(sender,args);
		}

		void OnPointerLeft(object sender, object args)
		{
			_inside = false;
			CheckStatus(sender,args);
		}

		void CheckStatus(object s, object a)
		{
			var ppa = a as PointerPressedArgs;
			if (ppa != null) { _pressedPosition = Parent.WindowToLocal(ppa.WindowPoint); }

			//TODO: PointerType?
			SetActive( _inside && Parent.IsContextEnabled && Pointer.IsPressed() );
		}
	}

	public class HoldPressArgs: CustomPointerEventArgs
	{
		public HoldPressArgs(Fuse.Input.PointerEventArgs args, Visual visual) : base(args,visual) {}
	}

	public delegate void HoldPressHandler(object sender, HoldPressArgs args);

	/** Triggers repeatedly while a pointer is held down on a @Visual.

		It triggers when the pointer is pressed, again after `Delay`, and then every `Repeat` seconds until the pointer is released. Set `MinRepeat` to repeat faster the longer the pointer is held.

		Moving the pointer off the visual pauses it, and moving back continues. It stops when the visual is disabled, when another gesture such as scrolling takes over, or when a @LongPressed on the same visual triggers.

		A @Clicked on the same visual also triggers when the pointer is released, so a button that uses `HoldPress` normally doesn't need one.

		# Example
		In this example, holding the panel calls the JavaScript function `increase` repeatedly, faster and faster:
		```xml
			<Panel Width="60" Height="60" Color="#F00">
				<HoldPress Handler="{increase}" Delay="0.5" Repeat="0.2" MinRepeat="0.05">
					<Scale Factor="1.2" Duration="0.05" />
				</HoldPress>
			</Panel>
		```
	*/
	public class HoldPress : Fuse.Gestures.ClickerTrigger
	{
		public event HoldPressHandler Handler;

		const double _scrollWait = 0.1;
		const double _speedUp = 0.85;

		bool _first = true;
		double _delay = 0.5;
		double _repeat = 0.5;

		bool _active, _running;
		int _triggerCount;
		double _pressTime, _nextTime, _interval;
		Fuse.Input.PointerEventArgs _args;

		/**
			Whether to trigger when the pointer is pressed, before waiting for `Delay`.

			Inside a @ScrollView this waits up to 0.1 seconds, so that it doesn't trigger when the user scrolls.

			The default is `true`.
		*/
		public bool First
		{
			get { return _first; }
			set { _first = value; }
		}

		/**
			How many seconds the pointer must be held before it starts repeating.
		*/
		public double Delay
		{
			get { return _delay; }
			set { _delay = value; }
		}

		/**
			The number of seconds between repeats. It triggers at most once per frame.
		*/
		public double Repeat
		{
			get { return _repeat; }
			set { _repeat = value; }
		}

		/**
			The shortest number of seconds between repeats.

			When this is lower than `Repeat`, each repeat comes a little sooner than the one before, until the time between them is `MinRepeat`.

			The default is `0`, which always repeats every `Repeat` seconds.
		*/
		public double MinRepeat { get; set; }

		protected override void OnRooted()
		{
			base.OnRooted();
			Clicker.PressingEvent += OnPressed;
		}

		protected override void OnUnrooted()
		{
			Clicker.PressingEvent -= OnPressed;
			_active = false;
			StopTimer();
			_args = null;
			base.OnUnrooted();
		}

		void OnPressed(Fuse.Input.PointerEventArgs args, int clickCount)
		{
			if (!Accept(args))
				return;
			_args = args;

			if (clickCount == 0)
			{
				StopTimer();
				if (_active && First && _triggerCount == 0 && args is PointerReleasedArgs && Parent.IsContextEnabled)
					DoPulse();
				return;
			}

			var now = Time.FrameTime;
			if (args is PointerPressedArgs)
			{
				_active = true;
				_triggerCount = 0;
				_interval = Repeat;
				_pressTime = now;
				_nextTime = now + (First ? (IsInsideScrollView() ? _scrollWait : 0) : Delay);
			}
			else if (_triggerCount > 0 || !First)
			{
				_nextTime = now + (_triggerCount > (First ? 1 : 0) ? _interval : Delay);
			}

			if (_active)
				StartTimer();
		}

		bool IsInsideScrollView()
		{
			for (var v = Parent; v != null; v = v.Parent)
			{
				if (v is INativeGestureParent)
					return true;
			}
			return false;
		}

		void StartTimer()
		{
			if (!_running)
			{
				UpdateManager.AddAction(Update);
				_running = true;
			}
		}

		void StopTimer()
		{
			if (_running)
			{
				UpdateManager.RemoveAction(Update);
				_running = false;
			}
		}

		void Update()
		{
			if (!Parent.IsContextEnabled)
			{
				_active = false;
				StopTimer();
				return;
			}

			if (Time.FrameTime >= _nextTime)
				DoPulse();
		}

		void DoPulse()
		{
			_triggerCount++;
			if (First && _triggerCount == 1)
			{
				_nextTime = _pressTime + Delay;
			}
			else
			{
				_nextTime += _interval;
				if (MinRepeat > 0 && _interval > MinRepeat)
					_interval = Math.Max(MinRepeat, _interval * _speedUp);
			}
			_nextTime = Math.Max(_nextTime, Time.FrameTime);

			Pulse();
			if (Handler != null)
				Handler(this, new HoldPressArgs(_args, Parent));
		}
	}
}
