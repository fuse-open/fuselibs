using Uno;
using Uno.Testing;

using Fuse.Input;
using FuseTest;

namespace Fuse.Test
{
	public class KeyboardTest : TestBase
	{
		[Test]
		public void NullFocus()
		{
			var p = new UX.KeyboardFocus();
			using (var root = TestRootPanel.CreateWithChild(p))
			using (var keyGlobal = new KeyboardHandler())
			using (var keyB = new KeyboardHandler(p.B))
			using (var trp = new TestRootSingletonsGuard(root))
			{
				//should not crash
				//https://github.com/fusetools/fuselibs-private/issues/2948
				Keyboard.RaiseKeyPressed(Uno.Platform.Key.Left, false, false, false, false);
				Assert.AreEqual(root.RootViewport, keyGlobal.LastKeyPressedArgs.Visual);
				Assert.AreEqual(null, keyB.LastKeyPressedArgs);

				Focus.GiveTo(p.B);
				Keyboard.RaiseKeyPressed(Uno.Platform.Key.B, false, false, false, false);
				Assert.AreEqual(p.B, keyGlobal.LastKeyPressedArgs.Visual);
				Assert.AreEqual(p.B, keyB.LastKeyPressedArgs.Visual);
			}
		}

		class HandleTabBehavior
		{
			public bool ShouldHandle;
			public void OnKeyPressed(object sender, KeyPressedArgs args)
			{
				if (ShouldHandle && args.Key == Uno.Platform.Key.Tab)
					args.IsHandled = true;
			}
		}

		[Test]
		public void TabFocusTraversalRespectsHandled()
		{
			var container = new Fuse.Controls.Panel();
			var first = new Fuse.Controls.Panel();
			var second = new Fuse.Controls.Panel();
			Focus.SetIsFocusable(first, true);
			Focus.SetIsFocusable(second, true);
			container.Children.Add(first);
			container.Children.Add(second);

			var blocker = new HandleTabBehavior();
			using (var root = TestRootPanel.CreateWithChild(container))
			using (var trp = new TestRootSingletonsGuard(root))
			{
				Keyboard.KeyPressed.AddHandler(first, blocker.OnKeyPressed);
				try
				{
					Focus.GiveTo(first);
					Assert.AreEqual(first, Focus.FocusedVisual);

					// When focused control handles Tab (e.g. multiline TextView), focus stays put
					blocker.ShouldHandle = true;
					var handledArgs = new Uno.Platform.KeyEventArgs(Uno.Platform.Key.Tab, (Uno.Platform.EventModifiers)0, null);
					KeyboardBootstrapper.OnKeyPressed(null, handledArgs);
					Assert.IsTrue(handledArgs.Handled);
					Assert.AreEqual(first, Focus.FocusedVisual);

					// When unhandled, Tab still moves focus normally
					blocker.ShouldHandle = false;
					var unhandledArgs = new Uno.Platform.KeyEventArgs(Uno.Platform.Key.Tab, (Uno.Platform.EventModifiers)0, null);
					KeyboardBootstrapper.OnKeyPressed(null, unhandledArgs);
					Assert.AreEqual(second, Focus.FocusedVisual);
				}
				finally
				{
					Keyboard.KeyPressed.RemoveHandler(first, blocker.OnKeyPressed);
					Focus.Release();
				}
			}
		}

	}
}
