using Uno;
using Uno.UX;
using Uno.Collections;
using Fuse.Elements;
using Fuse.Scripting;

namespace Fuse.Physics
{
	/**
		Passed to the `Handler` of @DragStarted and @DragEnded.

		In JavaScript the argument has a `position` property: the element's @Draggable.Translation
		when the event happened.
	*/
	public class DraggableEventArgs : EventArgs, IScriptEvent
	{
		internal Body Body { get; private set; }
		internal float3 Position { get; private set; }
		public Visual Visual { get { return Body.Visual; } }

		internal DraggableEventArgs(Body body, float3 position)
		{
			Body = body;
			Position = position;
		}

		void IScriptEvent.Serialize(IEventSerializer s)
		{
			s.AddObject("position", Position);
		}
	}

	public delegate void DraggableEventHandler(object sender, DraggableEventArgs args);

	public abstract class DraggableEventTrigger: Fuse.Triggers.Trigger
	{
		/** Called each time the trigger pulses. */
		public event DraggableEventHandler Handler;

		internal void OnTriggered(Body body, float3 position)
		{
			Pulse();

			if (Handler != null)
			{
				var args = new DraggableEventArgs(body, position);
				Handler(this, args);
			}
		}
	}

	/**
		Pulses when the user starts dragging the element.

		Place it in the same element as the @Draggable. It pulses once the pointer has moved far
		enough to start the drag, not when the pointer is pressed.

		```xml
		<Rectangle Width="60" Height="60" Color="#2196F3">
			<Draggable />
			<DragStarted Handler="{dragStarted}">
				<Scale Factor="1.1" Duration="0.1" />
			</DragStarted>
		</Rectangle>
		```

		@mount Physics
	*/
	public class DragStarted: DraggableEventTrigger
	{
	}

	/**
		Pulses when the user stops dragging the element.

		Place it in the same element as the @Draggable. It pulses when the pointer is released, when
		the drag is cancelled, for example by another gesture taking over, and when the element is
		removed during the drag. The element may still be moving from a throw when it pulses.

		```xml
		<Rectangle Width="60" Height="60" Color="#2196F3">
			<Draggable />
			<DragEnded Handler="{dragEnded}" />
		</Rectangle>
		```

		In JavaScript, `args.position` is the element's translation when the drag ended.

		@mount Physics
	*/
	public class DragEnded: DraggableEventTrigger
	{
	}

	/** The best overlap found among the drop targets of a @DraggableTrigger. */
	public class OverlapInfo
	{
		public Element OverlappedElement;
		public float OverlappedArea;

		public OverlapInfo()
		{
			OverlappedElement = null;
			OverlappedArea = Float.MinValue;
		}

		public OverlapInfo(Element element, float area)
		{
			OverlappedElement = element;
			OverlappedArea = area;
		}

	}

	/**
		Base class of @WhileDraggingOver, @WhileDroppingBy and @Dropped.

		## How overlap is measured

		Two elements overlap when their drawn shapes intersect. Scaling and rotation of the elements
		and of their ancestors are taken into account, so an element rotated by 45 degrees overlaps
		only where its diamond shape does, and an element scaled up while pressed overlaps with its
		larger size.

		The overlap is a ratio from 0 to 1: the intersected area divided by the area of the smaller of
		the two elements. `1` means the smaller element is completely covered by the other one.
		Elements that only touch at the edges don't overlap.

		Only the visible part of a target counts. Parts cut off by a @ScrollView, or by any ancestor
		with `ClipToBounds`, are left out, and hidden targets are ignored.
	*/
	public abstract class DraggableTrigger: Fuse.Triggers.WhileTrigger
	{
		/**
			The @Draggable that is followed.

			Defaults to the first `Draggable` in the parent element.
		*/
		public Draggable Draggable { get; set; }

		/**
			The `ux:Class` name of the drop targets.

			Every element of this class in the app is a target, including ones added after the trigger.
			The targets are looked up when a drag starts. When the element overlaps several targets,
			the one with the largest overlap is used. Use the full name, as in
			`ToTargetUxClass="MyApp.DropZone"`.
		*/
		public string ToTargetUxClass { get; set; }

