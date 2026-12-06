using Uno;

using Fuse;

namespace Fuse.Leaks.Test
{
	public sealed class LeakCounter : Behavior
	{
		static int _alive;
		static object _lock = new object();

		public static int Alive
		{
			get { lock (_lock) return _alive; }
		}

		public static void Reset()
		{
			lock (_lock) _alive = 0;
		}

		public LeakCounter()
		{
			lock (_lock) _alive++;
		}

		~LeakCounter()
		{
			lock (_lock) _alive--;
		}
	}
}
