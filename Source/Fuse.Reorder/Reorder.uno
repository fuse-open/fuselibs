using Uno;
using Uno.UX;
using Uno.Collections;
using Fuse.Elements;
using Fuse.Layouts;
using Fuse.Controls;
using Fuse.Reactive;

namespace Fuse.Gestures
{
	public enum ReorderAxis
	{
		Auto,
		Vertical,
		Horizontal,
		Both
	}

	/**
		Lets the user reorder the items of a panel by dragging them.

		Place `Reorder` in the panel that holds the items, and a @Reorderable in each item. While an
		item is dragged, the other items slide aside to show where it will go. Nothing in the data
		changes during the drag. When the item is released in a new place, `Reordered` is raised with
		`from`, `to` and `value`, and the app moves the item in its data. The items then take their new
		places without a jump.

		```xml
		<JavaScript>
			var Observable = require("FuseJS/Observable");
			var tasks = Observable({ id: 1, title: "Buy milk" }, { id: 2, title: "Call Ana" }, { id: 3, title: "Pay rent" });

			function moved(args) {
				var item = tasks.getAt(args.from);
				tasks.removeAt(args.from);
				tasks.insertAt(args.to, item);
			}

			module.exports = { tasks: tasks, moved: moved };
		</JavaScript>
		<ScrollView>
			<StackPanel ItemSpacing="1">
				<Reorder Reordered="{moved}" />
				<Each Items="{tasks}" IdentityKey="id" Reuse="Frame">
					<DockPanel Height="56" Color="#fff">
						<Reorderable Value="{id}" Handle="grip" />
						<Panel ux:Name="grip" Dock="Right" Width="48">
							<Text Value="=" Alignment="Center" />
						</Panel>
						<Text Value="{title}" Margin="16,0" Alignment="CenterLeft" />
						<WhileReordering>
							<Scale Factor="1.03" Duration="0.1" />
						</WhileReordering>
					</DockPanel>
				</Each>
			</StackPanel>
		</ScrollView>
		```

		`IdentityKey` and `Reuse="Frame"` let `Each` keep the same item when it is removed and
		inserted again in the same frame, so the item doesn't flash or lose its state.

		@include Docs/Guide.md

		@mount Gestures
	*/
	public class Reorder : Behavior, IParentObserver
	{
		/** Raised when an item is released in a new place, or moved by @ReorderMove. */
		public event ReorderedHandler Reordered;

		bool _enabled = true;
		/** Whether items can be moved. Defaults to `true`. */
		public bool Enabled
		{
			get { return _enabled; }
			set
			{
				_enabled = value;
				if (!value && _dragged != null)
					CancelDrag();
			}
		}

		bool _autoScroll = true;
		/** Whether the nearest @ScrollView scrolls while the pointer is near its edge during a drag. Defaults to `true`. */
		public bool AutoScroll
		{
			get { return _autoScroll; }
			set { _autoScroll = value; }
		}

		float _autoScrollEdge = 48;
		/** The size, in points, of the area at each edge of the @ScrollView that starts scrolling. Defaults to `48`. */
		public float AutoScrollEdge
		{
			get { return _autoScrollEdge; }
			set { _autoScrollEdge = value; }
		}

		float _autoScrollSpeed = 800;
		/** The scroll speed, in points per second, when the pointer is at the very edge. Defaults to `800`. */
		public float AutoScrollSpeed
		{
			get { return _autoScrollSpeed; }
			set { _autoScrollSpeed = value; }
		}

		ReorderAxis _axis = ReorderAxis.Auto;
		/**
			The directions a dragged item can move in. `Auto`, the default, keeps items of a vertical list
			on the vertical axis and items of a horizontal list on the horizontal axis, and lets grid items
			move freely.
		*/
		public ReorderAxis Axis
		{
			get { return _axis; }
			set { _axis = value; }
		}

		string _group;
		/**
			Links this `Reorder` to the other `Reorder`s with the same `Group`, so that items can be
			dragged from one panel to another, like cards between the columns of a board.

			When an item is dragged over another panel of the group, its own panel closes the gap it
			left and the other panel makes room where it will go. When it is released there,
			`Reordered` is raised on the `Reorder` it was dropped on, with `source` and `target` set
			to the @Key of the two `Reorder`s.
		*/
		public string Group
		{
			get { return _group; }
			set
			{
				if (_group == value)
					return;
				Unregister();
				_group = value;
				if (IsRootingStarted)
					Register();
			}
		}

		/** Identifies this `Reorder` in `Reordered` as `source` or `target`, for example the key of a column. */
		public string Key { get; set; }

		bool _accept = true;
		/**
			Whether items from other `Reorder`s of the same @Group can be dropped here. Defaults to `true`.

			While it is `false`, a dragged item over this panel doesn't make room, and it returns home
			when it is released. Use @WhileReorderOver with `Refused="true"` to show that.
		*/
		public bool Accept
		{
			get { return _accept; }
			set { _accept = value; }
		}

		class Item
		{
			public Element Element;
			public Reorderable Reorderable;
			public Translation Translation;
			public PlacedHandler PlacedHandler;
			public bool Attached;
			public bool OnTop;
			public float2 Offset;
			public float2 Target;
			public float2 LastPosition;
			public bool Seen;
			public int Run;
			public bool Landing;
			public float2 LandAt;
			public bool LandOnTop;

			public Item()
			{
				PlacedHandler = OnPlaced;
			}

