## Lists, rows and grids

`Reorder` works in any panel whose items have a @Reorderable. It finds the new place of a dragged
item from the laid out rectangles of the items, so it does not depend on the kind of panel:

* a vertical `StackPanel` gives a list, and items move up and down;
* a horizontal `StackPanel` gives a row, and items move sideways;
* a `WrapPanel` gives a grid, and items move freely. Its items may have different sizes: while an
  item is dragged, the others flow into the rows they will have after the move;
* a `Grid`, or another panel that lays items out in two directions, also gives a grid, but its
  items must have the same size, because each item moves into the place of its neighbour.

Right-to-left layouts, such as a `WrapPanel` with `FlowDirection="RightToLeft"`, work too.

```xml
<WrapPanel Alignment="Top">
	<Reorder Reordered="{moved}" />
	<Each Items="{tiles}" IdentityKey="id" Reuse="Frame">
		<Panel Width="100" Height="100" Margin="4">
			<Reorderable Value="{id}" HoldDuration="0.3" />
			<Rectangle Layer="Background" CornerRadius="12" Color="{color}" />
		</Panel>
	</Each>
</WrapPanel>
```

`Axis` limits the directions a dragged item can move in. By default an item of a list only moves
along the list, and an item of a grid moves in both directions.

## Applying the move

Nothing in the data changes while an item is dragged. When it is released in a new place, the
`Reordered` handler gets:

* `from`: the index of the item in the data;
* `to`: the index the item has once the move is done;
* `value`: the @Reorderable.Value of the item.

Apply the move with `removeAt(from)` followed by `insertAt(to, item)`. If the handler does nothing,
or changes the data in another way, the items slide to the places the data gives them within a
second.

Move the item in the data in the handler itself, before any slow work. When the new order has to be
saved on a server, change the data first and move the item back if saving fails. If the data only
changes after the server answers, and that takes more than a second, the items first slide back to
their old places and then jump to the new ones.

The data may change while an item is dragged, for example when new items arrive. The dragged item
stays under the finger, and `from` and `to` are the indexes at the moment it is released. If the
dragged item itself is removed from the data, the drag ends and `Reordered` is not raised.

`from` and `to` are indexes in the data of the `Each` that made the items, also when `Offset` and
`Limit` show only part of the data. Without an `Each` they count the items with a @Reorderable, in
order.

Set `IdentityKey` on the `Each`, together with `Reuse="Frame"` or `Recycle="true"`. The `Each` then
keeps the same item when it is removed and inserted again, so the item does not flash or lose its
state when the data changes.

## Inside a ScrollView

When the panel is in a @ScrollView that scrolls the same way as the items move, a swipe on an item
must still scroll. Set one of these on the @Reorderable:

* `Handle` to start a drag only from part of the item, such as a grip icon;
* `HoldDuration` to start a drag only after a press and hold.

While an item is dragged near the edge of the @ScrollView, the @ScrollView scrolls, so the item can
be moved past the visible part of the list. `AutoScroll`, `AutoScrollEdge` and `AutoScrollSpeed`
control this. The dragged item stays inside the visible part of the @ScrollView, or inside the
panel when there is no @ScrollView.

The dragged item is drawn above everything else, so it is not clipped by the @ScrollView or hidden
by the items next to it. Set `DrawOnTop="false"` on the @Reorderable to turn this off.

## Long lists

With `Each Recycle="true"` only the rows near the visible part of the @ScrollView exist. The
dragged row is kept while the list scrolls under it, so it can be moved any distance, and the
other rows are still created and removed as the list scrolls. Use `IdentityKey`, so the row is
moved rather than recreated when the data changes.

## Rows that don't move

A row made by an `Each` without a @Reorderable, such as a section header from another template,
can't be dragged, but the other rows move past it and it slides aside to make room, like an item
whose @Reorderable has `Enabled="false"`.

An element without a @Reorderable that is not made by an `Each`, such as a header placed between
the items, separates them: items move only among the items on their own side of it.

## Several Each in one panel

When the panel has several `Each`, an item only moves among the items of its own `Each`, and
`from` and `to` are indexes in its data. Items next to each other that are not made by an `Each`
move among themselves.

## Between panels

Give several `Reorder`s the same @Group to let items move from one panel to another, like cards
between the columns of a board. Each `Reorder` gets a @Key that tells the columns apart.

