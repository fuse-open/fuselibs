using Uno;
using Fuse.Elements;
using Fuse.Triggers.Actions;

namespace Fuse.Physics
{
	/**
		Drops an element onto a target without dragging it.

		`Drop` does what releasing a dragged element over the target does: the @Dropped triggers of
		`Source` that accept `Target` pulse, the matching `Dropped` triggers of `Target` pulse and
		receive the `Data`, and `TargetHitAction="Snap"` moves the element to the target first.
		Nothing happens while `Target` is hidden or refuses the drop with `Accept="false"`, as when dragging.

		Use it to offer a way to move items that doesn't need dragging, for example buttons or a
		menu for users of screen readers or switch controls, who can't drag:

		```xml
		<Panel ux:Name="card" Width="120" Height="60" Color="#2196F3" Alignment="TopLeft">
			<Draggable />
			<Dropped To="done" Data="{item}" TargetHitAction="Snap" />
			<Button Text="Move to Done" Alignment="Bottom">
				<Clicked>
					<Drop Source="card" Target="done" />
				</Clicked>
			</Button>
		</Panel>
		<Panel ux:Name="done" Width="150" Height="150" Alignment="BottomRight" Color="#eee">
			<Dropped By="card" Handler="{moveToDone}" />
		</Panel>
		```

		`Source` must have a `Dropped` whose `To` is `Target`, or whose `ToTargetUxClass` matches it.

		@mount Physics
		@experimental
	*/
	public class Drop : TriggerAction
	{
		[WeakReference]
		Element _source;

		/** The element to drop. It must have a @Dropped that accepts `Target`. */
		public Element Source
		{
			get { return _source; }
			set { _source = value; }
		}

		[WeakReference]
		Element _target;

		/** The element to drop onto. */
		public Element Target
		{
			get { return _target; }
			set { _target = value; }
		}

		protected override void Perform(Node node)
		{
			var source = Source;
			var target = Target;
			if (source == null || target == null)
			{
				Fuse.Diagnostics.UserError("Drop needs both Source and Target", this);
				return;
			}

			if (!target.IsVisible || !Dropped.IsAccepted(target, source))
				return;

			var body = World.FindWorld(source).TryGetBody(source);
			for (var d = source.FirstChild<Dropped>(); d != null; d = d.NextSibling<Dropped>())
			{
				if (d.Accepts(target))
				{
					d.DropOn(body, source, target);
					return;
				}
			}

			Fuse.Diagnostics.UserError("Source has no Dropped that accepts Target", this);
		}
	}
}
