`WhileDragging` is active while the user is dragging an element that has a @Draggable. Use it to show that
the element has been picked up: lift it with a shadow, scale it, bring it to the front or dim the rest of
the screen.

## When it is active

* It activates once the pointer has moved far enough to start the drag. Pressing the element without moving
  does not activate it. Use @WhilePressed for feedback on the press itself. With `HoldDuration` set on the
  `Draggable`, it activates when the pointer has been held for that long, before it moves.
* It deactivates when the pointer is released, when another gesture takes over, or when the element is
  removed. If the element was thrown, it deactivates right away while the element is still sliding.
* Place it in the same element as the `Draggable`. A `WhileDragging` in a child element, or in another
  element, is not activated. To animate other elements, give them a `ux:Name` and target them from the
  `WhileDragging`, as in the examples below.

Like other triggers, its animators play forward when it activates and backward when it deactivates. Use
`Duration`, `DurationBack` and easing to control how the element is picked up and put down.

## Rotate while dragging

This rectangle rotates while it is being dragged and bounces back when it is released:

```xml
<Panel>
	<Rectangle Color="Blue" Width="50" Height="100">
		<Draggable />
		<WhileDragging>
			<Rotate Degrees="90" Duration="0.8"
				Easing="BounceOut" EasingBack="BounceIn" />
		</WhileDragging>
	</Rectangle>
</Panel>
```

## Pick up a card

`WhilePressed` gives feedback as soon as the card is touched. `WhileDragging` lifts it further once it
moves:

```xml
<Panel>
	<Panel ux:Name="card" Width="160" Height="100" Alignment="TopLeft" Margin="20">
		<Rectangle Layer="Background" Color="#fff" CornerRadius="8" />
		<Shadow ux:Name="shadow" Distance="1" Size="2" Color="#0004" />
		<Text Value="Drag me" Alignment="Center" />
		<Draggable />
		<WhilePressed>
			<Scale Factor="0.97" Duration="0.1" />
		</WhilePressed>
		<WhileDragging>
			<Scale Factor="1.05" Duration="0.15" Easing="QuadraticOut" />
			<Change shadow.Distance="8" Duration="0.15" />
			<Change shadow.Size="16" Duration="0.15" />
			<Change shadow.Color="#0006" Duration="0.15" />
		</WhileDragging>
	</Panel>
</Panel>
```

## Bring the dragged item to the front

Elements are drawn in the order they are declared, the first one on top. In a list, an item dragged over the
items declared before it would slide under them. Raise its `ZOffset` while it is dragged to keep it on top:

```xml
<JavaScript>
	module.exports = {
		items: [ { title: "One" }, { title: "Two" }, { title: "Three" } ]
	};
</JavaScript>
<StackPanel ItemSpacing="8" Margin="20">
	<Each Items="{items}">
		<Panel ux:Name="item" Height="56" Color="#e3f2fd">
			<Text Value="{title}" Alignment="CenterLeft" Margin="16,0" />
			<Draggable Axis="Y" />
			<WhileDragging>
				<Change item.ZOffset="1" />
				<Change item.Color="#bbdefb" Duration="0.1" />
			</WhileDragging>
		</Panel>
	</Each>
</StackPanel>
```

## Change other elements during the drag

A `WhileDragging` can animate any named element. Here the rest of the screen fades and a drop zone appears
while the photo is being dragged:

```xml
<Panel>
	<Panel ux:Name="photo" Width="120" Height="120" Alignment="TopLeft" Margin="20" Color="#ff7043">
		<Draggable />
		<WhileDragging>
			<Change content.Opacity="0.4" Duration="0.2" />
			<Change trash.Opacity="1" Duration="0.2" />
			<Move Target="trash" Y="-20" Duration="0.2" Easing="BackOut" />
		</WhileDragging>
	</Panel>
	<Panel ux:Name="trash" Width="80" Height="80" Alignment="BottomCenter" Margin="40"
		Color="#e53935" Opacity="0">
		<Text Value="Delete" Alignment="Center" Color="#fff" />
	</Panel>
	<StackPanel ux:Name="content" Alignment="Bottom" Margin="20">
		<Text Value="Other content" />
	</StackPanel>
</Panel>
```

`trash` is declared after `photo`, so the photo is drawn on top of it when it is dragged over it.

## Slider thumb

`Axis` and `Bounds` turn a `Draggable` into a slider thumb. `WhileDragging` enlarges the thumb while the
user holds it:

```xml
<Panel ux:Name="track" Height="40" Margin="20">
	<Rectangle Layer="Background" Height="4" Color="#ccc" CornerRadius="2" />
	<Circle ux:Name="thumb" Width="24" Height="24" Alignment="Left" Color="#1e88e5">
		<Draggable Axis="X" Bounds="track" />
		<WhileDragging>
			<Scale Factor="1.4" Duration="0.1" />
			<Change thumb.Color="#1565c0" Duration="0.1" />
		</WhileDragging>
	</Circle>
</Panel>
```

## Combine with drag events and drop triggers

`WhileDragging` covers the time of the drag. To run code when it begins or ends, use @DragStarted and
@DragEnded. To react to where the element is dropped, use @WhileDraggingOver and @Dropped.

```xml
<JavaScript>
	var Observable = require("FuseJS/Observable");
	var status = Observable("Idle");
	module.exports = {
		status: status,
		started: function() { status.value = "Dragging"; },
		ended: function(args) { status.value = "Dropped at " + args.position; }
	};
</JavaScript>
<Panel>
	<Text Value="{status}" Alignment="Top" Margin="20" />
	<Panel ux:Name="box" Width="80" Height="80" Color="#43a047">
		<Draggable />
		<DragStarted Handler="{started}" />
		<DragEnded Handler="{ended}" />
		<WhileDragging>
			<Change box.Opacity="0.7" Duration="0.1" />
		</WhileDragging>
		<WhileDraggingOver Target="target" DeactivateOnDrop="true">
			<Change box.Color="#fdd835" Duration="0.1" />
		</WhileDraggingOver>
		<Dropped To="target" TargetMissAction="Return" />
	</Panel>
	<Panel ux:Name="target" Width="120" Height="120" Alignment="BottomCenter" Margin="40" Color="#ddd" />
</Panel>
```