		/**
			The overlap, from 0 to 1, that the element must exceed to count as being over the target.

			By default any overlap counts. `0.5` requires more than half of the smaller element to be
			covered. See "How overlap is measured" above.
		*/
		float _areaThreshold = Float.MinValue;
		public float AreaThreshold
		{
			get { return _areaThreshold; }
			set
			{
				if (_areaThreshold != value)
					_areaThreshold = value;
			}
		}

		bool _activated;
		new protected void SetActive(bool on)
		{
			if (!_activated && on)
			{
				base.SetActive(true);
				_activated = true;
			}
			if (_activated && !on)
			{
				base.SetActive(false);
				_activated = false;
			}
		}

		static Dictionary<Type,string> _classNames = new Dictionary<Type,string>();

		internal static string ClassName(object o)
		{
			var type = o.GetType();
			string name;
			if (!_classNames.TryGetValue(type, out name))
			{
				name = type.FullName;
				_classNames.Add(type, name);
			}
			return name;
		}

		IList<Node> SearchNodeByTargetClass(Element source, string targetClass)
		{
			Visual root = source;
			while (root.Parent != null)
				root = root.Parent;
			var result = new List<Node>();
			SearchNodeByClassName(root, targetClass, result);
			return result;
		}

		static void SearchNodeByClassName(Visual parent, string className, List<Node> result)
		{
			for (var v = parent.FirstChild<Visual>(); v != null; v = v.NextSibling<Visual>())
			{
				var target = v as Element;
				if (target == null)
					continue;
				if (ClassName(target) == className)
					result.Add(target);
				SearchNodeByClassName(target, className, result);
			}
		}

		protected float CheckOverlap(Element source, Element target)
		{
			var d = Draggable;
			if (d != null && d.TargetMode == DragTargetMode.Pointer)
				return d.HasPointer ? Overlap.PointerScore(d.PointerWindowPosition, target) : Float.MinValue;
			return Overlap.Ratio(source, target);
		}

		OverlapInfo _overlapInfo = new OverlapInfo();

		protected OverlapInfo FindBestOverlaps(Element source)
		{
			var overlapInfo = _overlapInfo;
			overlapInfo.OverlappedElement = null;
			overlapInfo.OverlappedArea = Float.MinValue;
			if (source == null)
				return overlapInfo;
			if (_targetInstances == null)
				GetTargetClassInstances();
			if (_targetInstances == null)
				return overlapInfo;
			foreach (var target in _targetInstances)
			{
				var targetEle = target as Element;
				if (targetEle == null || !targetEle.IsRootingCompleted)
					continue;
				var currOverlapedArea = CheckOverlap(source, targetEle);
				if (currOverlapedArea > 0)
				{
					if (overlapInfo.OverlappedArea < currOverlapedArea)
					{
						overlapInfo.OverlappedElement = targetEle;
						overlapInfo.OverlappedArea = currOverlapedArea;
					}
				}
			}
			return overlapInfo;
		}

		IList<Node> _targetInstances;
		protected IList<Node> TargetInstances
		{
			get { return _targetInstances; }
		}

		protected override void OnUnrooted()
		{
			SetActive(false);
			IsDragging = false;
			_targetInstances = null;
			_overlapInfo.OverlappedElement = null;
			base.OnUnrooted();
		}

		void GetTargetClassInstances()
		{
			var source = Parent as Element;
			if (ToTargetUxClass != null && source != null && IsRootingCompleted)
				_targetInstances = SearchNodeByTargetClass(source, ToTargetUxClass);
		}

		internal static void DragBegan(Visual v)
		{
			for (var t = v.FirstChild<DraggableTrigger>(); t != null; t = t.NextSibling<DraggableTrigger>())
			{
				t.GetTargetClassInstances();
				t.IsDragging = true;
				t.OnDragStateChanged();
			}
		}

		internal static void DragEnded(Visual v)
		{
			for (var t = v.FirstChild<DraggableTrigger>(); t != null; t = t.NextSibling<DraggableTrigger>())
			{
				t.IsDragging = false;
				t.OnDragStateChanged();
			}
		}