			void OnPlaced(object sender, PlacedArgs args)
			{
				var position = args.NewPosition;
				if (LandOnTop && Element.IsRootingCompleted)
				{
					LandOnTop = false;
					OnTop = true;
					Fuse.Elements.Element.AddDrawOnTop(Element);
				}
				if (Landing && Attached)
				{
					Landing = false;
					LastPosition = position;
					Offset = LandAt - position;
					Translation.Vector = float3(Offset, 0);
					return;
				}
				if (!Attached || position == LastPosition)
					return;
				Offset -= position - LastPosition;
				LastPosition = position;
				Translation.Vector = float3(Offset, 0);
			}

			public void Dispose()
			{
				PlacedHandler = null;
			}
		}

		enum ListAxis
		{
			Vertical,
			Horizontal,
			Grid
		}

		const float SlideSpeed = 14;
		const double SettleTimeout = 1.0;

		List<Item> _items = new List<Item>();
		List<Item> _spare = new List<Item>();
		List<Item> _pool = new List<Item>();
		ListAxis _layout = ListAxis.Vertical;
		bool _reversed;
		Item _dragged;
		int _fromSlot = -1;
		int _slot = -1;
		float2 _startLocal;
		float2 _startPosition;
		float2 _pointer;
		bool _settling;
		double _settleStart;
		Reorderable _expected;
		int _expectedData = -1;
		bool _updating;
		Action _update;
		bool _itemsDirty;
		ScrollViewBase _scrollView;
		ScrollViewBase _viewport;
		Instantiator _pinned;
		int _pinIndex = -1;
		bool _lockX;
		bool _lockY;
		WrapLayout _flow;
		int _flowFrom = -1;
		int _flowTo = -1;
		List<Visual> _flowOrder = new List<Visual>();
		List<float2> _flowPositions = new List<float2>();
		List<int> _flowIndex = new List<int>();
		int _nearFrom = -1;
		int _nearSlot = -1;
		float2[] _near = new float2[3];
		const int Foreign = -100;
		static List<Reorder> _members = new List<Reorder>();
		Reorder _over;
		Reorder _incoming;
		Element _inElement;
		float2 _inCenter;
		int _inSlot = -1;
		int _inRun;
		bool _inRefused;
		bool _landing;
		string _landValue;
		float2 _landAt;
		Element _landBefore;
		int _landSlot;
		int _landCount;
		Item _landItem;

		Element Container { get { return Parent as Element; } }

		internal bool IsDragging { get { return _dragged != null; } }

		bool _registered;

		void Register()
		{
			if (_registered || _group == null)
				return;
			_registered = true;
			_members.Add(this);
		}

		void Unregister()
		{
			if (!_registered)
				return;
			_registered = false;
			_members.Remove(this);
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			Register();
		}

		protected override void OnUnrooted()
		{
			Unregister();
			LeaveOver();
			ClearIncoming();
			EndLanding();
			if (_dragged != null)
			{
				var r = _dragged.Reorderable;
				FinishDragTriggers(r);
				_dragged = null;
			}
			Finish();
			for (int i = 0; i < _pool.Count; i++)
				_pool[i].Dispose();
			_pool.Clear();
			base.OnUnrooted();
		}

		void IParentObserver.OnChildAddedWhileRooted(Node n)
		{
			_itemsDirty = true;
		}

		void IParentObserver.OnChildRemovedWhileRooted(Node n)
		{
			_itemsDirty = true;
		}

		void IParentObserver.OnChildMovedWhileRooted(Node n)
		{
			_itemsDirty = true;
		}

		internal void ItemAdded(Reorderable r)
		{
			_itemsDirty = true;
			TryLand(r);
		}

		internal void ItemValueChanged(Reorderable r)
		{
			TryLand(r);
		}

		internal void ItemRemoved(Reorderable r)
		{
			_itemsDirty = true;
			if (_dragged != null && _dragged.Reorderable == r)
			{
				LeaveOver();
				FinishDragTriggers(r);
				_dragged = null;
				Unpin();
				_settling = false;
				SetTargets(-1, -1);
			}
			for (int i = 0; i < _items.Count; i++)
			{
				if (_items[i].Reorderable == r)
				{
					Recycle(_items[i]);
					_items.RemoveAt(i);
					break;
				}
			}
		}

		internal bool BeginDrag(Reorderable r, float2 startLocal, float2 windowPoint)
		{
			var container = Container;
			if (container == null || !_enabled || _dragged != null)
				return false;
			Gather();
			var index = IndexOf(r);
			if (index < 0)
				return false;
			StartUpdates();
			_settling = false;
			_expected = null;
			_dragged = _items[index];
			_fromSlot = _slot = index;
			_pointer = windowPoint;
			_startLocal = startLocal;
			_startPosition = _dragged.Element.ActualPosition;
			var axis = _axis;
			if (axis == ReorderAxis.Auto && _group != null)
				axis = ReorderAxis.Both;
			else if (axis == ReorderAxis.Auto)
			{
				var layout = _layout;
				axis = layout == ListAxis.Vertical ? ReorderAxis.Vertical
					: layout == ListAxis.Horizontal ? ReorderAxis.Horizontal : ReorderAxis.Both;
			}
			_lockX = axis == ReorderAxis.Vertical;
			_lockY = axis == ReorderAxis.Horizontal;
			_viewport = FindScrollView(container);
			_scrollView = _autoScroll ? _viewport : null;
			Attach(_dragged);
			if (r.DrawOnTop)
			{
				Element.AddDrawOnTop(_dragged.Element);
				_dragged.OnTop = true;
			}
			Pin();
			WhileReordering.Set(r.Item, true);
			SetGroupActive(true);
			ReorderStarted.PulseIn(r.Item);
			return true;
		}

