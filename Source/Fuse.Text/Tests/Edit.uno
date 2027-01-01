using Uno;
using Uno.Collections;
using Uno.Testing;

using FuseTest;

using Fuse.Text.Test;

namespace Fuse.Text.Edit.Test
{
	public class EditTest : TestBase
	{
		string[] _singleRunStrings = new string[] {
			"",
			"car",
			"abcxyz",
		};

		string[] _singleDirStrings = new string[] {
			"",
			"car",
			"abc xyz",
			"abc xyz lol",
		};

		string[] _singleLineStrings = new string[] {
			"",
			"car",
			"abc xyz",
			"abc xyz lol",
			"CAR",
			"abc XYZ",
			"ABC xyz",
			"ABC xyz LOL",
			"abc XYZ lol",
			"ABC xyz LOL",
			"ABC XYZ lol",
		};

		string[] _strings = new string[] {
			"",
			"car",
			"abc xyz",
			"abc xyz lol",
			"abc\nxyz lol",
			"abc xyz\nlol",
			"abc\nxyz\nlol",
			"CAR",
			"abc XYZ",
			"ABC xyz",
			"ABC xyz LOL",
			"abc XYZ lol",
			"abc\nXYZ lol",
			"abc XYZ\nlol",
			"abc\nXYZ\nlol",
			"ABC\nxyz LOL",
			"ABC xyz\nLOL",
			"ABC\nxyz\nLOL",
			"ABC xyz\nLOL",
			"\nABC\nxyz\nLOL",
			"\n\nABC\n\nxyz\n\n\nLOL",
		};

		static CaretContext MockCaretContext(string source, int level = 0)
		{
			var pruns = Util.MockPositionedRuns(source, level);
			return new CaretContext(pruns, source);
		}

		[Test]
		public void LeftRightMost()
		{
			for (var level = 0; level < 2; ++level)
			foreach (var source in _strings)
			{
				var cc = MockCaretContext(source, level);
				if (source.Length > 0)
					Assert.IsTrue((int)cc.LeftMost() < (int)cc.RightMost());
				else
					Assert.AreEqual(cc.LeftMost(), cc.RightMost());
			}
		}

		[Test]
		public void MoveRight()
		{
			for (var level = 0; level < 2; ++level)
			foreach (var source in _strings)
			{
				var cc = MockCaretContext(source, level);

				var caret = cc.LeftMost();

				while (true)
				{
					var newCaret = cc.MoveRight(caret);
					if (newCaret == caret)
					{
						caret = newCaret;
						break;
					}
					Assert.IsTrue((int)newCaret > (int)caret, "Moved right: " + caret + " -> " + newCaret);
					caret = newCaret;
				}

				Assert.AreEqual(cc.RightMost(), caret);
			}
		}

		[Test]
		public void MoveLeft()
		{
			for (var level = 0; level < 2; ++level)
			foreach (var source in _strings)
			{
				var cc = MockCaretContext(source, level);

				var caret = cc.RightMost();

				while (true)
				{
					var newCaret = cc.MoveLeft(caret);
					if (newCaret == caret)
					{
						caret = newCaret;
						break;
					}
					Assert.IsTrue((int)newCaret < (int)caret, "Moved left: " + caret + " -> " + newCaret);
					caret = newCaret;
				}

				Assert.AreEqual(cc.LeftMost(), caret);
			}
		}

		[Test]
		public void MoveUpFirstLine()
		{
			var cc = MockCaretContext("abc def");
			var caret = cc.LeftMost();
			while (true)
			{
				var upCaret = cc.MoveUp(caret);
				Assert.AreEqual(cc.LeftMost(), upCaret);
				var newCaret = cc.MoveRight(caret);
				if (newCaret == caret)
				{
					caret = newCaret;
					break;
				}
				caret = newCaret;
			}
		}