		internal bool IsDragging { get; private set; }

		internal virtual void OnDragStateChanged() { }

		bool _foundDraggable;
		protected void FindDraggable()
		{
			if (Draggable != null)
				return;
			var v = Parent as Element;
			if (v != null)
				Draggable = v.FirstChild<Draggable>();
			_foundDraggable = Draggable != null;
		}

		protected void ForgetDraggable()
		{
			if (_foundDraggable)
				Draggable = null;
			_foundDraggable = false;
		}
	}

	/**
		Active while the dragged element overlaps a target element.

		Place it in the element that has the @Draggable. Set either `Target` to a named element, or
		`ToTargetUxClass` to use every element of a class as a target. The trigger also drives the
		@WhileDroppingBy triggers on the target, so a target only reacts when the dragged element has a
		`WhileDraggingOver` pointing at it.

		By default the trigger stays active after the pointer is released, as long as the element still
		overlaps the target. Set `DeactivateOnDrop="true"` to make it active only during the drag.

		## Example

		Drag the green square onto the grey one. Both squares change color while they overlap, and the
		data is sent to `dataReceived` when the square is dropped.

		```xml
		<App>
			<JavaScript>
				var Observable = require("FuseJS/Observable");
				var dataToTransfer = Observable("Data to transfer");
				module.exports = {
					dataToTransfer: dataToTransfer,
					dataReceived: function (args) { console.log(args.data); }
				};
			</JavaScript>
			<ClientPanel>
				<Panel ux:Name="dropPanel" Size="80" X="80" Y="500" Alignment="TopLeft" Color="#ccc">
					<WhileDroppingBy Source="source">
						<Change dropPanel.Color="#0ff" Duration="0.2" />
					</WhileDroppingBy>
					<Dropped By="source" Handler="{dataReceived}">
						<Scale Factor="1.2" Duration="0.2" />
					</Dropped>
				</Panel>

				<Panel ux:Name="source" X="40" Y="80" Size="80" Alignment="TopLeft">
					<Rectangle Layer="Background" Color="#afa" ux:Name="bg" />
					<Draggable />
					<WhilePressed>
						<Scale Factor="1.2" Duration="0.2" />
					</WhilePressed>
					<WhileDraggingOver Target="dropPanel" DeactivateOnDrop="true">
						<Change bg.Color="#0f0" />
					</WhileDraggingOver>
					<Dropped To="dropPanel" Data="{dataToTransfer}" TargetMissAction="Return" />
				</Panel>
			</ClientPanel>
		</App>
		```

		The drop target is declared before the dragged element in this example. Elements declared first
		are drawn on top, so a target declared first covers the dragged element while it is over it.
		Declare the target after the dragged element if the dragged element should be drawn on top.

		With a class of targets:

		```xml
		<Panel ux:Class="DropZone" Width="100" Height="100" Color="#ccc">
			<WhileDroppingBy SourceUxClass="Card">
				<Change this.Color="#0ff" />
			</WhileDroppingBy>
		</Panel>
		<Panel ux:Class="Card" Width="60" Height="60" Color="#2196F3">
			<Draggable />
			<WhileDraggingOver ToTargetUxClass="DropZone" AreaThreshold="0.5">
				<Change this.Opacity="0.6" />
			</WhileDraggingOver>
		</Panel>
		```

		@mount Physics
		@experimental
	*/
	public class WhileDraggingOver : DraggableTrigger, IPropertyListener
	{
		[WeakReference]
		Element _target;

		/** The element that the dragged element is tested against. Ignored when `ToTargetUxClass` is set. */
		public Element Target
		{
			get { return _target; }
			set { _target = value; }
		}

		protected override void OnRooted()
		{
			base.OnRooted();

			FindDraggable();
			if (Draggable != null)
				Draggable.AddPropertyListener(this);
			else
			{
				Fuse.Diagnostics.UserError( "Could not find a Draggable", this );
				return;
			}

			if (Target == null && ToTargetUxClass == null)
			{
				Fuse.Diagnostics.UserError( "Target property or ToTargetUxClass property has not been set.", this );
				return;
			}
		}