		internal void MoveDrag(Reorderable r, float2 windowPoint)
		{
			if (_dragged == null || _dragged.Reorderable != r)
				return;
			_pointer = windowPoint;
			UpdateDrag();
		}

		internal void EndDrag(Reorderable r, bool cancelled)
		{
			if (_dragged == null || _dragged.Reorderable != r)
				return;
			UpdateDrag();
			if (_over != null)
			{
				var target = _over;
				_over = null;
				if (!cancelled && target._accept && target._incoming == this && target._inSlot >= 0)
				{
					DropOn(target, r);
					return;
				}
				target.Leave();
				cancelled = true;
			}
			var from = _fromSlot;
			var to = cancelled ? _fromSlot : _slot;
			FinishDragTriggers(r);
			var moved = _dragged;
			_dragged = null;

			if (to == from)
			{
				Unpin();
				SetTargets(-1, -1);
				return;
			}

			moved.Target = SlotOffset(from, to, from);
			_expected = r;
			_expectedData = DataIndex(to);
			_settling = true;
			_settleStart = Time.FrameTime;
			Raise(from, to, r);
		}

		void DropOn(Reorder target, Reorderable r)
		{
			var from = _fromSlot;
			FinishDragTriggers(r);
			var moved = _dragged;
			_dragged = null;
			moved.Target = moved.Offset;
			var element = moved.Element;
			var m = Matrix.Mul(Container.WorldTransform, target.Container.WorldTransformInverse);
			var at = Vector.TransformCoordinate(float3(element.ActualPosition + moved.Offset, 0), m).XY;
			_expected = r;
			_expectedData = -1;
			_settling = true;
			_settleStart = Time.FrameTime;
			target.Land(this, r, at, DataIndex(from));
		}

		void CancelDrag()
		{
			if (_dragged == null)
				return;
			LeaveOver();
			var r = _dragged.Reorderable;
			FinishDragTriggers(r);
			_dragged = null;
			Unpin();
			SetTargets(-1, -1);
		}

		internal void MoveBy(Reorderable r, int offset)
		{
			if (!_enabled || _dragged != null || Container == null)
				return;
			Gather();
			var from = IndexOf(r);
			if (from < 0)
				return;
			var to = Math.Max(RunStart(from), Math.Min(from + offset, RunEnd(from)));
			if (to == from)
				return;
			StartUpdates();
			SetTargets(-1, -1);
			for (int i = Math.Min(from, to); i <= Math.Max(from, to); i++)
				Attach(_items[i]);
			_expected = r;
			_expectedData = DataIndex(to);
			_settling = true;
			_settleStart = Time.FrameTime;
			Raise(from, to, r);
		}

		void Raise(int fromSlot, int toSlot, Reorderable r)
		{
			var from = DataIndex(fromSlot);
			var to = DataIndex(toSlot);
			if (Reordered != null)
				Reordered(this, new ReorderedArgs(from, to, r.Value, Key, Key));
		}

		void FinishDragTriggers(Reorderable r)
		{
			WhileReordering.Set(r.Item, false);
			SetGroupActive(false);
			ReorderEnded.PulseIn(r.Item);
		}

		void SetGroupActive(bool on)
		{
			if (_group == null)
			{
				SetActive(on);
				return;
			}
			for (int i = 0; i < _members.Count; i++)
				if (_members[i]._group == _group)
					_members[i].SetActive(on);
		}

		void SetActive(bool on)
		{
			var container = Container;
			if (container == null)
				return;
			WhileReorderActive.Set(container, on);
			for (var c = container.FirstChild<Visual>(); c != null; c = c.NextSibling<Visual>())
			{
				if (c.FirstChild<Reorderable>() != null)
					WhileReorderActive.Set(c, on);
			}
		}

		int IndexOf(Reorderable r)
		{
			for (int i = 0; i < _items.Count; i++)
				if (_items[i].Reorderable == r)
					return i;
			return -1;
		}

		int DataIndex(int slot)
		{
			var container = Container;
			if (container == null || slot < 0 || slot >= _items.Count)
				return slot;
			var element = _items[slot].Element;
			for (var c = container.FirstChild<Instantiator>(); c != null; c = c.NextSibling<Instantiator>())
			{
				var index = c.DataIndexOfChild(element);
				if (index >= 0)
					return index;
			}
			return slot;
		}

		static ScrollViewBase FindScrollView(Visual v)
		{
			for (var p = v.Parent; p != null; p = p.Parent)
			{
				var s = p as ScrollViewBase;
				if (s != null)
					return s;
			}
			return null;
		}

