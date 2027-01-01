using Fuse.Controls.FuseTextRenderer;
using Fuse.Drawing;
using Fuse.Gestures;
using Fuse.Input;
using Fuse.Text.Edit;
using Fuse.Text;
using Uno.Collections;
using Uno.Platform.EventSources;
using Uno.Text;
using Uno.UX;
using Uno;

namespace Fuse.Controls
{
	extern (!Mobile) class FuseTextEdit : TextEdit, INotifyFocus
	{
		struct EditSnapshot
		{
			public readonly string Text;
			public readonly int CaretCharIndex;

			public EditSnapshot(string text, int caretCharIndex)
			{
				Text = text;
				CaretCharIndex = caretCharIndex;
			}
		}

		const string TabIndent = "    ";
		const int MaxUndoHistory = 100;

		static SwipeGestureHelper _horizontalGesture = new SwipeGestureHelper(15.0f,
			new DegreeSpan(45.0f, 135.0f), // Right
			new DegreeSpan(-45.0f, -135.0f)); // Left

		double _caretBlinkTime;
		float _caretBlinkIntensity;
		SolidColor _caretBrush = new SolidColor();
		SolidColor _selectionBrush = new SolidColor();
		bool _isSelecting = false;
		CaretIndex _selectionStart;
		CaretIndex _caretIndex;
		int _pressedPointIndex = -1;
		float2 _pressedCoord;
		readonly List<EditSnapshot> _undoStack = new List<EditSnapshot>();
		readonly List<EditSnapshot> _redoStack = new List<EditSnapshot>();
		bool _isApplyingInternalEdit;

		TextRenderer TextRenderer { get { return _textRenderer as TextRenderer; } }

		public FuseTextEdit(bool isMultiLine)
			: base(isMultiLine)
		{
			TextService.TextEntered.AddHandler(this, OnTextEntered);

			Pointer.Pressed.AddHandler(this, OnPointerPressed);
			Pointer.Moved.AddHandler(this, OnPointerMoved);
			Pointer.Released.AddHandler(this, OnPointerReleased);

			Keyboard.KeyPressed.AddHandler(this, OnKeyPressed);
		}

		bool UsePlaceholder
		{
			get { return string.IsNullOrEmpty(Value); }
		}

		static string MakePassword(string str)
		{
			if (string.IsNullOrEmpty(str)) return str;

			return string.Empty.PadRight(str.Length, '\u2022');
		}

		internal override string RenderValue
		{
			get
			{
				return UsePlaceholder
					? PlaceholderText
					: (IsPassword
						? MakePassword(Value)
						: Value);
			}
		}

		internal override float4 RenderColor
		{
			get { return UsePlaceholder ? PlaceholderColor : Color; }
		}

		static List<List<PositionedRun>> _placeholderPositionedRuns
			= new List<List<PositionedRun>>();

		CaretContext CreateCaretContext()
		{
			// When rendering the placeholder the text-renderer's positioned runs
			// shouldn't be used for the caret since they don't correspond to the text
			// that the user is entering.
			var positionedRuns = UsePlaceholder
				? _placeholderPositionedRuns
				: TextRenderer.GetPositionedRuns();
			return new CaretContext(positionedRuns, Value);
		}

		protected override void OnValueChanged(IPropertyListener origin)
		{
			_isSelecting = false;
			if (!_isApplyingInternalEdit)
			{
				_undoStack.Clear();
				_redoStack.Clear();
			}
			base.OnValueChanged(origin);
		}

		void INotifyFocus.OnFocusGained()
		{
			_isSelecting = false;
			_caretBlinkTime = Time.FrameTime;
			TextSource.BeginTextInput(0);
			InvalidateVisual();
			UpdateManager.AddAction(AnimateCaret);
		}

		void INotifyFocus.OnFocusLost()
		{
			UpdateManager.RemoveAction(AnimateCaret);
			_isSelecting = false;
			_pendingSurrogate = "";
			TextSource.EndTextInput();
			InvalidateVisual();
		}

		static bool IsHighSurrogate(char c) { return c >= '\uD800' && c <= '\uDBFF'; }
		static bool IsLowSurrogate(char c) { return c >= '\uDC00' && c <= '\uDFFF'; }

		// Windows raises an event for each half of a character outside the BMP, e.g. an emoji.
		// The first half waits here for the second one.
		string _pendingSurrogate = "";

		void OnTextEntered(object sender, TextEnteredArgs args)
		{
			args.IsHandled = true;
			if (IsReadOnly || string.IsNullOrEmpty(args.Text))
				return;

			var text = args.Text;
			if (_pendingSurrogate.Length > 0 && IsLowSurrogate(text[0]))
				text = _pendingSurrogate + text;
			_pendingSurrogate = "";

			if (IsHighSurrogate(text[text.Length - 1]))
			{
				_pendingSurrogate = text.Substring(text.Length - 1);
				text = text.Substring(0, text.Length - 1);
			}

			var sb = new StringBuilder();
			foreach (var c in text)
			{
				if (c == '\n' || c == '\r' || Char.IsControl(c))
					continue;
				sb.Append(c);
			}

			if (sb.Length == 0)
				return;

			ReplaceSelectionOrInsert(sb.ToString());
		}

		void OnPointerPressed(object sender, PointerPressedArgs c)
		{
			if (_pressedPointIndex == -1)
			{
				_pressedPointIndex = c.PointIndex;
				_pressedCoord = c.WindowPoint;

				if (Focus.IsWithin(this))
					c.TryHardCapture(this, OnLostCapture);
				else
					c.TrySoftCapture(this, OnLostCapture);

				var pos = WindowToLocal(c.WindowPoint) * Viewport.PixelsPerPoint;
				var caretContext = CreateCaretContext();
				_selectionStart = caretContext.GetClosest(pos, TextRenderer.Font.Value.LineHeight);
				_caretIndex = _selectionStart;
			}
		}

		void OnLostCapture()
		{
			_isSelecting = false;
			_pressedPointIndex = -1;
		}

		void OnPointerMoved(object sender, PointerMovedArgs c)
		{
			if (_pressedPointIndex != c.PointIndex)
				return;

			var pos = WindowToLocal(c.WindowPoint) * Viewport.PixelsPerPoint;
			var caretContext = CreateCaretContext();
			_caretIndex = caretContext.GetClosest(pos, TextRenderer.Font.Value.LineHeight);
			_isSelecting = true;

			if (c.IsHardCapturedTo(this))
			{
				c.IsHandled = true;
			}
			else if (c.IsSoftCapturedTo(this))
			{
				if (_horizontalGesture.IsWithinBounds(c.WindowPoint - _pressedCoord))
				{
					c.TryHardCapture(this, OnLostCapture);
					Focus.GiveTo(this);
				}
			}
		}

		void OnPointerReleased(object sender, PointerReleasedArgs c)
		{
			if (_pressedPointIndex != c.PointIndex)
				return;

			if (_selectionStart == _caretIndex)
				_isSelecting = false;

			if (c.IsHardCapturedTo(this))
			{
				c.ReleaseCapture(this);
				c.IsHandled = true;
			}
			else if (c.IsSoftCapturedTo(this))
			{
				c.ReleaseCapture(this);
			}
			_pressedPointIndex = -1;
		}

		static bool IsShortcutModifier(KeyPressedArgs args)
		{
			return (args.IsMetaKeyPressed || args.IsControlKeyPressed) && !args.IsAltKeyPressed;
		}

		void OnKeyPressed(object sender, KeyPressedArgs args)
		{
			var caretContext = CreateCaretContext();
			var shortcut = IsShortcutModifier(args);
			var recognized = false;

			// Shift+Right and then Shift+Left leave nothing selected.
			if (_isSelecting && caretContext.GetCharIndex(_selectionStart) == caretContext.GetCharIndex(_caretIndex))
				_isSelecting = false;

			switch (args.Key)
			{
				case Uno.Platform.Key.A:
					if (shortcut && !args.IsShiftKeyPressed)
					{
						// Not LeftMost and RightMost: right-to-left text ends on the left.
						_selectionStart = caretContext.GetCaretIndex(0);
						_caretIndex = caretContext.GetCaretIndex((Value ?? "").Length);
						_isSelecting = _selectionStart != _caretIndex;
						recognized = true;
					}
					break;
				case Uno.Platform.Key.C:
					if (shortcut && !args.IsShiftKeyPressed)
					{
						CopySelection(caretContext);
						recognized = true;
					}
					break;
				case Uno.Platform.Key.X:
					if (shortcut && !args.IsShiftKeyPressed)
					{
						if (!IsReadOnly && CopySelection(caretContext))
							ReplaceSelectionOrInsert("");
						recognized = true;
					}
					break;
				case Uno.Platform.Key.V:
					if (shortcut && !args.IsShiftKeyPressed)
					{
						if (!IsReadOnly)
							PasteFromClipboard();
						recognized = true;
					}
					break;
				case Uno.Platform.Key.Z:
					if (shortcut)
					{
						if (!IsReadOnly)
						{
							if (args.IsShiftKeyPressed)
								Redo();
							else
								Undo();
						}
						recognized = true;
					}
					break;
				case Uno.Platform.Key.Y:
					if (shortcut && !args.IsShiftKeyPressed)
					{
						if (!IsReadOnly)
							Redo();
						recognized = true;
					}
					break;
				case Uno.Platform.Key.Left:
					if (shortcut)
					{
						MovementKeyPressed(args.IsShiftKeyPressed);
						_caretIndex = caretContext.MoveWordLeft(_caretIndex);
					}
					else if (!args.IsShiftKeyPressed && _isSelecting)
					{
						_caretIndex = (CaretIndex)Math.Min((int)_selectionStart, (int)_caretIndex);
						_isSelecting = false;
					}
					else
					{
						MovementKeyPressed(args.IsShiftKeyPressed);
						_caretIndex = caretContext.MoveLeft(_caretIndex);
					}
					recognized = true;
					break;
				case Uno.Platform.Key.Right:
					if (shortcut)
					{
						MovementKeyPressed(args.IsShiftKeyPressed);
						_caretIndex = caretContext.MoveWordRight(_caretIndex);
					}
					else if (!args.IsShiftKeyPressed && _isSelecting)
					{
						_caretIndex = (CaretIndex)Math.Max((int)_selectionStart, (int)_caretIndex);
						_isSelecting = false;
					}
					else
					{
						MovementKeyPressed(args.IsShiftKeyPressed);
						_caretIndex = caretContext.MoveRight(_caretIndex);
					}
					recognized = true;
					break;
				case Uno.Platform.Key.Up:
					MovementKeyPressed(args.IsShiftKeyPressed);
					_caretIndex = caretContext.MoveUp(_caretIndex);
					recognized = true;
					break;
				case Uno.Platform.Key.Down:
					MovementKeyPressed(args.IsShiftKeyPressed);
					_caretIndex = caretContext.MoveDown(_caretIndex);
					recognized = true;
					break;
				case Uno.Platform.Key.Home:
					MovementKeyPressed(args.IsShiftKeyPressed);
					_caretIndex = shortcut
						? caretContext.LeftMost()
						: caretContext.MoveToLineStart(_caretIndex);
					recognized = true;
					break;
				case Uno.Platform.Key.End:
					MovementKeyPressed(args.IsShiftKeyPressed);
					_caretIndex = shortcut
						? caretContext.RightMost()
						: caretContext.MoveToLineEnd(_caretIndex);
					recognized = true;
					break;
				case Uno.Platform.Key.Tab:
					if (IsMultiline && !IsReadOnly && !shortcut && !args.IsShiftKeyPressed && !args.IsAltKeyPressed)
					{
						ReplaceSelectionOrInsert(TabIndent);
						recognized = true;
					}
					break;
				default: break;
			}

			if (!IsReadOnly)
			{
				switch (args.Key)
				{
					case Uno.Platform.Key.Enter:
						if (IsMultiline)
						{
							ReplaceSelectionOrInsert("\n");
							recognized = true;
						}
						else if (TextSource.IsTextInputActive)
						{
							OnAction(TextInputActionType.Primary);
							recognized = true;
						}
						break;
					case Uno.Platform.Key.Delete:
						if (_isSelecting)
						{
							ReplaceSelectionOrInsert("");
						}
						else
						{
							var oldValue = Value ?? "";
							var oldCharIndex = caretContext.GetCharIndex(_caretIndex);
							var nextCaret = _caretIndex;
							var newValue = caretContext.Delete(ref nextCaret);
							if (newValue != oldValue)
							{
								PushUndoSnapshot(oldValue, oldCharIndex);
								ApplyValueWithoutHistory(newValue);
								_caretIndex = nextCaret;
							}
						}
						recognized = true;
						break;
					case Uno.Platform.Key.Backspace:
						if (_isSelecting)
						{
							ReplaceSelectionOrInsert("");
						}
						else
						{
							var oldValue = Value ?? "";
							var oldCharIndex = caretContext.GetCharIndex(_caretIndex);
							var nextCaret = _caretIndex;
							var newValue = caretContext.Backspace(ref nextCaret);
							if (newValue != oldValue)
							{
								PushUndoSnapshot(oldValue, oldCharIndex);
								ApplyValueWithoutHistory(newValue);
								_caretIndex = nextCaret;
							}
						}
						recognized = true;
						break;
					default: break;
				}
			}

			if (recognized)
			{
				_caretBlinkTime = Time.FrameTime;
				args.IsHandled = true;
				InvalidateVisual();
			}
		}

		bool CopySelection(CaretContext caretContext)
		{
			if (IsPassword || !_isSelecting)
				return false;

			return DesktopClipboard.SetText(caretContext.GetSelectedText(_selectionStart, _caretIndex));
		}

		void PasteFromClipboard()
		{
			var sanitized = SanitizeClipboardText(DesktopClipboard.GetText());
			if (sanitized.Length > 0)
				ReplaceSelectionOrInsert(sanitized);
		}

		string SanitizeClipboardText(string text)
		{
			if (string.IsNullOrEmpty(text))
				return "";

			var sb = new StringBuilder();
			for (int i = 0; i < text.Length; ++i)
			{
				var c = text[i];
				if (c == '\r')
				{
					if (i + 1 < text.Length && text[i + 1] == '\n')
						++i;
					sb.Append(IsMultiline ? '\n' : ' ');
				}
				else if (c == '\n')
				{
					sb.Append(IsMultiline ? '\n' : ' ');
				}
				else if (c == '\t')
				{
					sb.Append(IsMultiline ? TabIndent : " ");
				}
				else if (!Char.IsControl(c))
				{
					sb.Append(c);
				}
			}
			return sb.ToString();
		}

		void ReplaceSelectionOrInsert(string insertText)
		{
			var caretContext = CreateCaretContext();
			var oldValue = Value ?? "";
			var oldCaretChar = caretContext.GetCharIndex(_caretIndex);

			int selStart;
			int selEnd;
			if (_isSelecting)
			{
				var a = caretContext.GetCharIndex(_selectionStart);
				var b = oldCaretChar;
				selStart = Math.Min(a, b);
				selEnd = Math.Max(a, b);
			}
			else
			{
				selStart = oldCaretChar;
				selEnd = oldCaretChar;
			}

			if (MaxLength > 0)
			{
				var remainingLength = oldValue.Length - (selEnd - selStart);
				var available = Math.Max(0, MaxLength - remainingLength);
				if (insertText.Length > available)
				{
					var cut = available;
					if (cut > 0 && cut < insertText.Length && IsHighSurrogate(insertText[cut - 1]))
						--cut;
					insertText = insertText.Substring(0, cut);
				}
			}

			var newValue = oldValue.SafeSubstring(0, selStart) + insertText + oldValue.SafeSubstring(selEnd);
			if (newValue == oldValue)
			{
				_isSelecting = false;
				return;
			}

			PushUndoSnapshot(oldValue, oldCaretChar);
			ApplyValueWithoutHistory(newValue);
			_isSelecting = false;
			_caretIndex = CreateCaretContext().GetCaretIndex(selStart + insertText.Length);
			_caretBlinkTime = Time.FrameTime;
		}

		void PushUndoSnapshot(string text, int caretCharIndex)
		{
			_undoStack.Add(new EditSnapshot(text, caretCharIndex));
			if (_undoStack.Count > MaxUndoHistory)
				_undoStack.RemoveAt(0);
			_redoStack.Clear();
		}

		void ApplyValueWithoutHistory(string newValue)
		{
			_isApplyingInternalEdit = true;
			try
			{
				Value = newValue;
			}
			finally
			{
				_isApplyingInternalEdit = false;
			}
		}

		void Undo()
		{
			if (_undoStack.Count == 0)
				return;

			var currentCaretChar = CreateCaretContext().GetCharIndex(_caretIndex);
			_redoStack.Add(new EditSnapshot(Value ?? "", currentCaretChar));
			if (_redoStack.Count > MaxUndoHistory)
				_redoStack.RemoveAt(0);

			var prev = _undoStack[_undoStack.Count - 1];
			_undoStack.RemoveAt(_undoStack.Count - 1);

			ApplyValueWithoutHistory(prev.Text);
			_isSelecting = false;
			_caretIndex = CreateCaretContext().GetCaretIndex(prev.CaretCharIndex);
			_caretBlinkTime = Time.FrameTime;
		}

		void Redo()
		{
			if (_redoStack.Count == 0)
				return;

			var currentCaretChar = CreateCaretContext().GetCharIndex(_caretIndex);
			_undoStack.Add(new EditSnapshot(Value ?? "", currentCaretChar));
			if (_undoStack.Count > MaxUndoHistory)
				_undoStack.RemoveAt(0);

			var next = _redoStack[_redoStack.Count - 1];
			_redoStack.RemoveAt(_redoStack.Count - 1);

			ApplyValueWithoutHistory(next.Text);
			_isSelecting = false;
			_caretIndex = CreateCaretContext().GetCaretIndex(next.CaretCharIndex);
			_caretBlinkTime = Time.FrameTime;
		}

		void MovementKeyPressed(bool isShiftKeyPressed)
		{
			_caretBlinkTime = Time.FrameTime;
			if (isShiftKeyPressed)
			{
				if (!_isSelecting)
				{
					_isSelecting = true;
					_selectionStart = _caretIndex;
				}
			}
			else
			{
				_isSelecting = false;
			}
		}

		protected override void OnRooted()
		{
			base.OnRooted();

			_caretBrush.Pin();
			_selectionBrush.Pin();
		}

		protected override void OnUnrooted()
		{
			_undoStack.Clear();
			_redoStack.Clear();
			base.OnUnrooted();

			_selectionBrush.Unpin();
			_caretBrush.Unpin();
		}

		protected override void DrawVisual(DrawContext dc)
		{
			if (Focus.IsWithin(this) && _isSelecting)
				DrawTextSelection(dc);

			base.DrawVisual(dc);

			if (Focus.IsWithin(this) && CaretColor.W > 0)
				DrawCaret(dc);
		}

		void AnimateCaret()
		{
			_caretBlinkIntensity = Math.Cos((float)(Time.FrameTime - _caretBlinkTime) * 2.0f * Math.PIf) * .5f + .5f;
			_caretBlinkIntensity = 1.0f - Math.Pow(1.0f - _caretBlinkIntensity, 4.3f);
			InvalidateVisual();
		}

		void DrawCaret(DrawContext dc)
		{
			var caretContext = CreateCaretContext();
			var caretPosition = Math.Floor(caretContext.GetVisualPosition(_caretIndex) + 0.5f) / Viewport.PixelsPerPoint;
			var caretSize = float2(1, TextRenderer.Font.Value.LineHeight) / Viewport.PixelsPerPoint;
			var caretRect = new Rect(caretPosition, caretSize);

			var pos = caretRect.Position;

			_caretBrush.Color = float4(CaretColor.XYZ, CaretColor.W * _caretBlinkIntensity);
			_caretBrush.Prepare(dc, caretSize);
			Fuse.Drawing.Primitives.Rectangle.Singleton.Fill(dc, this, caretSize, float4(0), _caretBrush, pos);
		}

		void DrawTextSelection(DrawContext dc)
		{
			var caretContext = CreateCaretContext();

			_selectionBrush.Color = SelectionColor;
			_selectionBrush.Prepare(dc, TextRenderer.GetRenderBounds().Size);

			var selectionRects = caretContext.GetVisualRects(
				_selectionStart,
				_caretIndex,
				TextRenderer.Font.Value.LineHeight);

			foreach (var rect in selectionRects)
			{
				var pos = Math.Floor(rect.Position / Viewport.PixelsPerPoint + 0.5f);
				var size = Math.Floor(rect.Size / Viewport.PixelsPerPoint + 0.5f);
				Fuse.Drawing.Primitives.Rectangle.Singleton.Fill(dc, this, size, float4(0), _selectionBrush, pos);
			}
		}
	}
}