		protected override void OnUnrooted()
		{
			if (Draggable != null)
				Draggable.RemovePropertyListener(this);
			ForgetDraggable();
			var source = Parent as Element;
			InActivateWhileDroppingBy(source, _lastOverlapedTarget);
			InActivateWhileDroppingBy(source, Target);
			_lastOverlapedTarget = null;
			base.OnUnrooted();
		}

		/**
			Whether the trigger deactivates when the drag ends, even if the element still overlaps the target.

			Defaults to `false`: the trigger stays active as long as the element overlaps the target,
			also after the pointer is released. Set it to `true` to make the trigger active only while
			the user is dragging.
		*/
		public bool DeactivateOnDrop { get; set; }

		/**
			Whether the trigger reacts to targets that refuse the drop instead of ones that accept it.

			Defaults to `false`: the trigger is active only over targets that accept the element. Set it
			to `true` to show that the element can't be dropped here, for example by turning it red. A
			target refuses an element when its @Dropped for that element has `Accept="false"`.
		*/
		public bool Refused { get; set; }

		static bool Matches(WhileDroppingBy v, Element source)
		{
			return v.Source == source || (v.SourceUxClass != null && ClassName(source) == v.SourceUxClass);
		}

		void InActivateWhileDroppingBy(Element source, Element target)
		{
			if (source != null && target != null)
			{
				for (var v = target.FirstChild<WhileDroppingBy>(); v != null; v = v.NextSibling<WhileDroppingBy>())
				{
					if (Matches(v, source))
						v.SetActive(false);
				}
			}
		}

		void ChangeStateWhileDroppingBy(Element source, Element target, float overlapArea)
		{
			if (source != null && target != null)
			{
				var accepted = Dropped.IsAccepted(target, source);
				for (var v = target.FirstChild<WhileDroppingBy>(); v != null; v = v.NextSibling<WhileDroppingBy>())
				{
					if (Matches(v, source))
						v.SetActive(overlapArea > v.AreaThreshold && (IsDragging || !v.DeactivateOnDrop) && accepted != v.Refused);
				}
			}
		}

		Element _lastOverlapedTarget;
		void IPropertyListener.OnPropertyChanged(PropertyObject obj, Selector prop)
		{
			if (obj == Draggable && prop.Equals("Translation"))
				Evaluate();
		}

		internal override void OnDragStateChanged()
		{
			if (Draggable != null)
				Evaluate();
		}

		void Evaluate()
		{
			var source = Parent as Element;
			if (source == null)
				return;
			var allowed = IsDragging || !DeactivateOnDrop;
			if (ToTargetUxClass != null)
			{
				var overlapedTarget = FindBestOverlaps(source);
				var element = overlapedTarget.OverlappedElement;
				if (element != null)
				{
					SetActive(allowed && overlapedTarget.OverlappedArea > AreaThreshold &&
						Dropped.IsAccepted(element, source) != Refused);
					ChangeStateWhileDroppingBy(source, element, overlapedTarget.OverlappedArea);
				}
				else
				{
					SetActive(false);
				}
				if (element != _lastOverlapedTarget)
				{
					InActivateWhileDroppingBy(source, _lastOverlapedTarget);
					_lastOverlapedTarget = element;
				}
			}
			else if (Target != null)
			{
				var overlapped = CheckOverlap(source, Target);
				SetActive(allowed && overlapped > AreaThreshold && Dropped.IsAccepted(Target, source) != Refused);
				ChangeStateWhileDroppingBy(source, Target, overlapped);
			}
		}
	}

	/**
		Active while a dragged element is over this element.

		Place it in the drop target. Set `Source` to the dragged element, or `SourceUxClass` to react to
		any dragged element of that class.

		The trigger is driven by the @WhileDraggingOver trigger of the dragged element, so the dragged
		element must have a `WhileDraggingOver` whose `Target` or `ToTargetUxClass` matches this element.
		The overlap must also exceed this trigger's own `AreaThreshold`.

		By default the trigger stays active after the drop while the dragged element still overlaps
		this element. Set `DeactivateOnDrop="true"` to make it active only during the drag.

		See @WhileDraggingOver for a complete example.

		@mount Physics
		@experimental
	*/
	public class WhileDroppingBy : DraggableTrigger
	{
		[WeakReference]
		Element _source;