```xml
<JavaScript>
	var Observable = require("FuseJS/Observable");
	var columns = [
		{ key: "todo", name: "To do", cards: Observable({ id: "a", title: "Write notes" }) },
		{ key: "done", name: "Done", cards: Observable() }
	];

	function find(key) {
		return columns.filter(function(c) { return c.key === key; })[0];
	}

	function moved(args) {
		var source = find(args.source).cards, target = find(args.target).cards;
		var card = source.getAt(args.from);
		source.removeAt(args.from);
		target.insertAt(args.to, card);
	}

	module.exports = { columns: columns, moved: moved };
</JavaScript>
<ScrollView AllowedScrollDirections="Horizontal">
	<StackPanel Orientation="Horizontal" ItemSpacing="8">
		<Each Items="{columns}">
			<DockPanel Width="170">
				<Text Dock="Top" Value="{name}" />
				<ScrollView>
					<StackPanel ItemSpacing="8">
						<Reorder Group="board" Key="{key}" Reordered="{moved}" />
						<Each Items="{cards}" IdentityKey="id" Reuse="Frame">
							<Panel Height="64" Color="#fff">
								<Reorderable Value="{id}" HoldDuration="0.25" />
								<Text Value="{title}" Margin="10" />
							</Panel>
						</Each>
					</StackPanel>
				</ScrollView>
			</DockPanel>
		</Each>
	</StackPanel>
</ScrollView>
```

* While an item is dragged over another panel of the group, its own panel closes the gap and the
  other panel makes room where it will go. The other panel can be a list, a row, a grid or a
  `WrapPanel`, and can be empty. Over its own panel, or outside all of them, the item moves as usual.
* The panel under the pointer is found by its @ScrollView, or by the panel itself when it has none,
  so a column takes the item anywhere in its visible part.
* When the item is released over another panel, `Reordered` is raised once, on the `Reorder` of the
  panel it was dropped on. `source` and `target` are the @Key of the two `Reorder`s, `from` is the
  index in the source data and `to` the index in the target data. For a move inside one panel
  `source` and `target` are both its own @Key, so one handler can do both.
* The new item in the target panel starts where the dragged item was released and slides into its
  place. It is recognised by its @Reorderable.Value, so bind `Value` to a key that stays the same
  when the item moves, such as its id. Without a `Value`, the first item that appears in the panel
  after the drop is taken to be the new one.
* Set `Accept="false"` on a `Reorder`, for example when a column is full, to refuse items from
  other panels. The panel then doesn't make room, and the item returns home when it is released.
* The dragged item can move in both directions, and @Reorderable.DrawOnTop, `true` by default,
  keeps it above the other panels. Use `HoldDuration` so that a swipe still scrolls the columns
  and the board.
* While the item is over a panel, the @ScrollView of that panel and the ones around it, such as
  the board, scroll when the pointer is near their edges.
* @WhileReorderOver is active in the panel under the dragged item, and in the elements up to its
  @ScrollView's parent, such as the column. With `Refused="true"` it is active while the panel
  doesn't accept the item.
* @WhileReorderActive is active in all the panels of the group during a drag.

## Showing the state

* @WhileReordering is active in the item that is dragged. Use it to lift or highlight the item.
* @WhileReorderActive is active in every item, and in the panel, while any item is dragged. Use it
  to show that the items can be moved.
* @ReorderStarted and @ReorderEnded pulse when a drag starts and ends.

```xml
<DockPanel Height="56">
	<Rectangle ux:Name="background" Layer="Background" Color="#fff" />
	<Reorderable Value="{id}" Handle="grip" />
	<WhileReordering>
		<Scale Factor="1.03" Duration="0.12" />
		<Change background.Color="#e0f2fe" Duration="0.12" />
	</WhileReordering>
	<Panel ux:Name="grip" Dock="Left" Width="44" HitTestMode="LocalBounds">
		<Text Value="=" Alignment="Center" />
	</Panel>
	<Text Value="{title}" Alignment="CenterLeft" />
</DockPanel>
```

## Without dragging

@ReorderMove moves an item by a number of places and raises `Reordered`, as if it was dragged.
Use it for buttons, and to offer reordering to users of screen readers and switch controls.

```xml
<Button Text="Move up">
	<Clicked><ReorderMove Offset="-1" /></Clicked>
</Button>
```

Set `Enabled="false"` on the `Reorder` to stop all moves, for example outside an edit mode, or on
a single @Reorderable to keep that item from being dragged. Other items still move past it.
