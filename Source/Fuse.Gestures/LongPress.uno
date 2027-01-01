using Uno;
using Fuse.Input;
using Fuse.Triggers;

namespace Fuse.Gestures
{
	public class LongPressedArgs : CustomPointerEventArgs
	{
		public LongPressedArgs(PointerEventArgs args, Visual visual)
			: base(args, visual)
		{
		}
	}

	public delegate void LongPressedHandler(object sender, LongPressedArgs args);

	/** Triggers when a pointer is held down for a period of time.

		Moving the pointer away from where it was pressed cancels the long press.

		Being @LongPressed does not prevent other gestures, like @Clicked, from also triggering on the visual. Set `Exclusive="true"` to not trigger @Clicked when the pointer is released after a long press.
	*/
	public class LongPressed : ClickerTrigger
	{
		/**
		An *optional* JavaScript function to be called when the pointer is held down for a period of time.
		*/
		public event LongPressedHandler Handler;

		bool _isExclusive;
		/**
			Whether a long press prevents @Clicked from triggering on the same visual when the pointer is released.

			This must be set before the trigger is rooted. The default is `false`.
		*/
		public bool Exclusive { get; set; }

		protected override void OnRooted()
		{
			base.OnRooted();
			_isExclusive = Exclusive;
			if (_isExclusive)
				Clicker.ExclusiveLongPressCount++;
			Clicker.LongPressedEvent += OnLongPressed;
		}

		protected override void OnUnrooted()
		{
			Clicker.LongPressedEvent -= OnLongPressed;
			if (_isExclusive)
				Clicker.ExclusiveLongPressCount--;
			base.OnUnrooted();
		}

		void OnLongPressed(PointerEventArgs args, int count)
		{
			if (!Accept(args))
				return;

			Pulse();
			if (Handler != null)
				Handler(this, new LongPressedArgs(args, Parent));
		}
	}
}
