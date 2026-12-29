using Uno;
using Uno.Collections;

namespace Fuse.Reactive
{
	public partial class Instantiator
	{
		bool _recycle;
		float _recycleItemSize;
		int _recycleOverscan = 3;
		IRecycleHost _recycleHost;
		Node _topSpacer;
		Node _bottomSpacer;
		int _recycleRetries;
		bool _recycleUpdatePending;
		Action _recycleUpdateAction;
		bool _recycleSettled;
		int _recycleGrowFrom = -1;
		Action _recycleChanged;
		bool _recycleWindowSetByUser;
		bool _recycleWindowWarned;

		internal bool RecycleEnabled
		{
			get { return _recycle; }
			set { _recycle = value; }
		}

		internal float RecycleItemSize
		{
			get { return _recycleItemSize; }
			set { _recycleItemSize = value; RecycleForget(); ScheduleRecycleUpdate(); }
		}

		internal int RecycleOverscan
		{
			get { return _recycleOverscan; }
			set { _recycleOverscan = Math.Max(0, value); ScheduleRecycleUpdate(); }
		}

		internal void RecycleWindowSetByUser()
		{
			_recycleWindowSetByUser = true;
			if (_recycle && IsRootingStarted)
				RecycleWarnWindow();
		}

		void RecycleWarnWindow()
		{
			if (!_recycleWindowSetByUser || _recycleWindowWarned)
				return;
			_recycleWindowWarned = true;
			Fuse.Diagnostics.UserError( "Offset and Limit are set by Recycle, the values given are ignored. Filter the items to show only part of the data", this );
		}

		bool ReuseNodes { get { return Reuse == InstanceReuse.Frame || _recycle; } }

		void RecycleRooted()
		{
			if (!_recycle)
				return;

			_recycleHost = Parent.FindByType<IRecycleHost>();
			if (_recycleHost == null)
			{
				Fuse.Diagnostics.UserError( "Recycle needs to be inside a ScrollView", this );
				return;
			}

			RecycleWarnWindow();
			_recycleSettled = false;
			_recycleRetries = 0;
			Limit = Math.Max(Limit, 1 + 2 * _recycleOverscan);
			if (_recycleChanged == null)
				_recycleChanged = ScheduleRecycleUpdate;
			_recycleHost.RecycleViewChanged += _recycleChanged;
			UpdatedWindowItems += _recycleChanged;
		}

		void RecycleItemsRooted()
		{
			if (_recycleHost == null)
				return;
			RecycleStart();
			var average = RecycleAverage;
			if (_topSpacer == null || average <= 0)
				return;
			_recycleHost.SetRecycleSpacerLength(_topSpacer, Offset == 0 ? 0f : _recycleTop);
			_recycleHost.SetRecycleSpacerLength(_bottomSpacer,
				Math.Max(0, DataCount - Offset - _watcher.WindowItemCount) * average);
		}

		void RecycleUnrooted()
		{
			if (_recycleHost != null)
			{
				_recycleHost.RecycleViewChanged -= _recycleChanged;
				UpdatedWindowItems -= _recycleChanged;
			}
			_recycleHost = null;
			if (Parent != null)
			{
				if (_topSpacer != null)
					Parent.Children.Remove(_topSpacer);
				if (_bottomSpacer != null)
					Parent.Children.Remove(_bottomSpacer);
			}
			_topSpacer = null;
			_bottomSpacer = null;
			_recycleUpdatePending = false;
			_recycleChanged = null;
			_recycleUpdateAction = null;
		}

		void RecycleStart()
		{
			if (_recycleHost == null || !IsRootingStarted || _topSpacer != null)
				return;

			_topSpacer = _recycleHost.CreateRecycleSpacer();
			_bottomSpacer = _recycleHost.CreateRecycleSpacer();
			Parent.InsertAfter(this, _topSpacer);
			Parent.InsertAfter(GetLastNodeFromIndex(_watcher.WindowItemCount - 1), _bottomSpacer);
			ScheduleRecycleUpdate();
		}

		void ScheduleRecycleUpdate()
		{
			if (_recycleHost == null || _recycleUpdatePending)
				return;
			_recycleUpdatePending = true;
			if (_recycleUpdateAction == null)
				_recycleUpdateAction = RecycleUpdate;
			UpdateManager.AddDeferredAction(_recycleUpdateAction);
		}

		Dictionary<int,float> _recycleLengths = new Dictionary<int,float>();
		float _recycleKnownSum;
		int _recycleLastFirst;
		float _recycleTop;
		int _recycleLastTotal;
		float _recycleHint;

		float RecycleAverage
		{
			get
			{
				if (_recycleItemSize > 0)
					return _recycleItemSize;
				if (_recycleLengths.Count > 0)
					_recycleHint = _recycleKnownSum / _recycleLengths.Count;
				return _recycleHint;
			}
		}

