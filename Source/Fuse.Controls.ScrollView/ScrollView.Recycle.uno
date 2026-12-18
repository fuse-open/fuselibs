using Uno;

using Fuse.Elements;
using Fuse.Reactive;

namespace Fuse.Controls
{
	public partial class ScrollViewBase: IRecycleHost
	{
		event Action _recycleViewChanged;

		event Action IRecycleHost.RecycleViewChanged
		{
			add
			{
				if (_recycleViewChanged == null)
					Placed += OnRecyclePlaced;
				_recycleViewChanged += value;
			}
			remove
			{
				_recycleViewChanged -= value;
				if (_recycleViewChanged == null)
					Placed -= OnRecyclePlaced;
			}
		}

		void OnRecyclePlaced(object s, object args)
		{
			RaiseRecycleViewChanged();
		}

		void RaiseRecycleViewChanged()
		{
			var handler = _recycleViewChanged;
			if (handler != null)
				handler();
		}

		bool RecycleHorizontal { get { return AllowedScrollDirections == ScrollDirections.Horizontal; } }

		Node IRecycleHost.CreateRecycleSpacer()
		{
			return new Panel();
		}

		void IRecycleHost.SetRecycleSpacerLength(Node spacer, float length)
		{
			var p = spacer as Panel;
			if (p == null)
				return;
			if (RecycleHorizontal)
				p.Width = length;
			else
				p.Height = length;
		}

		bool IRecycleHost.GetRecycleView(Node spacer, out float viewStart, out float viewLength, out float spacerStart)
		{
			viewStart = 0;
			viewLength = 0;
			spacerStart = 0;
			var e = spacer as Element;
			if (e == null || !e.HasMarginBox || !e.HasLayoutIn(this))
				return false;

			var position = e.GetLayoutPositionIn(this);
			if (RecycleHorizontal)
			{
				viewStart = ScrollPosition.X;
				viewLength = ActualSize.X;
				spacerStart = position.X;
			}
			else
			{
				viewStart = ScrollPosition.Y;
				viewLength = ActualSize.Y;
				spacerStart = position.Y;
			}
			return viewLength > 0;
		}

		float IRecycleHost.GetRecycleStart(Node node)
		{
			var e = node as Element;
			if (e == null || !e.HasMarginBox || !e.HasLayoutIn(this))
				return -1;

			var p = e.GetLayoutPositionIn(this);
			return RecycleHorizontal ? p.X : p.Y;
		}

		float IRecycleHost.GetRecycleSpan(Node first, Node last)
		{
			var a = first as Element;
			var b = last as Element;
			if (a == null || b == null || !a.HasMarginBox || !b.HasMarginBox || !a.HasLayoutIn(this) || !b.HasLayoutIn(this))
				return 0;

			var pa = a.GetLayoutPositionIn(this);
			var pb = b.GetLayoutPositionIn(this);
			if (RecycleHorizontal)
				return pb.X + b.ActualSize.X - pa.X;
			return pb.Y + b.ActualSize.Y - pa.Y;
		}
	}
}
