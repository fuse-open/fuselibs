# Drag and Drop Showcase

A Fuse app that uses every part of the drag and drop API in five realistic screens. It is meant for
testing the API by hand on a phone or emulator. Every drag, drop and physics event is written to the
log at the top of the screen and to the console with a `[DND]` prefix.

## Building

It builds against the packages in this repository's `Source` folder, through the `.unoconfig` at
the repository root. Run `uno doctor Source` from the repository root after changing fuselibs. On
real devices, nested native views also need the native touch and ScrollView fixes (#1575 and
#1576).

```
uno build android . --run
uno build ios . --run
uno build dotnet . --run
```

## Screens

### Board

A Kanban board with To do, Doing and Done columns and a trash zone.

- Press and hold a card (`HoldDuration="0.3"`), then drag it to another column. A quick swipe scrolls
  the column instead.
- The card is drawn above the other columns while it moves (`DrawOnTop`), tilts and grows while
  dragged (`WhileDragging`), and the column under it lights up (`WhileDraggingOver`,
  `WhileDroppingBy` with `DeactivateOnDrop`).
- Cards have two `Dropped` triggers, one for columns (`ToTargetUxClass`, `AreaThreshold="0.3"`) and
  one for the trash. The card drops only onto the target it overlaps most and returns only when it
  misses both.
- On a hit, the card goes back to its place (`TargetHitAction="Return"`) and the column's `Dropped`
  handler moves it in JavaScript using `args.source` (the card) and `args.target` (the column), so a
  card dropped on its own column just goes back. Cards dropped on the trash snap into it first
  (`TargetHitAction="Snap"`).
- Doing takes at most 4 cards. Its `Dropped` has `Accept="{hasRoom}"`, so a full column refuses
  cards: it turns red (`WhileDroppingBy Refused="true"`), the card's tag turns red
  (`WhileDraggingOver Refused="true"`), and the card goes back.
- `+ Task` adds cards, so the long column can be scrolled and dragged from.

### Shop

A product grid with a cart bar, a wishlist zone and a coupon.

- Hold a product (`HoldDuration="0.25"`) and drag it onto the cart or the wishlist. The tile shrinks
  while dragged and goes back to the grid after the drop (`TargetHitAction="Return"`), so a product
  can be added several times, like a copy.
- The cart and wishlist are found by class (`ToTargetUxClass`) and receive the product id as `Data`.
- Products use `TargetMode="Pointer"`: the drop goes to whatever is under the finger, even when the
  large tile overlaps the cart more than the small wishlist circle.
- Sold out products are refused by the cart. A `DragStarted` handler sets `cartAccepts`, which the
  cart's `Dropped Accept` is bound to; the cart turns red and says so while a sold out product is
  over it. The wishlist still takes them.
- Drag the coupon onto the cart. It carries `Data="{couponCode}"` with `DataTranferMode="Move"`, so a
  second drop finds the code already used.
- The cart total is computed in JavaScript from the received ids.

### Inbox

A long mail list inside a `ScrollView` with Archive, Snooze and Delete zones at the bottom.

- Drag a mail only by its grip (`Handle="grip"`). Swiping the rest of the row scrolls the list, and a
  tap opens the mail.
- While the row is dragged it shrinks to 0.4 and is drawn above the list (`DrawOnTop`), and the
  native list stops scrolling.
- Each row has three `Dropped` triggers with `AreaThreshold="0.4"` and a `Callback` each, so the drop
  is handled on the source side.
- The A, S and D buttons on each row run a `Drop` action that flies the row to the zone without a
  drag.
- Tap the circle on a row to select it. Rows use `Draggable Group="mail" Selected="{selected}"`, so
  dragging one selected row moves every selected row, and dropping files all of them, each through
  its own `Dropped`.
- The "Layout" button switches `GroupLayout` between `Stack`, where the other selected rows gather
  under the dragged one (`StackOffset="0,5"`), and `Keep`, where they keep their distance. A
  `WhileFollowing` fades the rows that move along.

### Sorter

A shape sorter with a circle, a square, a diamond and a bar.

- The diamond piece and its slot are rotated, the square slot is scaled to 0.75, and the bar slot is
  half hidden below a shelf with `ClipToBounds`.
- A piece snaps into its slot only when it overlaps enough (`AreaThreshold`) and goes back otherwise.
  The hidden half of the bar slot does not count, and the bar snaps to the visible half.
- `Hide circle slot` hides the circle slot; drops onto it are then ignored.
- `Solve` places every piece with `Drop` actions. `Reset` sets `Draggable.Translation` back to 0.
- `Placed` counts each piece once.

### Physics

- A ball and a magnet with a `PointAttractor`. `EnteredForceField` and `ExitedForceField` log when
  the ball crosses the field edge, and `InForceFieldAnimation` turns it red and smaller near the
  center.
- Two balls joined by a `Spring`. A spring pulls on both ends, so both balls move.
- A puck with low `Physics.Friction` that slides after a flick and stays inside the arena (`Bounds`).
- A slider knob that only moves along X (`Axis="X"`) within the slider (`Bounds`), with `DragEnded`.

## Manual test checklist

Run through this on both Android and iOS.

- [ ] Board: hold and drag a card to another column; it snaps in and the counts update
- [ ] Board: drag a card halfway between two columns; it lands in the one it overlaps most
- [ ] Board: drop a card onto the trash; it is deleted
- [ ] Board: drop a card on empty space; it flies back
- [ ] Board: a quick swipe on a card scrolls the column and does not pick the card up
- [ ] Board: the dragged card is drawn above the other columns and is not clipped
- [ ] Board: fill Doing to 4/4, then drag another card over it; Doing and the card's tag turn red,
      and the card goes back on release
- [ ] Shop: hold a big product tile, point at the wishlist while the tile covers the cart, release;
      it goes to the wishlist
- [ ] Shop: drag a sold out product over the cart; the cart turns red and nothing is added
- [ ] Shop: drag a product to the cart twice; the cart shows two items and the tile returns each time
- [ ] Shop: drag a product to the wishlist
- [ ] Shop: drop the coupon on the cart, then again; the second drop reports it as used
- [ ] Inbox: drag a mail by its grip to each zone; the counts update
- [ ] Inbox: swipe a mail outside the grip; the list scrolls and nothing is dragged
- [ ] Inbox: while dragging a mail, the list does not scroll under it
- [ ] Inbox: tap a mail; it opens
- [ ] Inbox: select three mails, drag one onto Archive; all three move together and are archived
- [ ] Inbox: with mails selected, drag an unselected mail; only that one moves
- [ ] Inbox: with Layout Stack, the selected mails stack under the dragged one; with Keep they stay lined up
- [ ] Inbox: press A, S or D on a row; the row flies to that zone above the list
- [ ] Sorter: drag each piece into its slot, including the rotated diamond grabbed near a corner;
      the piece stays under the finger and snaps in
- [ ] Sorter: drop a piece onto the wrong slot; it goes back
- [ ] Sorter: drop the bar on the hidden part of its slot; it goes back
- [ ] Sorter: hide the circle slot and press Solve; the circle stays put
- [ ] Sorter: drop a placed piece back into its slot; `Placed` does not go up
- [ ] Physics: opening the page logs no magnet events
- [ ] Physics: drag the ball near the magnet; it is pulled in, turns red and logs entered;
      drag it out and it logs left
- [ ] Physics: pull one spring ball; both balls move and settle
- [ ] Physics: flick the puck; it slides and stops at the arena edge
- [ ] Physics: drag the slider knob up and sideways; it only moves along the track

## Notes

- By default a drop goes to the target the dragged element overlaps most. An element that is scaled
  down around the finger, like the Inbox rows, can end up overlapping a neighboring zone more than
  the one under the finger. `TargetMode="Pointer"`, as in the Shop, avoids that.
- A `Spring` always moves both of its ends. There is no way to fix one end in place.
