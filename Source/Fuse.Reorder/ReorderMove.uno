using Uno;

namespace Fuse.Gestures
{
	/**
		Moves an item of a @Reorder by a number of places, without dragging.

		It finds the nearest @Reorderable in its target or the target's ancestors, moves it by
		`Offset` places, clamped to the list (or to the items of its own `Each`), and raises
		`Reordered` on the @Reorder. The items slide to their new places once the data has changed.
		Use it for buttons, and to offer reordering to users of screen readers and switch controls.

		```xml
		<Panel Height="56">
			<Reorderable Value="{id}" />
			<Button Text="Up" Alignment="Right">
				<Clicked><ReorderMove Offset="-1" /></Clicked>
			</Button>
		</Panel>
		```
	*/
	public class ReorderMove : Fuse.Triggers.Actions.TriggerAction
	{
		/** How many places to move the item: negative to move it toward the start of the list. */
		public int Offset { get; set; }

		protected override void Perform(Node target)
		{
			for (var v = target as Visual ?? target.Parent; v != null; v = v.Parent)
			{
				var r = v.FirstChild<Reorderable>();
				if (r != null)
				{
					r.MoveBy(Offset);
					return;
				}
			}
			Fuse.Diagnostics.UserError("ReorderMove found no Reorderable", this);
		}
	}
}
