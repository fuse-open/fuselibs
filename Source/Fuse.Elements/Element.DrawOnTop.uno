using Uno;
using Uno.Collections;

namespace Fuse.Elements
{
	internal interface IOnTopTreeRenderer
	{
		void OnTopChanged(Element e, bool onTop);
	}

	public abstract partial class Element
	{
		static List<Element> _onTop;
		static Element _drawingOnTop;
		static int _drawDepth;

		internal static void AddDrawOnTop(Element e)
		{
			if (_onTop == null)
				_onTop = new List<Element>();
			if (_onTop.Contains(e))
				return;
			_onTop.Add(e);
			NotifyOnTopChanged(e, true);
			e.InvalidateVisual();
		}

		internal static void RemoveDrawOnTop(Element e)
		{
			if (_onTop == null || !_onTop.Remove(e))
				return;
			NotifyOnTopChanged(e, false);
			e.InvalidateVisual();
		}

		static void NotifyOnTopChanged(Element e, bool onTop)
		{
			if (!e.IsRootingCompleted)
				return;
			var t = e.TreeRenderer as IOnTopTreeRenderer;
			if (t != null)
				t.OnTopChanged(e, onTop);
		}

		bool SkipForDrawOnTop()
		{
			return _onTop != null && _onTop.Count > 0 && _drawingOnTop != this && _onTop.Contains(this);
		}

		bool IsAncestorOf(Element e)
		{
			for (var p = e.Parent; p != null; p = p.Parent)
				if (p == this)
					return true;
			return false;
		}

		void DrawOnTopElements(DrawContext dc)
		{
			if (_drawDepth != 0 || _drawingOnTop != null || _onTop == null)
				return;
			for (int i = 0; i < _onTop.Count; i++)
			{
				var e = _onTop[i];
				if (!e.IsRootingCompleted || !e.IsVisible || !IsAncestorOf(e))
					continue;
				_drawingOnTop = e;
				try
				{
					e.Draw(dc);
				}
				finally
				{
					_drawingOnTop = null;
				}
			}
		}
	}
}
