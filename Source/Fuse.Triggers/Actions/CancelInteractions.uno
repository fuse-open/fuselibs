using Uno;

namespace Fuse.Triggers.Actions
{
	/**
		@mount Trigger Actions
	*/
	public class CancelInteractions : TriggerAction
	{
		[WeakReference]
		Visual _target;
		public Visual Target
		{
			get { return _target; }
			set { _target = value; }
		}

		protected override void Perform(Node target)
		{
			var t = Target ?? target.FindByType<Visual>();
			if (t != null)
				t.CancelInteractions();
		}
	}
}