		void Gather()
		{
			_itemsDirty = false;
			var container = Container;
			for (int i = 0; i < _items.Count; i++)
				_items[i].Seen = false;

			var list = _spare;
			list.Clear();
			if (container != null)
			{
				Instantiator source = null;
				Node sourceEnd = null;
				var run = 0;
				for (var n = container.FirstChild<Node>(); n != null; n = n.NextSibling<Node>())
				{
					var instantiator = n as Instantiator;
					if (instantiator != null)
					{
						sourceEnd = instantiator.GetLastNodeInGroup();
						source = sourceEnd == instantiator ? null : instantiator;
						run++;
						continue;
					}
					var c = n as Element;
					var r = c != null ? c.FirstChild<Reorderable>() : null;
					var still = r == null && c != null && c.Layer == Layer.Layout && c.Visibility != Visibility.Collapsed;
					if (still && source == null)
						run++;
					else if (r != null || (still && source.IsDataNode(c)))
					{
						var item = Find(c, list.Count);
						if (item == null && _landItem != null && _landItem.Element == c)
						{
							item = _landItem;
							_landItem = null;
						}
						if (item == null)
						{
							item = NewItem();
							item.Element = c;
							item.LastPosition = c.ActualPosition;
						}
						item.Reorderable = r;
						item.Run = run;
						item.Seen = true;
						list.Add(item);
					}
					if (n == sourceEnd)
					{
						source = null;
						run++;
					}
				}
			}
			for (int i = 0; i < _items.Count; i++)
				if (!_items[i].Seen)
					Recycle(_items[i]);
			_spare = _items;
			_spare.Clear();
			_items = list;
			var lc = container as LayoutControl;
			_flow = lc != null ? lc.Layout as WrapLayout : null;
			_layout = ComputeLayoutAxis();
			_flowFrom = _flowTo = -1;
			_nearFrom = _nearSlot = -1;
			var v = _layout == ListAxis.Vertical;
			_reversed = _layout != ListAxis.Grid && _items.Count > 1
				&& Along(_items[1].Element.ActualPosition, v) < Along(_items[0].Element.ActualPosition, v);
		}

		Item NewItem()
		{
			var n = _pool.Count;
			if (n == 0)
				return new Item();
			var item = _pool[n - 1];
			_pool.RemoveAt(n - 1);
			return item;
		}

		void Recycle(Item item)
		{
			Release(item);
			item.Element = null;
			item.Reorderable = null;
			item.Run = 0;
			item.Seen = false;
			item.Landing = false;
			item.LandOnTop = false;
			_pool.Add(item);
		}

		Item Find(Element e, int hint)
		{
			for (int k = hint - 1; k <= hint + 1; k++)
				if (k >= 0 && k < _items.Count && _items[k].Element == e)
					return _items[k];
			for (int i = 0; i < _items.Count; i++)
				if (_items[i].Element == e)
					return _items[i];
			return null;
		}

		void Attach(Item item)
		{
			if (item.Attached)
				return;
			item.Attached = true;
			if (item.Translation == null)
				item.Translation = new Translation();
			item.Translation.Vector = float3(item.Offset, 0);
			item.LastPosition = item.Element.ActualPosition;
			item.Element.Children.Insert(0, item.Translation);
			item.Element.Placed += item.PlacedHandler;
		}

		void Release(Item item)
		{
			if (item.Attached)
			{
				item.Attached = false;
				item.Element.Placed -= item.PlacedHandler;
				item.Element.Children.Remove(item.Translation);
				item.Translation.Vector = float3(0);
			}
			item.Offset = float2(0);
			item.Target = float2(0);
			if (item.OnTop)
			{
				item.OnTop = false;
				Element.RemoveDrawOnTop(item.Element);
			}
		}

		void StartUpdates()
		{
			if (_updating)
				return;
			_updating = true;
			if (_update == null)
				_update = Update;
			UpdateManager.AddAction(_update);
		}

		void Finish()
		{
			if (_updating)
			{
				UpdateManager.RemoveAction(_update);
				_updating = false;
			}
			for (int i = 0; i < _items.Count; i++)
				Recycle(_items[i]);
			_items.Clear();
			_spare.Clear();
			_settling = false;
			_expected = null;
			_scrollView = null;
			_viewport = null;
			_flowOrder.Clear();
			_flowFrom = _flowTo = -1;
			Unpin();
		}

		void Pin()
		{
			var container = Container;
			if (_dragged == null || container == null)
				return;
			for (var c = container.FirstChild<Instantiator>(); c != null; c = c.NextSibling<Instantiator>())
			{
				var index = c.DataIndexOfChild(_dragged.Element);
				if (index < 0)
					continue;
				if (!c.RecycleEnabled)
					break;
				if (c != _pinned)
					Unpin();
				if (index != _pinIndex)
				{
					c.RecyclePin(index);
					_pinned = c;
					_pinIndex = index;
				}
				return;
			}
			Unpin();
		}

		void Unpin()
		{
			if (_pinned == null)
				return;
			_pinned.RecyclePin(-1);
			_pinned = null;
			_pinIndex = -1;
		}

		ListAxis ComputeLayoutAxis()
		{
			if (_items.Count < 2)
			{
				var sp = Container as StackPanel;
				if (sp != null && sp.Orientation == Orientation.Horizontal)
					return ListAxis.Horizontal;
				return _flow != null ? ListAxis.Grid : ListAxis.Vertical;
			}
			var x = _items[0].Element.ActualPosition.X;
			var y = _items[0].Element.ActualPosition.Y;
			bool sameX = true, sameY = true;
			for (int i = 1; i < _items.Count; i++)
			{
				var p = _items[i].Element.ActualPosition;
				if (Math.Abs(p.X - x) > 0.5f)
					sameX = false;
				if (Math.Abs(p.Y - y) > 0.5f)
					sameY = false;
			}
			if (sameX)
				return ListAxis.Vertical;
			if (sameY)
				return ListAxis.Horizontal;
			return ListAxis.Grid;
		}

