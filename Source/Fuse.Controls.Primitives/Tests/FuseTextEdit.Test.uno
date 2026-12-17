using Uno;
using Uno.Testing;
using Uno.Platform;
using Fuse.Controls;
using Fuse.Input;
using FuseTest;

namespace Fuse.Controls.Primitives.Test
{
	public class FuseTextEditTest : TestBase
	{
		class MockClipboard
		{
			public string Text;
			public bool IsLocked;
			public MockClipboard(string initial) { Text = initial; }
			public string Get() { return Text; }
			public bool Set(string s)
			{
				if (IsLocked)
					return false;
				Text = s;
				return true;
			}
		}

		static void TypeText(string text)
		{
			var target = Focus.FocusedVisual;
			Assert.IsTrue(target != null, "Expected a focused visual");
			TextService.TextEntered.RaiseWithBubble(new TextEnteredArgs(text, target));
		}

		// Half of a surrogate pair. As a string literal it gets lost when Uno reads the file from its cache.
		static string Half(int code)
		{
			return ((char)code).ToString();
		}

		static bool Press(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, false, false, false, false);
		}

		static bool PressShift(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, false, false, true, false);
		}

		static bool PressCtrl(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, false, true, false, false);
		}

		static bool PressCtrlShift(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, false, true, true, false);
		}

		static bool PressMeta(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, true, false, false, false);
		}

		static bool PressCtrlAlt(Key key)
		{
			return Keyboard.RaiseKeyPressed(key, false, true, false, true);
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void ReadOnlyBlocksMutationsAllowsCopy()
		{
			var clipboard = new MockClipboard("seed");
			DesktopClipboard.GetTextOverride = clipboard.Get;
			DesktopClipboard.SetTextOverride = clipboard.Set;
			try
			{
				var tv = new TextView { Value = "hello", IsReadOnly = true, Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					TypeText("X");
					Assert.AreEqual("hello", tv.Value);

					Assert.IsFalse(Press(Key.Tab));
					Press(Key.Enter);
					Press(Key.Delete);
					Press(Key.Backspace);
					Assert.AreEqual("hello", tv.Value);

					// Select all & copy works on read-only controls
					PressCtrl(Key.A);
					PressCtrl(Key.C);
					Assert.AreEqual("hello", clipboard.Text);

					// Cut, paste, undo do not mutate read-only controls
					clipboard.Text = "pasted";
					PressCtrl(Key.X);
					PressCtrl(Key.V);
					PressCtrl(Key.Z);
					Assert.AreEqual("hello", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
				DesktopClipboard.GetTextOverride = null;
				DesktopClipboard.SetTextOverride = null;
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void ControlCharTextEnteredPreservesSelection()
		{
			try
			{
				var tv = new TextView { Value = "hello", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);
					PressCtrl(Key.A);
					TypeText("\u001b");
					Assert.AreEqual("hello", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void TabInsertsIndentInMultilineNotSingleLine()
		{
			try
			{
				var tv = new TextView { Value = "abc", Width = 300, Height = 100 };
				var ti = new TextInput { Value = "abc", Width = 300, Height = 40 };
				var sp = new StackPanel();
				sp.Children.Add(tv);
				sp.Children.Add(ti);
				using (var root = TestRootPanel.CreateWithChild(sp, int2(400, 400)))
				{
					root.StepFrame();

					Focus.GiveTo(tv);
					Assert.IsTrue(Press(Key.Tab));
					Assert.AreEqual("    abc", tv.Value);

					// Shift+Tab remains unhandled so keyboard focus can still leave the TextView
					Assert.IsFalse(PressShift(Key.Tab));
					Assert.AreEqual("    abc", tv.Value);

					// Single-line TextInput leaves Tab unhandled for focus navigation
					Focus.GiveTo(ti);
					Assert.IsFalse(Press(Key.Tab));
					Assert.AreEqual("abc", ti.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void EnterReplacesSelectionCleanly()
		{
			try
			{
				var tv = new TextView { Value = "abcdef", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);
					Press(Key.Right);
					Press(Key.Right);
					PressShift(Key.Right);
					PressShift(Key.Right);
					// Selected "cd", press Enter -> "ab\nef"
					Press(Key.Enter);
					Assert.AreEqual("ab\nef", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void LineScopedHomeEndAndDocumentCtrlHomeEnd()
		{
			try
			{
				var tv = new TextView { Value = "first\nsecond\nthird", Width = 300, Height = 200 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					// Caret at 0 ("|first") -> move down to line 2 ("|second"), right 3 ("sec|ond")
					Press(Key.Down);
					Press(Key.Right);
					Press(Key.Right);
					Press(Key.Right);

					// Home -> start of current line ("second")
					Press(Key.Home);
					TypeText("[");
					Assert.AreEqual("first\n[second\nthird", tv.Value);

					// End -> end of current line ("[second")
					Press(Key.End);
					TypeText("]");
					Assert.AreEqual("first\n[second]\nthird", tv.Value);

					// Shift+Home -> select current line and delete it
					PressShift(Key.Home);
					Press(Key.Backspace);
					Assert.AreEqual("first\n\nthird", tv.Value);

					// Ctrl+Home -> start of document
					PressCtrl(Key.Home);
					TypeText("^");
					Assert.AreEqual("^first\n\nthird", tv.Value);

					// Ctrl+End -> end of document
					PressCtrl(Key.End);
					TypeText("$");
					Assert.AreEqual("^first\n\nthird$", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void WordNavigationCtrlLeftRightAndSelection()
		{
			try
			{
				var tv = new TextView { Value = "foo bar baz", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					// Jump to end, then one word left -> before "baz"
					PressCtrl(Key.End);
					PressCtrl(Key.Left);
					TypeText("*");
					Assert.AreEqual("foo bar *baz", tv.Value);

					// Jump back to start, then Shift+Ctrl+Right to select "foo"
					PressCtrl(Key.Home);
					PressCtrlShift(Key.Right);
					TypeText("vec3");
					Assert.AreEqual("vec3 bar *baz", tv.Value);

					// Ctrl+Right skips " " and "bar" -> right after "bar"
					PressCtrl(Key.Right);
					TypeText("!");
					Assert.AreEqual("vec3 bar! *baz", tv.Value);

					// Shift+Ctrl+Left selects "!" then "bar"
					PressCtrlShift(Key.Left);
					PressCtrlShift(Key.Left);
					Press(Key.Backspace);
					Assert.AreEqual("vec3  *baz", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void UndoRedoHistoryAndExternalReset()
		{
			try
			{
				var tv = new TextView { Value = "hello", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					PressCtrl(Key.End);
					TypeText(" world");
					Assert.AreEqual("hello world", tv.Value);

					TypeText("!");
					Assert.AreEqual("hello world!", tv.Value);

					// Ctrl+Z undoes "!"
					PressCtrl(Key.Z);
					Assert.AreEqual("hello world", tv.Value);

					// Ctrl+Z undoes " world"
					PressCtrl(Key.Z);
					Assert.AreEqual("hello", tv.Value);

					// Extra Ctrl+Z on empty stack is a safe no-op
					PressCtrl(Key.Z);
					Assert.AreEqual("hello", tv.Value);

					// Ctrl+Y redoes " world"
					PressCtrl(Key.Y);
					Assert.AreEqual("hello world", tv.Value);

					// Ctrl+Shift+Z redoes "!"
					PressCtrlShift(Key.Z);
					Assert.AreEqual("hello world!", tv.Value);

					// Undo + new edit clears redo branch and restores caret position
					PressCtrl(Key.Z);
					TypeText("?");
					Assert.AreEqual("hello world?", tv.Value);
					PressCtrl(Key.Y);
					Assert.AreEqual("hello world?", tv.Value);

					// External programmatic Value replacement clears undo stack
					tv.Value = "fresh";
					PressCtrl(Key.Z);
					Assert.AreEqual("fresh", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void UndoHistoryIsBounded()
		{
			try
			{
				var tv = new TextView { Value = "", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					for (int i = 0; i < 105; ++i)
						TypeText("a");
					Assert.AreEqual(105, tv.Value.Length);

					// 100 undos unwind the bounded history; further undos are no-ops
					for (int i = 0; i < 110; ++i)
						PressCtrl(Key.Z);
					Assert.AreEqual(5, tv.Value.Length);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void EmojiIsOneUndoStep()
		{
			try
			{
				var tv = new TextView { Value = "x", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);
					PressCtrl(Key.Home);

					// Windows raises an event for each half
					TypeText(Half(0xD83D));
					Assert.AreEqual("x", tv.Value);
					TypeText(Half(0xDE00));
					Assert.AreEqual("\uD83D\uDE00x", tv.Value);

					PressCtrl(Key.Z);
					Assert.AreEqual("x", tv.Value);

					// A half that is left alone is dropped
					TypeText(Half(0xD83D));
					TypeText("a");
					Assert.AreEqual("ax", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void EmptySelectionDoesNotSwallowKeys()
		{
			try
			{
				var tv = new TextView { Value = "abc", Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);

					PressCtrl(Key.End);
					PressShift(Key.Left);
					PressShift(Key.Right);
					Press(Key.Left);
					TypeText("1");
					Assert.AreEqual("ab1c", tv.Value);

					PressShift(Key.Left);
					PressShift(Key.Right);
					Press(Key.Backspace);
					Assert.AreEqual("abc", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void SelectAllIncludesRightToLeftText()
		{
			var clipboard = new MockClipboard("");
			DesktopClipboard.SetTextOverride = clipboard.Set;
			try
			{
				var text = "abc \u05E9\u05DC\u05D5\u05DD";
				var tv = new TextView { Value = text, Width = 300, Height = 100 };
				using (var root = TestRootPanel.CreateWithChild(tv, int2(400, 400)))
				{
					root.StepFrame();
					Focus.GiveTo(tv);
					PressCtrl(Key.A);
					PressCtrl(Key.C);
					Assert.AreEqual(text, clipboard.Text);
				}
			}
			finally
			{
				Focus.Release();
				DesktopClipboard.SetTextOverride = null;
			}
		}

		[Test]
		public extern(!Mobile && USE_HARFBUZZ) void ClipboardCopyCutPasteAndSanitization()
		{
			var clipboard = new MockClipboard("");
			DesktopClipboard.GetTextOverride = clipboard.Get;
			DesktopClipboard.SetTextOverride = clipboard.Set;
			try
			{
				var tv = new TextView { Value = "alpha beta", Width = 300, Height = 100 };
				var ti = new TextInput { Value = "", Width = 300, Height = 40 };
				var pw = new TextInput { Value = "secret", IsPassword = true, Width = 300, Height = 40 };
				var sp = new StackPanel();
				sp.Children.Add(tv);
				sp.Children.Add(ti);
				sp.Children.Add(pw);
				using (var root = TestRootPanel.CreateWithChild(sp, int2(400, 400)))
				{
					root.StepFrame();

					// Select "alpha", copy, jump to end, paste
					Focus.GiveTo(tv);
					PressCtrlShift(Key.Right);
					PressCtrl(Key.C);
					Assert.AreEqual("alpha", clipboard.Text);

					PressCtrl(Key.End);
					TypeText(" ");
					PressCtrl(Key.V);
					Assert.AreEqual("alpha beta alpha", tv.Value);

					// Cut last word ("alpha")
					PressCtrlShift(Key.Left);
					PressCtrl(Key.X);
					Assert.AreEqual("alpha", clipboard.Text);
					Assert.AreEqual("alpha beta ", tv.Value);

					// Undo restores cut text
					PressCtrl(Key.Z);
					Assert.AreEqual("alpha beta alpha", tv.Value);

					// Cut keeps the text when the clipboard doesn't take it
					clipboard.IsLocked = true;
					PressCtrlShift(Key.Left);
					PressCtrl(Key.X);
					Assert.AreEqual("alpha beta alpha", tv.Value);
					clipboard.IsLocked = false;

					// Paste normalizes CRLF and tabs in multiline
					clipboard.Text = "line1\r\n\tline2";
					PressCtrl(Key.A);
					PressCtrl(Key.V);
					Assert.AreEqual("line1\n    line2", tv.Value);

					// Single-line paste flattens newlines to spaces and respects MaxLength
					Focus.GiveTo(ti);
					ti.MaxLength = 9;
					clipboard.Text = "one\r\ntwo\nthree";
					PressMeta(Key.V);
					Assert.AreEqual("one two t", ti.Value);

					// Password field blocks copy/cut
					clipboard.Text = "keep";
					Focus.GiveTo(pw);
					PressCtrl(Key.A);
					PressCtrl(Key.C);
					PressCtrl(Key.X);
					Assert.AreEqual("keep", clipboard.Text);
					Assert.AreEqual("secret", pw.Value);

					// AltGr (Ctrl+Alt) must not trigger shortcuts
					Focus.GiveTo(tv);
					PressCtrlAlt(Key.A);
					PressCtrlAlt(Key.Z);
					Assert.AreEqual("line1\n    line2", tv.Value);
				}
			}
			finally
			{
				Focus.Release();
				DesktopClipboard.GetTextOverride = null;
				DesktopClipboard.SetTextOverride = null;
			}
		}
	}
}