		/** The dragged element this trigger reacts to. */
		public Element Source
		{
			get { return _source; }
			set { _source = value; }
		}

		/** The `ux:Class` name of the dragged elements this trigger reacts to. Use the full name. */
		public string SourceUxClass { get; set; }

		/**
			Whether the trigger deactivates when the drag ends, even if the source still overlaps this element.

			Defaults to `false`. Set it to `true` to make the trigger active only while the user is dragging.
		*/
		public bool DeactivateOnDrop { get; set; }

		/**
			Whether the trigger reacts to dragged elements that this element refuses.

			Defaults to `false`: the trigger is active only while an element it accepts is over it. Set
			it to `true` to show that a drop isn't possible, for example when a column is full. See
			`Accept` on @Dropped.
		*/
		public bool Refused { get; set; }

		protected override void OnRooted()
		{
			base.OnRooted();
			if (Source == null && SourceUxClass == null)
			{
				Fuse.Diagnostics.UserError( "Source property or SourceUxClass property has not been set.", this );
				return;
			}
		}
	}

	/**
		Passed to the `Handler` of @Dropped.

		In JavaScript the argument has these properties:

		* `data`: the `Data` of the dragged element's `Dropped`.
		* `target`: the data context of the element that received the drop, for example the item of
		  an `Each` that the target was created from. Missing if the target has no data context.
		* `source`: the data context of the dragged element. Missing if it has no data context.
		* `groupIndex` and `groupSize`: when several elements of a @Draggable.Group are dropped
		  together, the handler is called once per element. `groupSize` is how many were dropped and
		  `groupIndex` the position of this one, `0` for the element the user dragged. `groupSize` is
		  `1` for a single element.
	*/
	public class DroppableEventArgs : EventArgs, IScriptEvent
	{
		internal object Data { get; private set; }
		internal object SourceData { get; private set; }
		internal object TargetData { get; private set; }
		internal int GroupIndex { get; private set; }
		internal int GroupSize { get; private set; }
		public Visual Visual { get; private set; }

		internal DroppableEventArgs(Visual visual, object data, object sourceData, object targetData, int groupIndex, int groupSize)
		{
			Visual = visual;
			Data = data;
			SourceData = sourceData;
			TargetData = targetData;
			GroupIndex = groupIndex;
			GroupSize = groupSize;
		}

		void IScriptEvent.Serialize(IEventSerializer s)
		{
			s.AddObject("data", Data);
			s.AddInt("groupIndex", GroupIndex);
			s.AddInt("groupSize", GroupSize);
			if (SourceData != null)
				s.AddObject("source", SourceData);
			if (TargetData != null)
				s.AddObject("target", TargetData);
		}
	}

	public delegate void DroppableEventHandler(object sender, DroppableEventArgs args);

	/** How @Dropped hands over its `Data`. */
	public enum DataTransferMode
	{
		/** The dragged element keeps its `Data`. */
		Copy,
		/** The dragged element's `Data` is cleared after a target `Handler` received it. */
		Move
	}

	/** What happens when an element is dropped onto a target of its @Dropped. */
	public enum TargetHitAction
	{
		/** The element stays where it was dropped. */
		Stay,
		/** The element moves so that its center lines up with the center of the target. */
		Snap,
		/** The element moves back to its layout position, for drops that copy, such as adding to a cart. */
		Return
	}

	/** What happens when an element is dropped outside every target of its @Dropped. */
	public enum TargetMissAction
	{
		/** The element stays where it was dropped. */
		Stay,
		/** The element moves back to its layout position, and any throw is stopped. */
		Return
	}

