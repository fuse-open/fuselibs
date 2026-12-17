using Uno;
using Uno.Collections;
using Uno.Testing;
using Uno.Compiler.ExportTargetInterop;

using Fuse;
using Fuse.Controls;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public static class LeakCheck
	{
		public const int Cycles = 10;

		public static int CountKept(Func<Node> make, bool expectDiagnostics = false)
		{
			var run = new Run(make);
			LeakCounter.Reset();
			InPool(run.All);
			if (expectDiagnostics)
			{
				if (run.Diagnostics.Count == 0)
					throw new Exception("No diagnostics while running the case (it may not have reached what it tests)");
			}
			else if (run.Diagnostics.Count > 0)
				throw new Exception("Diagnostics while running the case (it may not have reached what it tests): " + run.Diagnostics[0]);
			return run.Kept;
		}

		public static void AssertFreed(Func<Node> make, int countersPerCase = 1, bool expectDiagnostics = false)
		{
			var kept = CountKept(make, expectDiagnostics);
			Assert.IsTrue(kept <= countersPerCase, "Kept " + kept + " counters (" + countersPerCase + " per case, " + Cycles + " cycles)");
		}

		class Run
		{
			readonly Func<Node> _make;
			Panel _parent;
			TestRootPanel _root;

			public int Kept;
			public readonly List<string> Diagnostics = new List<string>();

			public Run(Func<Node> make)
			{
				_make = make;
			}

			RecordDiagnosticGuard _guard;

			void CollectDiagnostics()
			{
				foreach (var d in _guard.DequeueAll())
					Diagnostics.Add(d.ToString());
			}

			public void All()
			{
				var diagnostics = new RecordDiagnosticGuard();
				_guard = diagnostics;
				try
				{
					_parent = new Panel();
					var root = TestRootPanel.CreateWithChild(_parent, int2(200, 200));
					using (root)
					{
						_root = root;
						for (int i = 0; i < Cycles; i++)
							InPool(Cycle);
						InPool(TwoFrames);
						InPool(CollectDiagnostics);
						Kept = LeakCounter.Alive;
					}
					_parent = null;
					_root = null;
				}
				finally
				{
					CollectDiagnostics();
					diagnostics.Dispose();
				}
			}

			void TwoFrames()
			{
				_root.IncrementFrame();
				_root.IncrementFrame();
			}

			void Cycle()
			{
				var node = _make();
				_parent.Children.Add(node);
				_root.IncrementFrame();
				_root.IncrementFrame();
				_parent.Children.Remove(node);
				_root.IncrementFrame();
			}
		}

		public static void InPool(Action action)
		{
			if defined(CPLUSPLUS)
			{
				extern "uAutoReleasePool __leakCheckPool";
				action();
			}
			else
				action();
		}
	}
}
