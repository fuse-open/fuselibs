using Uno;
using Uno.Collections;
using Uno.Testing;
using Fuse;
using Fuse.Elements;
using Fuse.Controls;
using Fuse.Input;
using FuseTest;

namespace Fuse.Test
{
	class PointerSetupEntity
	{
		public PointerElement ParentPanel { get; private set; }

		public PointerElement ChildPanel { get; private set; }

		public PointerElement Control { get; private set; }

		public PointerSetupEntity(PointerElement parentPanel, PointerElement childPanel, PointerElement dummyControl)
		{
			ParentPanel = parentPanel;
			ChildPanel = childPanel;
			Control = dummyControl;
		}
	}

	class TestPointerEventResponder : IPointerEventResponder
	{
		public readonly List<PointerPressedArgs> PointerPressedArgs = new List<PointerPressedArgs>();
		public void OnPointerPressed(PointerPressedArgs args)
		{
			PointerPressedArgs.Add(args);
		}

		public readonly List<PointerMovedArgs> PointerMovedArgs = new List<PointerMovedArgs>();
		public void OnPointerMoved(PointerMovedArgs args)
		{
			PointerMovedArgs.Add(args);
		}

		public readonly List<PointerReleasedArgs> PointerReleasedArgs = new List<PointerReleasedArgs>();
		public void OnPointerReleased(PointerReleasedArgs args)
		{
			PointerReleasedArgs.Add(args);
		}

		public readonly List<PointerWheelMovedArgs> PointerWheelMovedArgs = new List<PointerWheelMovedArgs>();
		public void OnPointerWheelMoved(PointerWheelMovedArgs args)
		{
			PointerWheelMovedArgs.Add(args);
		}
	}

	public class FusePointerTest : TestBase
	{
		TestRootPanel CreateTestRootPanel()
		{
			var root = new TestRootPanel();
			Fuse.Input.Pointer.RaiseMoved(root, GetZeroPointerEventData());
			Fuse.Input.Pointer.RaiseReleased(root, GetDefaultPointerEventData());
			return root;
		}

		class BubblingSequenceTester
		{
			public BubblingSequenceTester(PointerSetupEntity setup)
			{
				Fuse.Input.Pointer.Pressed.AddHandler(setup.ParentPanel, PointerPressedHandler);
				Fuse.Input.Pointer.Pressed.AddHandler(setup.ChildPanel, PointerPressedHandler);
				Fuse.Input.Pointer.Pressed.AddHandler(setup.Control, PointerPressedHandler);

				Fuse.Input.Pointer.Released.AddHandler(setup.ParentPanel, PointerReleasedHandler);
				Fuse.Input.Pointer.Released.AddHandler(setup.ChildPanel, PointerReleasedHandler);
				Fuse.Input.Pointer.Released.AddHandler(setup.Control, PointerReleasedHandler);
			}

			public void PointerPressedHandler(object sender, PointerPressedArgs args)
			{
				BubblingSequence.Add(((PointerElement)sender).Name);
			}

			public void PointerReleasedHandler(object sender, PointerReleasedArgs args)
			{
				BubblingSequence.Add(((PointerElement)sender).Name);
			}

			public readonly List<string> BubblingSequence = new List<string>();
		}

		[Test]
		public void BubblingSequence()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				var bst = new BubblingSequenceTester(setup);

				Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
				Assert.AreEqual(new string[] { "3", "2", "1" }, bst.BubblingSequence.ToArray());