		[Test]
		public void MoveDownLastLine()
		{
			var cc = MockCaretContext("abc def");
			var caret = cc.LeftMost();
			while (true)
			{
				var downCaret = cc.MoveDown(caret);
				Assert.AreEqual(cc.RightMost(), downCaret);
				var newCaret = cc.MoveRight(caret);
				if (newCaret == caret)
				{
					caret = newCaret;
					break;
				}
				caret = newCaret;
			}
		}

		[Test]
		public void MoveUp()
		{
			var cc = MockCaretContext("abc\ndef");
			for (int i = 4; i < 8; ++i)
				Assert.AreEqual((CaretIndex)(i - 4), cc.MoveUp((CaretIndex)i));
		}

		[Test]
		public void MoveDown()
		{
			var cc = MockCaretContext("abc\ndef");
			for (int i = 0; i < 4; ++i)
				Assert.AreEqual((CaretIndex)(i + 4), cc.MoveDown((CaretIndex)i));
		}

		[Test]
		public void GetVisualPosition()
		{
			for (var level = 0; level < 2; ++level)
			foreach (var source in _singleLineStrings)
			{
				var cc = MockCaretContext(source, level);
				var lastPosition = float2(-100, 0);
				for (int i = 0; i < source.Length + 1; ++i)
				{
					var position = cc.GetVisualPosition((CaretIndex)i);
					Assert.IsTrue(lastPosition.X < position.X);
				}
			}
		}

		[Test]
		public void GetClosest()
		{
			for (var level = 0; level < 2; ++level)
			foreach (var source in _singleLineStrings)
			{
				var cc = MockCaretContext(source, level);
				var closestLeft = cc.GetClosest(float2(0, 0), 20);
				var closestRight = cc.GetClosest(float2(100, 0), 20);
				if (source.Length > 0)
					Assert.IsTrue((int)closestLeft < (int)closestRight);
			}
		}

		[Test]
		public void InsertLTR()
		{
			foreach (var source in _singleDirStrings)
			{
				var cc = MockCaretContext(source);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Insert('0', ref caret);
					Assert.AreEqual(source.Insert(i, "0"), result);
					Assert.AreEqual((int)caret - 1, i);
				}
			}
		}