	/**
		Pulses when a dragged element is dropped onto a target.

		`Dropped` is used on both sides of a drop:

		* In the dragged element, set `To` to the target element, or `ToTargetUxClass` to a class of
		  targets. The trigger pulses when the pointer is released while the element overlaps a target.
		  `Data` is the value handed to the target, and `TargetMissAction` decides what happens when the
		  element is released outside every target.
		* In the target, set `By` to the dragged element, or `ByUxClass` to a class of dragged
		  elements. The trigger pulses when a matching element is dropped onto it, and its `Handler`
		  receives the dragged element's `Data`.

		When the element overlaps several targets of `ToTargetUxClass`, it is dropped onto the one it
		overlaps the most. Set `AreaThreshold` to require a minimum overlap for the drop.

		An element can have several `Dropped` triggers, for example one for the columns of a board and
		one for a trash zone. `TargetMissAction` then only applies when the element is released outside
		the targets of all of them. When it overlaps targets of more than one of them, it is dropped
		only onto the target it overlaps the most.

		`TargetHitAction="Snap"` moves the element onto the target, centered, and
		`TargetMissAction="Return"` moves it back to where layout placed it. Both animate. The @Drop
		action performs the same drop without dragging, for example from a button. Removing the dragged element while it is being dragged doesn't drop it.

		With `Snap`, both sides pulse once the element has landed on the target, not when the pointer
		is released. A `Handler` can then move the item in your data, for example from a list inside a
		@ScrollView to another list, after the user has seen it snap into place. Grabbing the element
		again before it lands drops it at once; removing it before it lands cancels the drop.

		## Dropping onto items of a list

		Targets created by an `Each` can't be referenced by name, so give them a `ux:Class` and use
		`ToTargetUxClass` and `ByUxClass`. The target's `Handler` gets the data of the item that
		received the drop in `args.target`, and the data of the dragged item in `args.source`:

		```xml
		<JavaScript>
			var Observable = require("FuseJS/Observable");
			var columns = Observable({ name: "Todo" }, { name: "Done" });
			var cards = Observable({ title: "Write docs" }, { title: "Ship it" });
			module.exports = {
				columns: columns,
				cards: cards,
				moveCard: function(args) {
					console.log(args.source.title + " moved to " + args.target.name);
				}
			};
		</JavaScript>
		<Panel ux:Class="CardView" Width="120" Height="40" Color="#2196F3">
			<Text Value="{title}" />
			<Draggable />
			<Dropped ToTargetUxClass="ColumnView" TargetMissAction="Return" />
		</Panel>
		<Panel ux:Class="ColumnView" Width="150" Height="300" Color="#eee">
			<Text Value="{name}" Alignment="Top" />
			<WhileDroppingBy SourceUxClass="CardView">
				<Change this.Color="#cef" />
			</WhileDroppingBy>
			<Dropped ByUxClass="CardView" Handler="{moveCard}" />
		</Panel>
		<StackPanel Alignment="TopLeft">
			<Each Items="{cards}">
				<CardView>
					<WhileDraggingOver ToTargetUxClass="ColumnView" />
				</CardView>
			</Each>
		</StackPanel>
		<StackPanel Orientation="Horizontal" Alignment="Bottom">
			<Each Items="{columns}">
				<ColumnView />
			</Each>
		</StackPanel>
		```

		```xml
		<JavaScript>
			module.exports = {
				item: { id: 42 },
				received: function(args) { console.log("dropped " + args.data.id); }
			};
		</JavaScript>
		<Panel ux:Name="card" Width="60" Height="60" Color="#2196F3" Alignment="TopLeft">
			<Draggable />
			<Dropped To="bin" Data="{item}" TargetMissAction="Return" />
		</Panel>
		<Panel ux:Name="bin" Width="100" Height="100" Color="#ccc" Alignment="BottomRight">
			<Dropped By="card" Handler="{received}">
				<Scale Factor="1.2" Duration="0.2" />
			</Dropped>
		</Panel>
		```

		@mount Physics
		@experimental
	*/
	public class Dropped: DraggableTrigger
	{
		[WeakReference]
		Element _to;

		/** The target element, when this trigger is in the dragged element. */
		public Element To
		{
			get { return _to; }
			set { _to = value; }
		}

		[WeakReference]
		Element _by;

		/** The dragged element, when this trigger is in the target. */
		public Element By
		{
			get { return _by; }
			set { _by = value; }
		}

		/** The `ux:Class` name of the dragged elements, when this trigger is in the target. Use the full name. */
		public string ByUxClass { get; set; }