		float2 SlotOffset(int from, int to, int i)
		{
			if (from < 0 || to < 0 || from == to)
				return float2(0);
			var axis = _layout;
			var moved = _items[from].Element;
			if (axis == ListAxis.Grid)
			{
				if (_flow != null)
					return FlowOffset(from, to, i);
				if (i == from)
					return _items[to].Element.ActualPosition - moved.ActualPosition;
				if (to > from && i > from && i <= to)
					return _items[i - 1].Element.ActualPosition - _items[i].Element.ActualPosition;
				if (to < from && i >= to && i < from)
					return _items[i + 1].Element.ActualPosition - _items[i].Element.ActualPosition;
				return float2(0);
			}

			var v = axis == ListAxis.Vertical;
			var forward = (to > from) != _reversed;
			var step = Along(moved.ActualSize, v) + Gap(from, v);
			var d = 0f;
			if (i == from)
			{
				var target = _items[to].Element;
				d = forward
					? (Along(target.ActualPosition, v) + Along(target.ActualSize, v)) - (Along(moved.ActualPosition, v) + Along(moved.ActualSize, v))
					: Along(target.ActualPosition, v) - Along(moved.ActualPosition, v);
			}
			else if ((to > from && i > from && i <= to) || (to < from && i >= to && i < from))
				d = forward ? -step : step;
			return v ? float2(0, d) : float2(d, 0);
		}

		float2 FlowOffset(int from, int to, int i)
		{
			if (_flowFrom != from || _flowTo != to)
			{
				_flowFrom = from;
				_flowTo = to;
				_flowOrder.Clear();
				_flowIndex.Clear();
				var container = Container;
				var next = 0;
				for (var v = container.FirstChild<Visual>(); v != null; v = v.NextSibling<Visual>())
				{
					if (next < _items.Count && v == _items[next].Element)
					{
						_flowIndex.Add(_flowOrder.Count);
						next++;
					}
					_flowOrder.Add(v);
				}
				var posFrom = _flowIndex[from];
				var posTo = _flowIndex[to];
				var moved = _flowOrder[posFrom];
				_flowOrder.RemoveAt(posFrom);
				_flowOrder.Insert(posTo, moved);
				_flow.Place(container, _flowOrder, _flowPositions);
			}
			var o = _flowIndex[i];
			var posF = _flowIndex[from];
			var posT = _flowIndex[to];
			var k = i == from ? posT
				: (to > from && o > posF && o <= posT) ? o - 1
				: (to < from && o >= posT && o < posF) ? o + 1
				: o;
			return _flowPositions[k] - _items[i].Element.ActualPosition;
		}

		static float Along(float2 p, bool vertical)
		{
			return vertical ? p.Y : p.X;
		}

		float Gap(int index, bool v)
		{
			var e = _items[index].Element;
			if (index + 1 < _items.Count)
				return Space(e, _items[index + 1].Element, v);
			if (index > 0)
				return Space(_items[index - 1].Element, e, v);
			return 0;
		}

		float Space(Element first, Element second, bool v)
		{
			if (_reversed)
				return Along(first.ActualPosition, v) - (Along(second.ActualPosition, v) + Along(second.ActualSize, v));
			return Along(second.ActualPosition, v) - (Along(first.ActualPosition, v) + Along(first.ActualSize, v));
		}

		int RunStart(int index)
		{
			var run = _items[index].Run;
			while (index > 0 && _items[index - 1].Run == run)
				index--;
			return index;
		}

		int RunEnd(int index)
		{
			var run = _items[index].Run;
			while (index + 1 < _items.Count && _items[index + 1].Run == run)
				index++;
			return index;
		}

		void SetTargets(int from, int to)
		{
			for (int i = 0; i < _items.Count; i++)
				_items[i].Target = SlotOffset(from, to, i);
		}

		void UpdateDrag()
		{
			var container = Container;
			if (_dragged == null || container == null)
				return;
			var local = container.WindowToLocal(_pointer);
			var element = _dragged.Element;
			_dragged.Offset = (local - _startLocal) + (_startPosition - element.ActualPosition);
			if (_lockX)
				_dragged.Offset.X = 0;
			if (_lockY)
				_dragged.Offset.Y = 0;
			if (_group == null)
				KeepInside(container, element);
			if (_dragged.Attached)
				_dragged.Translation.Vector = float3(_dragged.Offset, 0);

			var from = _fromSlot >= 0 && _fromSlot < _items.Count && _items[_fromSlot] == _dragged
				? _fromSlot : IndexOf(_dragged.Reorderable);
			if (from < 0)
				return;
			_fromSlot = from;
			var center = element.ActualPosition + _dragged.Offset + element.ActualSize / 2;
			if (_group != null && UpdateOver(from, center))
				return;
			var slot = _layout == ListAxis.Grid
				? GridSlotAt(center, from, RunStart(from), RunEnd(from))
				: SlotAt(center, RunStart(from), RunEnd(from));
			if (_flow != null)
				slot = NearestFlowSlot(center, from, slot, RunStart(from), RunEnd(from));
			if (slot != _slot)
			{
				_slot = slot;
				SetTargets(_fromSlot, _slot);
			}
		}

		void KeepInside(Element container, Element element)
		{
			float2 min, max;
			var v = _viewport;
			if (v != null)
			{
				var m = Matrix.Mul(v.WorldTransform, container.WorldTransformInverse);
				var a = Vector.TransformCoordinate(float3(0), m).XY;
				var b = Vector.TransformCoordinate(float3(v.ActualSize, 0), m).XY;
				min = Math.Min(a, b);
				max = Math.Max(a, b);
			}
			else
			{
				min = float2(0);
				max = container.ActualSize;
			}
			var size = element.ActualSize;
			var p = element.ActualPosition + _dragged.Offset;
			if (!_lockX && max.X - min.X >= size.X)
				p.X = Math.Clamp(p.X, min.X, max.X - size.X);
			if (!_lockY && max.Y - min.Y >= size.Y)
				p.Y = Math.Clamp(p.Y, min.Y, max.Y - size.Y);
			_dragged.Offset = p - element.ActualPosition;
		}

