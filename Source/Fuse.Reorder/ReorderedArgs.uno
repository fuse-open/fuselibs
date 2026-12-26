using Uno;
using Fuse.Scripting;

namespace Fuse.Gestures
{
	/**
		Passed to the `Reordered` handler of @Reorder.

		In JavaScript the handler gets `from`, `to` and `value`. `from` is the index of the moved item
		in the data, and `to` the index it has once the move is done, so the move can be applied with
		`removeAt(from)` followed by `insertAt(to, item)`. `value` is the @Reorderable.Value of the item.

		`source` and `target` are the @Reorder.Key of the `Reorder` the item came from and the one it
		was dropped on. They are the same unless the item moved between two `Reorder`s of a
		@Reorder.Group; then `from` is an index in the source data and `to` an index in the target data.
	*/
	public class ReorderedArgs : EventArgs, IScriptEvent
	{
		public int From { get; private set; }
		public int To { get; private set; }
		public string Value { get; private set; }
		public string Source { get; private set; }
		public string Target { get; private set; }

		internal ReorderedArgs(int from, int to, string value, string source, string target)
		{
			From = from;
			To = to;
			Value = value;
			Source = source;
			Target = target;
		}

		void IScriptEvent.Serialize(IEventSerializer s)
		{
			s.AddInt("from", From);
			s.AddInt("to", To);
			s.AddString("value", Value);
			s.AddString("source", Source);
			s.AddString("target", Target);
		}
	}

	public delegate void ReorderedHandler(object sender, ReorderedArgs args);
}