		object _data;
		/**
			The value handed over by the drop.

			Set it in the dragged element's `Dropped`. On a drop, the target's `Dropped` receives the
			value in its own `Data` and in the `data` property of its `Handler` argument.
		*/
		[UXOriginSetter("SetData")]
		public object Data
		{
			get { return _data; }
			set { SetData(value, null); }
		}

		static Selector _dataName = "Data";
		public void SetData(object value, IPropertyListener origin)
		{
			if (_data != value)
			{
				_data = value;
				OnPropertyChanged(_dataName);
			}
		}

		DataTransferMode _mode = DataTransferMode.Copy;
		/** Whether the dragged element keeps its `Data` after a drop. Defaults to `Copy`. */
		public DataTransferMode DataTranferMode
		{
			get { return _mode; }
			set
			{
				if (_mode != value)
					_mode = value;
			}
		}

		/**
			What happens when the element is dropped onto a target. Defaults to `Stay`.

			`Snap` moves the element so that its center lines up with the center of the target, and
			the drop pulses once it has landed. `Return` moves it back to its layout position, and the
			drop pulses at once.
		*/
		public TargetHitAction TargetHitAction { get; set; }

		TargetMissAction _missAction = TargetMissAction.Stay;
		/** What happens when the element is released outside every target. Defaults to `Stay`. */
		public TargetMissAction TargetMissAction
		{
			get { return _missAction; }
			set
			{
				if (_missAction != value)
					_missAction = value;
			}
		}

		/**
			Called on the target's `Dropped` when an element is dropped onto it.

			See @DroppableEventArgs for the properties of the argument.
		*/
		public event DroppableEventHandler Handler;

		bool _accept = true;
		/**
			Whether this target accepts the drop, when this trigger is in the target.

			Defaults to `true`. Bind it to refuse drops, for example when a column is full or the
			dragged item doesn't fit there. A refused element isn't dropped: it follows the
			`TargetMissAction` of the dragged element, and the target doesn't let an element behind it
			take the drop instead. Show the refusal with `Refused="true"` on @WhileDraggingOver or
			@WhileDroppingBy.

			Changes made from JavaScript arrive a frame or two later, so set it when the drag starts or
			earlier, for example from a @DragStarted handler.

			```xml
			<Panel ux:Class="Column" Color="#eee">
				<Dropped ByUxClass="Card" Accept="{hasRoom}" Handler="{moveCard}" />
				<WhileDroppingBy SourceUxClass="Card" Refused="true">
					<Change this.Color="#fcc" />
				</WhileDroppingBy>
			</Panel>
			```
		*/
		public bool Accept
		{
			get { return _accept; }
			set { _accept = value; }
		}

		internal static bool IsAccepted(Element target, Element source)
		{
			if (target == null || source == null)
				return true;
			var matched = false;
			for (var d = target.FirstChild<Dropped>(); d != null; d = d.NextSibling<Dropped>())
			{
				if (d.By == source || (d.ByUxClass != null && d.ByUxClass == ClassName(source)))
				{
					if (d.Accept)
						return true;
					matched = true;
				}
			}
			return !matched;
		}

		void DroppedAction(Element source, Element to, int index, int count)
		{
			Pulse();
			for (var dropped = to.FirstChild<Dropped>(); dropped != null; dropped = dropped.NextSibling<Dropped>())
			{
				if (dropped.By == source || dropped.ByUxClass == ClassName(source))
				{
					dropped.Pulse();
					dropped.Data = Data;
					if (dropped.Handler != null)
					{
						object sourceData, targetData;
						source.TryGetPrimeDataContext(out sourceData);
						to.TryGetPrimeDataContext(out targetData);
						var args = new DroppableEventArgs(source, Data, sourceData, targetData, index, count);
						dropped.Handler(dropped, args);
						if (DataTranferMode == DataTransferMode.Move)
							Data = null;
					}
				}
			}
		}

		internal Element FindHit(out float ratio)
		{
			ratio = 0;
			var source = Parent as Element;
			if (source == null || (To == null && ToTargetUxClass == null))
				return null;
			return FindDropTarget(source, out ratio);
		}