		int NearestFlowSlot(float2 p, int from, int slot, int first, int last)
		{
			var size = _items[from].Element.ActualSize;
			if (_nearFrom != from || _nearSlot != slot)
			{
				_nearFrom = from;
				_nearSlot = slot;
				for (int k = 0; k < 3; k++)
				{
					var c = slot + k - 1;
					_near[k] = c < first || c > last
						? float2(Float.PositiveInfinity)
						: _items[from].Element.ActualPosition + SlotOffset(from, c, from) + size / 2;
				}
			}
			var best = slot;
			var bestDistance = Vector.LengthSquared(_near[1] - p);
			for (int k = 0; k < 3; k += 2)
			{
				var d = Vector.LengthSquared(_near[k] - p);
				if (d < bestDistance)
				{
					best = slot + k - 1;
					bestDistance = d;
				}
			}
			return best;
		}

		bool FlowVertical
		{
			get { return _flow != null && _flow.Orientation == Orientation.Vertical; }
		}

		int NearestTile(float2 p, int first, int last, out bool inside)
		{
			var vertical = FlowVertical;
			inside = false;
			var best = -1;
			var bestDistance = Float.PositiveInfinity;
			for (int i = first; i <= last; i++)
			{
				var e = _items[i].Element;
				var min = e.ActualPosition;
				var max = min + e.ActualSize;
				var dx = Math.Max(0, Math.Max(min.X - p.X, p.X - max.X));
				var dy = Math.Max(0, Math.Max(min.Y - p.Y, p.Y - max.Y));
				if (dx == 0 && dy == 0)
				{
					inside = true;
					return i;
				}
				if (vertical)
					dx *= 3;
				else
					dy *= 3;
				var distance = dx * dx + dy * dy;
				if (distance < bestDistance)
				{
					best = i;
					bestDistance = distance;
				}
			}
			return best;
		}

		int InsertSide(int best, float2 p)
		{
			var vertical = FlowVertical;
			var b = _items[best].Element;
			var c = b.ActualPosition + b.ActualSize / 2;
			var along = vertical ? p.Y - c.Y : p.X - c.X;
			if (!vertical && _flow != null && _flow.FlowDirection == FlowDirection.RightToLeft)
				along = -along;
			return along > 0 ? best + 1 : best;
		}

		int GridSlotAt(float2 p, int from, int first, int last)
		{
			bool inside;
			var best = NearestTile(p, first, last, out inside);
			if (best < 0)
				return from;
			if (inside)
				return best;
			var insert = InsertSide(best, p);
			return insert > from ? insert - 1 : insert;
		}

		bool UpdateOver(int from, float2 center)
		{
			var target = FindMember();
			if (target == null)
				target = _over != null && _over.IsRootingCompleted ? _over : this;
			if (target == this)
			{
				if (_over != null)
				{
					LeaveOver();
					_slot = -1;
				}
				return false;
			}
			if (target != _over)
			{
				LeaveOver();
				_over = target;
				_slot = -1;
			}
			var m = Matrix.Mul(Container.WorldTransform, target.Container.WorldTransformInverse);
			var p = Vector.TransformCoordinate(float3(center, 0), m).XY;
			var accepted = target._accept;
			target.Hover(this, _dragged.Element, p, !accepted);
			var to = accepted ? RunEnd(from) : from;
			if (to != _slot)
			{
				_slot = to;
				SetTargets(from, to);
			}
			return true;
		}

		Reorder FindMember()
		{
			for (int i = 0; i < _members.Count; i++)
			{
				var m = _members[i];
				if (m._group != _group || (m != this && m._dragged != null))
					continue;
				var c = m.Container;
				if (c == null)
					continue;
				var v = FindScrollView(c);
				var area = v != null ? (Element)v : c;
				var p = area.WindowToLocal(_pointer);
				var size = area.ActualSize;
				if (p.X >= 0 && p.Y >= 0 && p.X <= size.X && p.Y <= size.Y)
					return m;
			}
			return null;
		}

		void LeaveOver()
		{
			if (_over == null)
				return;
			var o = _over;
			_over = null;
			o.Leave();
		}

		internal void Hover(Reorder source, Element dragged, float2 center, bool refused)
		{
			if (_incoming != source)
			{
				_incoming = source;
				_inSlot = -1;
				_inRefused = !refused;
				Gather();
				_viewport = FindScrollView(Container);
				StartUpdates();
			}
			_inElement = dragged;
			_inCenter = center;
			if (_inRefused != refused)
			{
				_inRefused = refused;
				SetOver(true, refused);
			}
			var k = refused ? -1 : InsertSlotAt(center);
			if (k != _inSlot)
			{
				_inSlot = k;
				SetInsertTargets();
			}
		}

		internal void Leave()
		{
			if (_incoming == null)
				return;
			ClearIncoming();
			SetTargets(-1, -1);
			StartUpdates();
		}

		void ClearIncoming()
		{
			if (_incoming == null)
				return;
			_incoming = null;
			_inElement = null;
			_inSlot = -1;
			SetOver(false, false);
		}

