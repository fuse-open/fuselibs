using Uno;

namespace Fuse.Reactive
{
	/** Implemented by a scrolling container so that an @Each with `Recycle` can keep only the rows near the visible area. */
	public interface IRecycleHost
	{
		event Action RecycleViewChanged;
		Node CreateRecycleSpacer();
		void SetRecycleSpacerLength(Node spacer, float length);
		bool GetRecycleView(Node spacer, out float viewStart, out float viewLength, out float spacerStart);
		float GetRecycleStart(Node node);
		float GetRecycleSpan(Node first, Node last);
	}
}