				bst.BubblingSequence.Clear();
				Fuse.Input.Pointer.RaiseReleased(root, GetDefaultPointerEventData());
				Assert.AreEqual(new string[] { "3", "2", "1" }, bst.BubblingSequence.ToArray());
			}
		}

		[Test]
		public void SoftCapture()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root, true);

				Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
				Assert.IsTrue(setup.ParentPanel.Captured);
				Assert.IsTrue(setup.ChildPanel.Captured);
				Assert.IsTrue(setup.Control.Captured);

				Fuse.Input.Pointer.RaiseReleased(root, GetDefaultPointerEventData());
				Assert.IsFalse(setup.ParentPanel.Captured);
				Assert.IsFalse(setup.ChildPanel.Captured);
				Assert.IsFalse(setup.Control.Captured);
			}
		}

		[Test]
		public void SoftCaptureParentNoCapture()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root, true);
				setup.ChildPanel.SoftCaptureModeEnabled = false;

				Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
				Assert.IsTrue(setup.ParentPanel.Captured);
				Assert.IsFalse(setup.ChildPanel.Captured);
			}
		}

		[Test]
		public void SoftCaptureOutsideOfControls()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root, true);

				Fuse.Input.Pointer.RaisePressed(root, GetOutsideOfControlsPointerEventData());
				Assert.IsFalse(setup.ParentPanel.Captured);
				Assert.IsFalse(setup.ChildPanel.Captured);
				Assert.IsFalse(setup.Control.Captured);
			}
		}

		[Test]
		public void HardCapture()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root, true, true);

				Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				Assert.IsFalse(setup.ParentPanel.Captured);
				Assert.IsFalse(setup.ChildPanel.Captured);
				Assert.IsTrue(setup.Control.Captured);
			}
		}

		[Test]
		public void HardCaptureControlNoCapture()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root, true, true);
				setup.Control.HardCaptureModeEnabled = false;

				Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				Assert.IsFalse(setup.ParentPanel.Captured);
				Assert.IsTrue(setup.ChildPanel.Captured);
				Assert.IsFalse(setup.Control.Captured);
			}
		}

		[Test]
		public void PointerEnterLeave()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				Assert.IsTrue(setup.ParentPanel.Entered);
				Assert.IsTrue(setup.ChildPanel.Entered);
				Assert.IsTrue(setup.Control.Entered);

				Fuse.Input.Pointer.RaiseMoved(root, GetOutsideOfControlsPointerEventData());
				Assert.IsFalse(setup.ParentPanel.Entered);
				Assert.IsFalse(setup.ChildPanel.Entered);
				Assert.IsFalse(setup.Control.Entered);
			}
		}

		[Test]
		public void PointerEnterLeaveOnRemove()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				setup.ChildPanel.Children.Remove(setup.Control);
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				Assert.IsTrue(setup.ParentPanel.Entered);
				Assert.IsTrue(setup.ChildPanel.Entered);
				Assert.IsFalse(setup.Control.Entered);
			}
		}

		[Test]
		public void PointerEnterLeaveOnDisabled()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				setup.Control.IsEnabled = false;
				Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
				Assert.IsTrue(setup.ParentPanel.Entered);
				Assert.IsTrue(setup.ChildPanel.Entered);
				Assert.IsFalse(setup.Control.Entered);
			}
		}

		[Test]
		public void EventResponder()
		{
			using (var root = CreateTestRootPanel())
			{
				IPointerEventResponder prevEventResponder = Pointer.EventResponder;
				try
				{
					var testPointerEventResponder = new TestPointerEventResponder();
					Assert.AreEqual(0, testPointerEventResponder.PointerMovedArgs.Count);
					Pointer.EventResponder = testPointerEventResponder;
					Assert.AreEqual(0, testPointerEventResponder.PointerMovedArgs.Count);

					Assert.AreEqual(0, testPointerEventResponder.PointerMovedArgs.Count);
					Fuse.Input.Pointer.RaisePressed(root, GetDefaultPointerEventData());
					Assert.AreEqual(1, testPointerEventResponder.PointerPressedArgs.Count);
					Assert.AreEqual(root, testPointerEventResponder.PointerPressedArgs[0].Visual);
					Assert.AreEqual(0, testPointerEventResponder.PointerMovedArgs.Count);

					Fuse.Input.Pointer.RaiseMoved(root, GetDefaultPointerEventData());
					Assert.AreEqual(1, testPointerEventResponder.PointerMovedArgs.Count);
					Assert.AreEqual(root, testPointerEventResponder.PointerMovedArgs[0].Visual);

					Fuse.Input.Pointer.RaiseReleased(root, GetDefaultPointerEventData());
					Assert.AreEqual(1, testPointerEventResponder.PointerReleasedArgs.Count);
					Assert.AreEqual(root, testPointerEventResponder.PointerReleasedArgs[0].Visual);

					Fuse.Input.Pointer.RaiseWheelMoved(root, GetDefaultPointerEventData());
					Assert.AreEqual(1, testPointerEventResponder.PointerWheelMovedArgs.Count);
					Assert.AreEqual(root, testPointerEventResponder.PointerWheelMovedArgs[0].Visual);
				}
				finally
				{
					Pointer.EventResponder = prevEventResponder;
				}
			}
		}

		[Test]
		public void MouseButtonAndModifiersPropagate()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				PointerPressedArgs lastPressed = null;
				PointerMovedArgs lastMoved = null;
				PointerReleasedArgs lastReleased = null;
				PointerWheelMovedArgs lastWheel = null;

				Fuse.Input.Pointer.Pressed.AddHandler(setup.Control, (object s, PointerPressedArgs a) => { lastPressed = a; });
				Fuse.Input.Pointer.Moved.AddHandler(setup.Control, (object s, PointerMovedArgs a) => { lastMoved = a; });
				Fuse.Input.Pointer.Released.AddHandler(setup.Control, (object s, PointerReleasedArgs a) => { lastReleased = a; });
				Fuse.Input.Pointer.WheelMoved.AddHandler(setup.Control, (object s, PointerWheelMovedArgs a) => { lastWheel = a; });

				// Left click + Ctrl
				var leftCtrl = new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2(50),
					WheelDelta = float2(0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = true,
					PointerType = Uno.Platform.PointerType.Mouse,
					MouseButton = Uno.Platform.MouseButton.Left,
					Modifiers = Uno.Platform.EventModifiers.LeftButton | Uno.Platform.EventModifiers.ControlKey,
				};
				Fuse.Input.Pointer.RaisePressed(root, leftCtrl);
				Assert.AreNotEqual(null, lastPressed);
				Assert.AreEqual(Uno.Platform.MouseButton.Left, lastPressed.MouseButton);
				Assert.AreEqual(Uno.Platform.EventModifiers.LeftButton | Uno.Platform.EventModifiers.ControlKey, lastPressed.Modifiers);
				Assert.IsTrue(lastPressed.IsPrimary);
				Assert.IsTrue(lastPressed.IsLeftButtonPressed);
				Assert.IsFalse(lastPressed.IsMiddleButtonPressed);
				Assert.IsFalse(lastPressed.IsRightButtonPressed);
				Assert.IsTrue(lastPressed.IsControlKeyPressed);
				Assert.IsFalse(lastPressed.IsShiftKeyPressed);
				Assert.IsFalse(lastPressed.IsAltKeyPressed);
				Assert.IsFalse(lastPressed.IsMetaKeyPressed);

				// Middle press + Shift + Alt (non-primary)
				var middleShiftAlt = new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2(50),
					WheelDelta = float2(0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = false,
					PointerType = Uno.Platform.PointerType.Mouse,
					MouseButton = Uno.Platform.MouseButton.Middle,
					Modifiers = Uno.Platform.EventModifiers.MiddleButton | Uno.Platform.EventModifiers.ShiftKey | Uno.Platform.EventModifiers.AltKey,
				};
				Fuse.Input.Pointer.RaisePressed(root, middleShiftAlt);
				Assert.AreEqual(Uno.Platform.MouseButton.Middle, lastPressed.MouseButton);
				Assert.IsFalse(lastPressed.IsPrimary);
				Assert.IsTrue(lastPressed.IsMiddleButtonPressed);
				Assert.IsFalse(lastPressed.IsLeftButtonPressed);
				Assert.IsFalse(lastPressed.IsRightButtonPressed);
				Assert.IsTrue(lastPressed.IsShiftKeyPressed);
				Assert.IsTrue(lastPressed.IsAltKeyPressed);
				Assert.IsFalse(lastPressed.IsControlKeyPressed);
				Assert.IsFalse(lastPressed.IsMetaKeyPressed);

				// Move while Middle + Right held + Shift
				var moveDrag = new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2(60),
					WheelDelta = float2(0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = false,
					PointerType = Uno.Platform.PointerType.Mouse,
					Modifiers = Uno.Platform.EventModifiers.MiddleButton | Uno.Platform.EventModifiers.RightButton | Uno.Platform.EventModifiers.ShiftKey,
				};
				Fuse.Input.Pointer.RaiseMoved(root, moveDrag);
				Assert.AreNotEqual(null, lastMoved);
				Assert.AreEqual((Uno.Platform.MouseButton)0, lastMoved.MouseButton);
				Assert.IsFalse(lastMoved.IsPrimary);
				Assert.IsTrue(lastMoved.IsMiddleButtonPressed);
				Assert.IsTrue(lastMoved.IsRightButtonPressed);
				Assert.IsFalse(lastMoved.IsLeftButtonPressed);
				Assert.IsTrue(lastMoved.IsShiftKeyPressed);

				// Right release + Meta
				var rightMeta = new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2(60),
					WheelDelta = float2(0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = false,
					PointerType = Uno.Platform.PointerType.Mouse,
					MouseButton = Uno.Platform.MouseButton.Right,
					Modifiers = Uno.Platform.EventModifiers.RightButton | Uno.Platform.EventModifiers.MetaKey,
				};
				Fuse.Input.Pointer.RaiseReleased(root, rightMeta);
				Assert.AreNotEqual(null, lastReleased);
				Assert.AreEqual(Uno.Platform.MouseButton.Right, lastReleased.MouseButton);
				Assert.IsFalse(lastReleased.IsPrimary);
				Assert.IsTrue(lastReleased.IsRightButtonPressed);
				Assert.IsTrue(lastReleased.IsMetaKeyPressed);
				Assert.IsFalse(lastReleased.IsControlKeyPressed);

				// Ctrl + Wheel
				var ctrlWheel = new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2(60),
					WheelDelta = float2(0, -3),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaLine,
					IsPrimary = false,
					PointerType = Uno.Platform.PointerType.Mouse,
					Modifiers = Uno.Platform.EventModifiers.ControlKey,
				};
				Fuse.Input.Pointer.RaiseWheelMoved(root, ctrlWheel);
				Assert.AreNotEqual(null, lastWheel);
				Assert.AreEqual(float2(0, -3), lastWheel.WheelDelta);
				Assert.AreEqual(Uno.Platform.WheelDeltaMode.DeltaLine, lastWheel.WheelDeltaMode);
				Assert.IsTrue(lastWheel.IsControlKeyPressed);
				Assert.IsFalse(lastWheel.IsShiftKeyPressed);
				Assert.IsFalse(lastWheel.IsPrimary);

				// Default touch event leaves mouse button and modifiers zeroed while preserving IsPrimary
				var touchDefault = new PointerEventData
				{
					PointIndex = 2,
					WindowPoint = float2(50),
					IsPrimary = true,
					PointerType = Uno.Platform.PointerType.Touch,
				};
				Fuse.Input.Pointer.RaisePressed(root, touchDefault);
				Assert.AreEqual(Uno.Platform.PointerType.Touch, lastPressed.PointerType);
				Assert.IsTrue(lastPressed.IsPrimary);
				Assert.AreEqual((Uno.Platform.MouseButton)0, lastPressed.MouseButton);
				Assert.AreEqual((Uno.Platform.EventModifiers)0, lastPressed.Modifiers);
				Assert.IsFalse(lastPressed.IsLeftButtonPressed);
				Assert.IsFalse(lastPressed.IsMiddleButtonPressed);
				Assert.IsFalse(lastPressed.IsRightButtonPressed);
				Assert.IsFalse(lastPressed.IsControlKeyPressed);
				Assert.IsFalse(lastPressed.IsShiftKeyPressed);
				Assert.IsFalse(lastPressed.IsAltKeyPressed);
				Assert.IsFalse(lastPressed.IsMetaKeyPressed);
			}
		}

		[Test]
		public extern(!MOBILE) void DesktopRootViewportTranslatesMouseButtonsAndModifiers()
		{
			using (var root = CreateTestRootPanel())
			{
				var setup = SetupEnvironment(root);
				PointerPressedArgs lastPressed = null;
				PointerMovedArgs lastMoved = null;
				PointerReleasedArgs lastReleased = null;
				PointerWheelMovedArgs lastWheel = null;

				Fuse.Input.Pointer.Pressed.AddHandler(setup.Control, (object s, PointerPressedArgs a) => { lastPressed = a; });
				Fuse.Input.Pointer.Moved.AddHandler(setup.Control, (object s, PointerMovedArgs a) => { lastMoved = a; });
				Fuse.Input.Pointer.Released.AddHandler(setup.Control, (object s, PointerReleasedArgs a) => { lastReleased = a; });
				Fuse.Input.Pointer.WheelMoved.AddHandler(setup.Control, (object s, PointerWheelMovedArgs a) => { lastWheel = a; });

				// Left button + Ctrl with DPI scale verification
				var leftUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					Uno.Platform.EventModifiers.LeftButton | Uno.Platform.EventModifiers.ControlKey,
					true,
					float2(25, 25),
					0,
					Uno.Platform.MouseButton.Left,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				var leftData = Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(leftUno, 2.0f, 1.0f);
				Assert.AreEqual(float2(50, 50), leftData.WindowPoint);
				Fuse.Input.Pointer.RaisePressed(root, leftData);
				Assert.AreNotEqual(null, lastPressed);
				Assert.AreEqual(Uno.Platform.MouseButton.Left, lastPressed.MouseButton);
				Assert.IsTrue(lastPressed.IsPrimary);
				Assert.IsTrue(lastPressed.IsLeftButtonPressed);
				Assert.IsFalse(lastPressed.IsMiddleButtonPressed);
				Assert.IsFalse(lastPressed.IsRightButtonPressed);
				Assert.IsTrue(lastPressed.IsControlKeyPressed);
				Assert.IsFalse(lastPressed.IsShiftKeyPressed);
				Assert.IsFalse(lastPressed.IsAltKeyPressed);
				Assert.IsFalse(lastPressed.IsMetaKeyPressed);

				// Middle button + Shift + Alt (non-primary)
				var middleUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					Uno.Platform.EventModifiers.MiddleButton | Uno.Platform.EventModifiers.ShiftKey | Uno.Platform.EventModifiers.AltKey,
					false,
					float2(50, 50),
					0,
					Uno.Platform.MouseButton.Middle,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				Fuse.Input.Pointer.RaisePressed(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(middleUno, 1.0f, 1.0f));
				Assert.AreEqual(Uno.Platform.MouseButton.Middle, lastPressed.MouseButton);
				Assert.IsFalse(lastPressed.IsPrimary);
				Assert.IsTrue(lastPressed.IsMiddleButtonPressed);
				Assert.IsFalse(lastPressed.IsLeftButtonPressed);
				Assert.IsFalse(lastPressed.IsRightButtonPressed);
				Assert.IsTrue(lastPressed.IsShiftKeyPressed);
				Assert.IsTrue(lastPressed.IsAltKeyPressed);
				Assert.IsFalse(lastPressed.IsControlKeyPressed);
				Assert.IsFalse(lastPressed.IsMetaKeyPressed);

				// Right button + Meta press and release (non-primary)
				var rightUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					Uno.Platform.EventModifiers.RightButton | Uno.Platform.EventModifiers.MetaKey,
					false,
					float2(50, 50),
					0,
					Uno.Platform.MouseButton.Right,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				var rightData = Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(rightUno, 1.0f, 1.0f);
				Fuse.Input.Pointer.RaisePressed(root, rightData);
				Assert.AreEqual(Uno.Platform.MouseButton.Right, lastPressed.MouseButton);
				Assert.IsFalse(lastPressed.IsPrimary);
				Assert.IsTrue(lastPressed.IsRightButtonPressed);
				Assert.IsTrue(lastPressed.IsMetaKeyPressed);
				Fuse.Input.Pointer.RaiseReleased(root, rightData);
				Assert.AreNotEqual(null, lastReleased);
				Assert.AreEqual(Uno.Platform.MouseButton.Right, lastReleased.MouseButton);
				Assert.IsFalse(lastReleased.IsPrimary);
				Assert.IsTrue(lastReleased.IsRightButtonPressed);
				Assert.IsTrue(lastReleased.IsMetaKeyPressed);

				// Side buttons X1 and X2
				var x1Uno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					0,
					false,
					float2(50, 50),
					0,
					Uno.Platform.MouseButton.X1,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				Fuse.Input.Pointer.RaisePressed(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(x1Uno, 1.0f, 1.0f));
				Assert.AreEqual(Uno.Platform.MouseButton.X1, lastPressed.MouseButton);
				Assert.IsFalse(lastPressed.IsPrimary);

				var x2Uno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					0,
					false,
					float2(50, 50),
					0,
					Uno.Platform.MouseButton.X2,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				Fuse.Input.Pointer.RaisePressed(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(x2Uno, 1.0f, 1.0f));
				Assert.AreEqual(Uno.Platform.MouseButton.X2, lastPressed.MouseButton);
				Assert.IsFalse(lastPressed.IsPrimary);

				// Move while Middle + Right held + Alt
				var moveUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					Uno.Platform.EventModifiers.MiddleButton | Uno.Platform.EventModifiers.RightButton | Uno.Platform.EventModifiers.AltKey,
					false,
					float2(55, 55),
					0,
					0,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				Fuse.Input.Pointer.RaiseMoved(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(moveUno, 1.0f, 1.0f));
				Assert.AreNotEqual(null, lastMoved);
				Assert.AreEqual((Uno.Platform.MouseButton)0, lastMoved.MouseButton);
				Assert.IsFalse(lastMoved.IsPrimary);
				Assert.IsTrue(lastMoved.IsMiddleButtonPressed);
				Assert.IsTrue(lastMoved.IsRightButtonPressed);
				Assert.IsTrue(lastMoved.IsAltKeyPressed);
				Assert.IsFalse(lastMoved.IsLeftButtonPressed);

				// Ctrl + Wheel
				var wheelUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Mouse,
					Uno.Platform.EventModifiers.ControlKey,
					false,
					float2(55, 55),
					0,
					0,
					float2(0, 3),
					Uno.Platform.WheelDeltaMode.DeltaLine);
				Fuse.Input.Pointer.RaiseWheelMoved(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(wheelUno, 1.0f, 1.0f));
				Assert.AreNotEqual(null, lastWheel);
				Assert.AreEqual(float2(0, 3), lastWheel.WheelDelta);
				Assert.AreEqual(Uno.Platform.WheelDeltaMode.DeltaLine, lastWheel.WheelDeltaMode);
				Assert.IsTrue(lastWheel.IsControlKeyPressed);
				Assert.IsFalse(lastWheel.IsShiftKeyPressed);
				Assert.IsFalse(lastWheel.IsPrimary);
				Assert.AreEqual((Uno.Platform.MouseButton)0, lastWheel.MouseButton);

				// Touch pointer without modifiers
				var touchUno = new Uno.Platform.PointerEventArgs(
					Uno.Platform.PointerType.Touch,
					0,
					true,
					float2(50, 50),
					1,
					0,
					float2(0),
					Uno.Platform.WheelDeltaMode.DeltaPixel);
				Fuse.Input.Pointer.RaisePressed(root, Fuse.Desktop.DesktopRootViewport.TranslatePointerEvent(touchUno, 1.0f, 1.0f));
				Assert.AreEqual(Uno.Platform.PointerType.Touch, lastPressed.PointerType);
				Assert.IsTrue(lastPressed.IsPrimary);
				Assert.AreEqual((Uno.Platform.MouseButton)0, lastPressed.MouseButton);
				Assert.AreEqual((Uno.Platform.EventModifiers)0, lastPressed.Modifiers);
			}
		}

		PointerEventData GetZeroPointerEventData()
		{
			return new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2 (0),
					WheelDelta = float2 (0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = true,
					PointerType = Uno.Platform.PointerType.Mouse
				};
		}

		PointerEventData GetDefaultPointerEventData()
		{
			return new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2 (50),
					WheelDelta = float2 (0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = true,
					PointerType = Uno.Platform.PointerType.Mouse
				};
		}

		PointerEventData GetOutsideOfControlsPointerEventData()
		{
			return new PointerEventData
				{
					PointIndex = 1,
					WindowPoint = float2 (500),
					WheelDelta = float2 (0),
					WheelDeltaMode = Uno.Platform.WheelDeltaMode.DeltaPixel,
					IsPrimary = true,
					PointerType = Uno.Platform.PointerType.Mouse
				};
		}

		PointerSetupEntity SetupEnvironment(TestRootPanel root, bool softCaptureModeEnabled = false, bool hardCaptureModeEnabled = false)
		{
			var parentPanel = new PointerElement("1", softCaptureModeEnabled, hardCaptureModeEnabled);
			var childPanel = new PointerElement("2", softCaptureModeEnabled, hardCaptureModeEnabled);
			var dummyControl = new PointerElement("3", softCaptureModeEnabled, hardCaptureModeEnabled);
			parentPanel.Children.Add(childPanel);
			childPanel.Children.Add(dummyControl);

			root.Children.Add(parentPanel);
			root.Layout(int2(200));

			return new PointerSetupEntity(parentPanel, childPanel, dummyControl);
		}
	}
}