		void SetOver(bool over, bool refused)
		{
			var c = Container;
			if (c == null)
				return;
			var v = FindScrollView(c);
			WhileReorderOver.Set(c, v != null ? v.Parent : c, over, refused);
		}

		internal void Land(Reorder source, Reorderable r, float2 at, int from)
		{
			var k = _inSlot;
			var to = InsertDataIndex(k);
			_landBefore = k < _items.Count ? _items[k].Element : null;
			_landSlot = k;
			_landCount = _items.Count;
			_landValue = r.Value;
			_landAt = at;
			_landing = true;
			_expected = null;
			_settling = true;
			_settleStart = Time.FrameTime;
			ClearIncoming();
			StartUpdates();
			if (Reordered != null)
				Reordered(this, new ReorderedArgs(from, to, r.Value, source.Key, Key));
		}

		void TryLand(Reorderable r)
		{
			if (!_landing || _landItem != null || r.Value != _landValue)
				return;
			var e = r.Item;
			if (e == null || e.Parent != Container || Find(e, 0) != null)
				return;
			var item = NewItem();
			item.Element = e;
			item.Reorderable = r;
			item.LandAt = _landAt;
			Attach(item);
			if (e.ActualSize == float2(0))
				item.Landing = true;
			else
			{
				item.Offset = _landAt - e.ActualPosition;
				item.Translation.Vector = float3(item.Offset, 0);
			}
			if (r.DrawOnTop && e.IsRootingCompleted)
			{
				Element.AddDrawOnTop(e);
				item.OnTop = true;
			}
			else if (r.DrawOnTop)
				item.LandOnTop = true;
			_landItem = item;
		}

		void EndLanding()
		{
			_landing = false;
			_landBefore = null;
			_landValue = null;
			if (_landItem != null)
			{
				Recycle(_landItem);
				_landItem = null;
			}
		}

		int InsertSlotAt(float2 p)
		{
			if (_items.Count == 0)
			{
				_inRun = 0;
				return 0;
			}
			var best = SlotAt(p, 0, _items.Count - 1);
			var first = RunStart(best);
			var last = RunEnd(best);
			_inRun = _items[best].Run;
			if (_layout == ListAxis.Grid)
			{
				bool inside;
				var tile = NearestTile(p, first, last, out inside);
				var g = tile < 0 ? first : InsertSide(tile, p);
				return _flow != null ? NearestFlowInsert(p, g, first, last) : g;
			}
			var v = _layout == ListAxis.Vertical;
			var e = _items[best].Element;
			var mid = Along(e.ActualPosition + e.ActualSize / 2, v);
			var after = (Along(p, v) > mid) != _reversed;
			return after ? best + 1 : best;
		}

		int NearestFlowInsert(float2 p, int slot, int first, int last)
		{
			var size = _inElement.ActualSize;
			if (_nearFrom != Foreign || _nearSlot != slot)
			{
				_nearFrom = Foreign;
				_nearSlot = slot;
				for (int k = 0; k < 3; k++)
				{
					var c = slot + k - 1;
					if (c < first || c > last + 1)
						_near[k] = float2(Float.PositiveInfinity);
					else
					{
						FlowInsertPlace(c);
						_near[k] = _flowPositions[_flowIndex[_items.Count]] + size / 2;
					}
				}
			}
			var best = slot;
			var bestDistance = Vector.LengthSquared(_near[1] - p);
			for (int k = 0; k < 3; k += 2)
			{
				var d = Vector.LengthSquared(_near[k] - p);
				if (d < bestDistance)
				{
					best = slot + k - 1;
					bestDistance = d;
				}
			}
			return best;
		}

		void FlowInsertPlace(int k)
		{
			if (_flowFrom == Foreign && _flowTo == k)
				return;
			_flowFrom = Foreign;
			_flowTo = k;
			_flowOrder.Clear();
			_flowIndex.Clear();
			var container = Container;
			var count = _items.Count;
			var next = 0;
			var phantom = -1;
			if (k == 0)
			{
				phantom = 0;
				_flowOrder.Add(_inElement);
			}
			for (var v = container.FirstChild<Visual>(); v != null; v = v.NextSibling<Visual>())
			{
				var isItem = next < count && v == _items[next].Element;
				if (isItem)
				{
					_flowIndex.Add(_flowOrder.Count);
					next++;
				}
				_flowOrder.Add(v);
				if (isItem && next == k && k > 0)
				{
					phantom = _flowOrder.Count;
					_flowOrder.Add(_inElement);
				}
			}
			if (phantom < 0)
			{
				phantom = _flowOrder.Count;
				_flowOrder.Add(_inElement);
			}
			_flowIndex.Add(phantom);
			_flow.Place(container, _flowOrder, _flowPositions);
		}

		float2 InsertOffset(int i)
		{
			var k = _inSlot;
			if (k < 0 || _inElement == null || i < k || _items[i].Run != _inRun)
				return float2(0);
			var e = _items[i].Element;
			if (_layout == ListAxis.Grid)
			{
				if (_flow != null)
				{
					FlowInsertPlace(k);
					return _flowPositions[_flowIndex[i]] - e.ActualPosition;
				}
				if (i + 1 < _items.Count && _items[i + 1].Run == _inRun)
					return _items[i + 1].Element.ActualPosition - e.ActualPosition;
				if (i > 0 && _items[i - 1].Run == _inRun)
					return e.ActualPosition - _items[i - 1].Element.ActualPosition;
				return float2(0);
			}
			var v = _layout == ListAxis.Vertical;
			var step = Along(_inElement.ActualSize, v) + InsertGap(v);
			var d = _reversed ? -step : step;
			return v ? float2(0, d) : float2(d, 0);
		}

