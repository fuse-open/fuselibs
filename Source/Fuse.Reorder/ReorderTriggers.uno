using Uno;

namespace Fuse.Gestures
{
	/**
		Active while the user drags the item it is in.

		Place it in the same element as the @Reorderable. It turns off when the item is released,
		before it has landed in its new place.

		```xml
		<Panel Height="56">
			<Reorderable Value="{id}" />
			<WhileReordering>
				<Scale Factor="1.03" Duration="0.1" />
			</WhileReordering>
		</Panel>
		```
	*/
	public class WhileReordering : Fuse.Triggers.Trigger
	{
		internal static void Set(Visual n, bool on)
		{
			for (var v = n.FirstChild<WhileReordering>(); v != null; v = v.NextSibling<WhileReordering>())
			{
				if (on)
					v.Activate();
				else
					v.Deactivate();
			}
		}
	}

	/**
		Active while any item of a @Reorder is being dragged.

		Place it in an item, next to its @Reorderable, or in the panel that has the @Reorder. Use it
		to show that the items can be moved, for example by showing their handles.
	*/
	public class WhileReorderActive : Fuse.Triggers.Trigger
	{
		internal static void Set(Visual n, bool on)
		{
			for (var v = n.FirstChild<WhileReorderActive>(); v != null; v = v.NextSibling<WhileReorderActive>())
			{
				if (on)
					v.Activate();
				else
					v.Deactivate();
			}
		}
	}

	/** Pulses when the user starts dragging the item it is in. Place it next to the @Reorderable. */
	public class ReorderStarted : Fuse.Triggers.Trigger
	{
		internal static void PulseIn(Visual n)
		{
			for (var v = n.FirstChild<ReorderStarted>(); v != null; v = v.NextSibling<ReorderStarted>())
				v.Pulse();
		}
	}

	/**
		Pulses when the user stops dragging the item it is in, whether or not the item moved.

		Place it next to the @Reorderable. It also pulses when the drag is cancelled.
	*/
	public class ReorderEnded : Fuse.Triggers.Trigger
	{
		internal static void PulseIn(Visual n)
		{
			for (var v = n.FirstChild<ReorderEnded>(); v != null; v = v.NextSibling<ReorderEnded>())
				v.Pulse();
		}
	}

	/**
		Active while an item dragged from another @Reorder of the same @Reorder.Group is over this one.

		Place it in the panel that has the @Reorder, or in an element around the @ScrollView of that
		panel, such as the column of a board. With `Refused="true"` it is active instead while the
		@Reorder doesn't accept the item, because its @Reorder.Accept is `false`.

		```xml
		<DockPanel>
			<Rectangle ux:Name="bg" Layer="Background" Color="#1e293b" />
			<ScrollView>
				<StackPanel>
					<Reorder Group="board" Key="{key}" Accept="{hasRoom}" Reordered="{moved}" />
					<Each Items="{cards}"><Card /></Each>
				</StackPanel>
			</ScrollView>
			<WhileReorderOver>
				<Change bg.Color="#334155" />
			</WhileReorderOver>
		</DockPanel>
		```
	*/
	public class WhileReorderOver : Fuse.Triggers.Trigger
	{
		/** Whether the trigger is active while the item is refused instead of accepted. Defaults to `false`. */
		public bool Refused { get; set; }

		internal static void Set(Visual first, Visual last, bool over, bool refused)
		{
			for (var n = first; n != null; n = n.Parent)
			{
				for (var v = n.FirstChild<WhileReorderOver>(); v != null; v = v.NextSibling<WhileReorderOver>())
				{
					if (over && v.Refused == refused)
						v.Activate();
					else
						v.Deactivate();
				}
				if (n == last)
					break;
			}
		}
	}
}