		internal void DropOn(Body body, Element target)
		{
			var source = Parent as Element;
			if (source != null)
				DropOn(body, source, target);
		}

		internal void Missed(Body body)
		{
			if (TargetMissAction == TargetMissAction.Return && (To != null || ToTargetUxClass != null))
			{
				body.AnimateTo(float2(0));
				var followers = Draggable != null ? Draggable.Followers : null;
				if (followers != null)
				{
					foreach (var f in followers)
					{
						if (f.Body != null)
							f.Body.AnimateTo(float2(0));
					}
				}
			}
		}

		Element FindDropTarget(Element source, out float ratio)
		{
			ratio = 0;
			var threshold = Math.Max(0f, AreaThreshold);
			if (ToTargetUxClass != null)
			{
				var best = FindBestOverlaps(source);
				if (best.OverlappedArea <= threshold)
					return null;
				ratio = best.OverlappedArea;
				return best.OverlappedElement;
			}
			if (To != null)
			{
				var overlap = CheckOverlap(source, To);
				if (overlap > threshold)
				{
					ratio = overlap;
					return To;
				}
			}
			return null;
		}

		internal bool Accepts(Element target)
		{
			return target != null && (target == To ||
				(ToTargetUxClass != null && ClassName(target) == ToTargetUxClass));
		}

		static Dropped FindAccepting(Element source, Element target)
		{
			for (var d = source.FirstChild<Dropped>(); d != null; d = d.NextSibling<Dropped>())
			{
				if (d.Accepts(target))
					return d;
			}
			return null;
		}

		internal void DropOn(Body body, Element source, Element target)
		{
			var followers = Draggable != null && Draggable.Body == body ? Draggable.Followers : null;
			if (followers == null || followers.Count == 0)
			{
				DropOne(body, source, target, 0, 1);
				return;
			}

			var bodies = new List<Body>();
			var drops = new List<Dropped>();
			foreach (var f in followers)
			{
				var fb = f.Body;
				var fe = fb != null ? fb.Visual as Element : null;
				if (fe == null)
					continue;
				var d = FindAccepting(fe, target);
				if (d != null && IsAccepted(target, fe))
				{
					bodies.Add(fb);
					drops.Add(d);
				}
				else
					fb.AnimateTo(float2(0));
			}

			var count = bodies.Count + 1;
			DropOne(body, source, target, 0, count);
			for (int i = 0; i < bodies.Count; i++)
				drops[i].DropAs(TargetHitAction, bodies[i], (Element)bodies[i].Visual, target, i + 1, count);
		}

		void DropOne(Body body, Element source, Element target, int index, int count)
		{
			DropAs(TargetHitAction, body, source, target, index, count);
		}

		void DropAs(TargetHitAction action, Body body, Element source, Element target, int index, int count)
		{
			if (action == TargetHitAction.Snap && body != null)
			{
				var snap = new SnapDrop(this, source, target, index, count);
				body.AnimateTo(body.Position.XY + Overlap.CenterOffset(source, target), snap.Arrived);
				return;
			}
			if (action == TargetHitAction.Return && body != null)
				body.AnimateTo(float2(0));
			DroppedAction(source, target, index, count);
		}

		class SnapDrop
		{
			readonly Dropped _dropped;
			readonly Element _source;
			readonly Element _target;
			readonly int _index;
			readonly int _count;

			public SnapDrop(Dropped dropped, Element source, Element target, int index, int count)
			{
				_dropped = dropped;
				_source = source;
				_target = target;
				_index = index;
				_count = count;
			}

			public void Arrived()
			{
				if (_dropped.IsRootingCompleted && _source.IsRootingCompleted && _target.IsRootingCompleted)
					_dropped.DroppedAction(_source, _target, _index, _count);
			}
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			if (To == null && ToTargetUxClass == null && By == null && ByUxClass == null)
			{
				Fuse.Diagnostics.UserError( "To property or By property has not been set.", this );
				return;
			}
			FindDraggable();
		}

		protected override void OnUnrooted()
		{
			ForgetDraggable();
			base.OnUnrooted();
		}
	}

}