		float InsertGap(bool v)
		{
			if (_items.Count >= 2)
				return Gap(0, v);
			var sp = Container as StackPanel;
			return sp != null ? sp.ItemSpacing : 0f;
		}

		void SetInsertTargets()
		{
			for (int i = 0; i < _items.Count; i++)
				_items[i].Target = InsertOffset(i);
		}

		int InsertDataIndex(int k)
		{
			if (k < _items.Count && _items[k].Run == _inRun)
				return DataIndex(k);
			if (k > 0 && k <= _items.Count && _items[k - 1].Run == _inRun)
				return DataIndex(k - 1) + 1;
			return 0;
		}

		int SlotAt(float2 p, int first, int last)
		{
			var best = -1;
			var bestDistance = Float.PositiveInfinity;
			for (int i = first; i <= last; i++)
			{
				var e = _items[i].Element;
				var min = e.ActualPosition;
				var max = min + e.ActualSize;
				var dx = Math.Max(0, Math.Max(min.X - p.X, p.X - max.X));
				var dy = Math.Max(0, Math.Max(min.Y - p.Y, p.Y - max.Y));
				var distance = dx * dx + dy * dy;
				if (distance < bestDistance)
				{
					best = i;
					bestDistance = distance;
				}
			}
			return best < 0 ? _fromSlot : best;
		}

		void Update()
		{
			if (_incoming != null && (!_incoming.IsRootingCompleted || _incoming._over != this))
				Leave();
			if (_itemsDirty)
			{
				Gather();
				if (_dragged != null)
				{
					_slot = -1;
					UpdateDrag();
					Pin();
				}
				else if (_incoming != null)
				{
					_inSlot = _inRefused ? -1 : InsertSlotAt(_inCenter);
					SetInsertTargets();
				}
			}
			if (_settling)
				CheckSettled();

			var dt = (float)Time.FrameInterval;
			for (int i = 0; i < _items.Count; i++)
			{
				var item = _items[i];
				if (item == _dragged)
					continue;
				if (!item.Attached)
				{
					if (item.Target == float2(0))
						continue;
					Attach(item);
				}
				var position = item.Element.ActualPosition;
				if (position != item.LastPosition)
				{
					item.Offset -= position - item.LastPosition;
					item.LastPosition = position;
				}
				var d = item.Target - item.Offset;
				if (Vector.Length(d) < 0.25f)
					item.Offset = item.Target;
				else
					item.Offset += d * Math.Min(1f, dt * SlideSpeed);
				item.Translation.Vector = float3(item.Offset, 0);
			}

			if (_dragged != null)
			{
				AutoScrollStep(dt);
				UpdateDrag();
				return;
			}

			if (_settling || _incoming != null)
				return;
			for (int i = 0; i < _items.Count; i++)
				if (_items[i].Offset != float2(0) || _items[i].Target != float2(0))
					return;
			Finish();
		}

		void CheckSettled()
		{
			bool applied;
			if (_landing)
				applied = _landBefore != null
					? _landSlot >= _items.Count || _items[_landSlot].Element != _landBefore
					: _items.Count > _landCount;
			else
			{
				var index = _expected != null ? IndexOf(_expected) : -1;
				applied = index < 0 || (_expectedData >= 0 && DataIndex(index) == _expectedData
					&& (_pinned == null || !_pinned.IsHeld(_items[index].Element)));
			}
			if (applied || Time.FrameTime - _settleStart > SettleTimeout)
			{
				_settling = false;
				_expected = null;
				EndLanding();
				Unpin();
				SetTargets(-1, -1);
			}
		}

		void AutoScrollStep(float dt)
		{
			if (dt <= 0)
				return;
			if (_group == null)
			{
				ScrollEdge(_scrollView, dt);
				return;
			}
			var owner = _over != null ? _over : this;
			var c = owner.Container;
			if (!owner._autoScroll || c == null)
				return;
			for (var sv = FindScrollView(c); sv != null; sv = FindScrollView(sv))
				ScrollEdge(sv, dt);
		}

		void ScrollEdge(ScrollViewBase sv, float dt)
		{
			if (sv == null)
				return;
			var p = sv.WindowToLocal(_pointer);
			var size = sv.ActualSize;
			var edge = Math.Min(_autoScrollEdge, Math.Min(size.X, size.Y) / 3);
			if (edge <= 0)
				return;
			var v = float2(0);
			var dirs = sv.AllowedScrollDirections;
			if (dirs != ScrollDirections.Horizontal)
				v.Y = EdgeSpeed(p.Y, size.Y, edge);
			if (dirs != ScrollDirections.Vertical)
				v.X = EdgeSpeed(p.X, size.X, edge);
			if (v == float2(0))
				return;
			var next = Math.Min(sv.MaxScroll, Math.Max(sv.MinScroll, sv.ScrollPosition + v * dt));
			if (next != sv.ScrollPosition)
				sv.ScrollPosition = next;
		}

		float EdgeSpeed(float p, float size, float edge)
		{
			if (p < edge)
				return -_autoScrollSpeed * Math.Min(1f, (edge - p) / edge);
			if (p > size - edge)
				return _autoScrollSpeed * Math.Min(1f, (p - (size - edge)) / edge);
			return 0;
		}
	}
}