		[Test]
		public void InsertRTL()
		{
			foreach (var source in _singleRunStrings)
			{
				var cc = MockCaretContext(source, 1);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Insert('0', ref caret);
					Assert.AreEqual(source.Insert(source.Length - i, "0"), result);
					if (source.Length > 0)
						Assert.AreEqual((int)caret, i);
				}
			}
		}

		[Test]
		public void DeleteLTR()
		{
			foreach (var source in _singleDirStrings)
			{
				var cc = MockCaretContext(source);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Delete(ref caret);
					var ir = i;
					Assert.AreEqual((int)caret, i);
					if (0 <= ir && ir < source.Length)
						Assert.AreEqual(source.DeleteAt(ref ir), result);
					else
						Assert.AreEqual(source, result);
				}
			}
		}

		[Test]
		public void DeleteRTL()
		{
			foreach (var source in _singleRunStrings)
			{
				var cc = MockCaretContext(source, 1);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Delete(ref caret);
					if (i > 0)
					{
						var ir = source.Length - i;
						Assert.AreEqual((int)caret, Math.Max(0, i - 1));
						Assert.AreEqual(source.DeleteAt(ref ir), result);
					}
					else
					{
						Assert.AreEqual((int)caret, i);
						Assert.AreEqual(source, result);
					}
				}
			}
		}

		[Test]
		public void BackspaceLTR()
		{
			foreach (var source in _singleDirStrings)
			{
				var cc = MockCaretContext(source);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Backspace(ref caret);
					if (i > 0)
					{
						Assert.AreEqual((int)caret, i - 1);
						var ir = i - 1;
						Assert.AreEqual(source.DeleteAt(ref ir), result);
					}
					else
					{
						Assert.AreEqual((int)caret, i);
						Assert.AreEqual(source, result);
					}
				}
			}
		}

		[Test]
		public void BackspaceRTL()
		{
			foreach (var source in _singleRunStrings)
			{
				var cc = MockCaretContext(source, 1);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				{
					var caret = (CaretIndex)i;
					var result = cc.Backspace(ref caret);
					if (i < cc.RightMost())
					{
						Assert.AreEqual((int)caret, i);
						var ir = source.Length - i - 1;
						Assert.AreEqual(source.DeleteAt(ref ir), result);
					}
					else
					{
						Assert.AreEqual((int)caret, i);
						Assert.AreEqual(source, result);
					}
				}
			}
		}

		[Test]
		public void DeleteSpanLTR()
		{
			foreach (var source in _singleDirStrings)
			{
				var cc = MockCaretContext(source);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				for (int j = (int)cc.LeftMost(); j <= (int)cc.RightMost(); ++j)
				{
					var caret = (CaretIndex)j;
					var result = cc.DeleteSpan((CaretIndex)i, ref caret);
					if (i == j)
					{
						Assert.AreEqual(i, (int)caret);
					}
					else
					{
						var start = Math.Min(i, j);
						var end = Math.Max(i, j) - 1;
						Assert.AreEqual(start, (int)caret);
						Assert.AreEqual(source.DeleteSpan(start, end), result);
					}
				}
			}
		}

		[Test]
		public void DeleteSpanRTL()
		{
			foreach (var source in _singleRunStrings)
			{
				var cc = MockCaretContext(source, 1);
				for (int i = (int)cc.LeftMost(); i <= (int)cc.RightMost(); ++i)
				for (int j = (int)cc.LeftMost(); j <= (int)cc.RightMost(); ++j)
				{
					var caret = (CaretIndex)j;
					var result = cc.DeleteSpan((CaretIndex)i, ref caret);
					if (i == j)
					{
						Assert.AreEqual(i, (int)caret);
					}
					else
					{
						var start = Math.Max(i, j);
						var end = Math.Min(i, j);
						var startCluster = source.Length - start;
						var endCluster = source.Length - end - 1;
						Assert.AreEqual(end, (int)caret);
						Assert.AreEqual(source.DeleteSpan(startCluster, endCluster), result);
					}
				}
			}
		}

		[Test]
		public void MoveToLineStartAndEnd()
		{
			var cc = MockCaretContext("first\nsecond\nthird");
			// Line 0 ("first"): carets 0..5
			Assert.AreEqual((CaretIndex)0, cc.MoveToLineStart((CaretIndex)3));
			Assert.AreEqual((CaretIndex)5, cc.MoveToLineEnd((CaretIndex)2));
			// Line 1 ("second"): carets 6..12
			Assert.AreEqual((CaretIndex)6, cc.MoveToLineStart((CaretIndex)9));
			Assert.AreEqual((CaretIndex)12, cc.MoveToLineEnd((CaretIndex)7));
			// Line 2 ("third"): carets 13..18
			Assert.AreEqual((CaretIndex)13, cc.MoveToLineStart((CaretIndex)16));
			Assert.AreEqual((CaretIndex)18, cc.MoveToLineEnd((CaretIndex)13));

			var empty = MockCaretContext("");
			Assert.AreEqual(empty.LeftMost(), empty.MoveToLineStart(empty.LeftMost()));
			Assert.AreEqual(empty.RightMost(), empty.MoveToLineEnd(empty.LeftMost()));
		}

		[Test]
		public void MoveWordLeftAndRight()
		{
			var cc = MockCaretContext("foo   bar_1(x, y)\nbaz");
			// Walk forward from start
			var c = cc.LeftMost();
			c = cc.MoveWordRight(c); Assert.AreEqual(3, cc.GetCharIndex(c));  // "foo|"
			c = cc.MoveWordRight(c); Assert.AreEqual(11, cc.GetCharIndex(c)); // "   bar_1|"
			c = cc.MoveWordRight(c); Assert.AreEqual(12, cc.GetCharIndex(c)); // "(|"
			c = cc.MoveWordRight(c); Assert.AreEqual(13, cc.GetCharIndex(c)); // "x|"
			c = cc.MoveWordRight(c); Assert.AreEqual(14, cc.GetCharIndex(c)); // ",|"
			c = cc.MoveWordRight(c); Assert.AreEqual(16, cc.GetCharIndex(c)); // " y|"
			c = cc.MoveWordRight(c); Assert.AreEqual(17, cc.GetCharIndex(c)); // ")|"
			c = cc.MoveWordRight(c); Assert.AreEqual(18, cc.GetCharIndex(c)); // "\n|" (start of "baz")
			c = cc.MoveWordRight(c); Assert.AreEqual(21, cc.GetCharIndex(c)); // "baz|"
			c = cc.MoveWordRight(c); Assert.AreEqual(21, cc.GetCharIndex(c)); // clamp at end

			// Walk backward from end
			c = cc.MoveWordLeft(c); Assert.AreEqual(18, cc.GetCharIndex(c)); // "|baz"
			c = cc.MoveWordLeft(c); Assert.AreEqual(17, cc.GetCharIndex(c)); // ")|" (cross newline)
			c = cc.MoveWordLeft(c); Assert.AreEqual(16, cc.GetCharIndex(c)); // "|)"
			c = cc.MoveWordLeft(c); Assert.AreEqual(15, cc.GetCharIndex(c)); // "|y"
			c = cc.MoveWordLeft(c); Assert.AreEqual(13, cc.GetCharIndex(c)); // "|,"
			c = cc.MoveWordLeft(c); Assert.AreEqual(12, cc.GetCharIndex(c)); // "|x"
			c = cc.MoveWordLeft(c); Assert.AreEqual(11, cc.GetCharIndex(c)); // "|("
			c = cc.MoveWordLeft(c); Assert.AreEqual(6, cc.GetCharIndex(c));  // "|bar_1"
			c = cc.MoveWordLeft(c); Assert.AreEqual(0, cc.GetCharIndex(c));  // "|foo"
			c = cc.MoveWordLeft(c); Assert.AreEqual(0, cc.GetCharIndex(c));  // clamp at start
		}

		[Test]
		public void MoveWordAcrossWindowsLineBreak()
		{
			var cc = MockCaretContext("one\r\ntwo");
			var c = cc.MoveWordRight(cc.LeftMost());
			Assert.AreEqual(3, cc.GetCharIndex(c)); // "one|"
			c = cc.MoveWordRight(c);
			Assert.AreEqual(5, cc.GetCharIndex(c)); // "|two"
			c = cc.MoveWordRight(c);
			Assert.AreEqual(8, cc.GetCharIndex(c)); // "two|"
			c = cc.MoveWordLeft(c);
			Assert.AreEqual(5, cc.GetCharIndex(c));
			c = cc.MoveWordLeft(c);
			Assert.AreEqual(3, cc.GetCharIndex(c));
			c = cc.MoveWordLeft(c);
			Assert.AreEqual(0, cc.GetCharIndex(c));
		}

		[Test]
		public void GetSelectedTextAndCharIndexRoundTrip()
		{
			var cc = MockCaretContext("hello\nworld");
			Assert.AreEqual("hello", cc.GetSelectedText((CaretIndex)0, (CaretIndex)5));
			Assert.AreEqual("hello", cc.GetSelectedText((CaretIndex)5, (CaretIndex)0));
			Assert.AreEqual("lo\nwo", cc.GetSelectedText((CaretIndex)3, (CaretIndex)8));
			Assert.AreEqual("", cc.GetSelectedText((CaretIndex)4, (CaretIndex)4));

			for (int i = 0; i <= 11; ++i)
			{
				var ci = cc.GetCaretIndex(i);
				Assert.AreEqual(i, cc.GetCharIndex(ci));
			}
		}
	}
}