		float RecycleLength(int index)
		{
			float v;
			if (_recycleLengths.TryGetValue(index, out v))
				return v;
			return RecycleAverage;
		}

		void RecycleForget()
		{
			_recycleLengths.Clear();
			_recycleKnownSum = 0;
		}

		void RecycleRecord()
		{
			if (_recycleItemSize > 0)
				return;

			var count = _watcher.WindowItemCount;
			Node previous = null;
			var previousIndex = -1;
			var previousStart = 0f;
			for (int i = 0; i < count; ++i)
			{
				var nodes = _watcher.GetWindowItem(i).Nodes;
				if (nodes == null || nodes.Count == 0)
				{
					previous = null;
					continue;
				}

				var start = _recycleHost.GetRecycleStart(nodes[0]);
				if (start < 0)
				{
					previous = null;
					continue;
				}

				if (previous != null)
					RecycleSet(previousIndex, start - previousStart);

				previous = nodes[nodes.Count - 1];
				previousIndex = Offset + i;
				previousStart = start;
			}

			if (previous != null)
			{
				var span = _recycleHost.GetRecycleSpan(previous, previous);
				if (span > 0)
					RecycleSet(previousIndex, span);
			}
		}

		void RecycleSet(int index, float length)
		{
			if (length <= 0)
				return;
			float old;
			if (_recycleLengths.TryGetValue(index, out old))
				_recycleKnownSum -= old;
			_recycleLengths[index] = length;
			_recycleKnownSum += length;
		}

		int RecycleWalk(int from, float fromPosition, float target, int total, out float position)
		{
			var i = from;
			var pos = fromPosition;
			if (target >= pos)
			{
				while (i < total - 1 && pos + RecycleLength(i) <= target)
				{
					pos += RecycleLength(i);
					++i;
				}
			}
			else
			{
				while (i > 0 && pos > target)
				{
					--i;
					pos -= RecycleLength(i);
				}
			}
			position = pos;
			return i;
		}

		void RecycleUpdate()
		{
			_recycleUpdatePending = false;
			if (_recycleHost == null || _topSpacer == null || !IsRootingStarted)
				return;

			float viewStart, viewLength, listStart;
			if (!_recycleHost.GetRecycleView(_topSpacer, out viewStart, out viewLength, out listStart))
			{
				RetryRecycle();
				return;
			}

			var total = DataCount;
			if (total < _recycleLastTotal)
			{
				var hint = RecycleAverage;
				RecycleForget();
				_recycleHint = hint;
				_recycleLastFirst = Math.Min(_recycleLastFirst, Math.Max(0, total - 1));
				_recycleTop = _recycleLastFirst * hint;
			}
			var grewFrom = _recycleLastTotal;
			_recycleLastTotal = total;

			RecycleRecord();
			var average = RecycleAverage;
			if (average <= 0)
			{
				if (total > 0)
					RetryRecycle();
				return;
			}

			if (total == 0)
			{
				_recycleLastFirst = 0;
				_recycleTop = 0;
				_recycleHost.SetRecycleSpacerLength(_topSpacer, 0);
				_recycleHost.SetRecycleSpacerLength(_bottomSpacer, 0);
				return;
			}

			var from = Math.Min(_recycleLastFirst, total - 1);
			var viewTop = viewStart - listStart;
			float position;
			var firstVisible = RecycleWalk(from, _recycleTop, viewTop, total, out position);
			float endPosition;
			var lastVisible = RecycleWalk(firstVisible, position, viewTop + viewLength, total, out endPosition);
			if (lastVisible == total - 1)
			{
				var contentEnd = endPosition + RecycleLength(total - 1);
				if (viewTop > contentEnd - viewLength)
				{
					viewTop = Math.Max(0, contentEnd - viewLength);
					firstVisible = RecycleWalk(lastVisible, endPosition, viewTop, total, out position);
				}
			}

			var first = Math.Max(0, firstVisible - _recycleOverscan);
			var last = Math.Min(total - 1, lastVisible + _recycleOverscan);
			var want = last - first + 1;

			var top = _recycleTop;
			var i = from;
			while (i < first)
			{
				top += RecycleLength(i);
				++i;
			}
			while (i > first)
			{
				--i;
				top -= RecycleLength(i);
			}
			if (first == 0 || top < 0)
				top = 0;

			_recycleGrowFrom = (_recycleSettled && total > grewFrom) ? grewFrom : -1;
			if (want != Limit)
				Limit = want;
			if (first != Offset)
				Offset = first;
			_recycleGrowFrom = -1;
			_recycleSettled = true;

			_recycleLastFirst = first;
			_recycleTop = top;

			_recycleHost.SetRecycleSpacerLength(_topSpacer, top);
			_recycleHost.SetRecycleSpacerLength(_bottomSpacer, Math.Max(0, total - first - want) * average);
		}

		void RetryRecycle()
		{
			if (++_recycleRetries > 120)
				return;
			ScheduleRecycleUpdate();
		}
	}
}
