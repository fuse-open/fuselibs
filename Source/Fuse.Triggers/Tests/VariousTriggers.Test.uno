using Uno;
using Uno.Collections;
using Uno.Testing;
using Fuse;
using Fuse.Animations;
using Fuse.Elements;
using Fuse.Controls;
using Fuse.Gestures;
using Fuse.Input;
using Fuse.Triggers;
using Fuse.Triggers.Actions;
using FuseTest;

namespace Fuse.Triggers.Test
{
	public class VariousTriggerTest : TestBase
	{
		[Test]
		public void WhileToggled1()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new Switch(), new WhileTrue());
				var switchControl = (Switch)setup.Control;

				switchControl.Value = true;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				switchControl.Value = false;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileToggled2()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new Switch() { Value = true }, new WhileTrue());
				var switchControl = (Switch)setup.Control;

				switchControl.Value = false;
				root.PumpDeferred();
				Assert.AreEqual(0, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);

				switchControl.Value = true;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileContainsText()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput(), new WhileContainsText());
				var textInput = (TextInput)setup.Control;

				textInput.Value = "some text";
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				textInput.Value = "";
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void TextViewWhileContainsText()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextView(), new WhileContainsText());
				var textInput = (TextView)setup.Control;

				textInput.Value = "some text";
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				textInput.Value = "";
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void ContainingText()
		{
			using (var root = new TestRootPanel())
			{
				//deprecated trigger
				SetupEntity setup = null;
				using (var dg = new RecordDiagnosticGuard())
				{
					setup = SetupHelper.Setup(root, new TextInput() { Value = "some text" }, new ContainingText());

					var diagnostics = dg.DequeueAll();
					Assert.AreEqual(1, diagnostics.Count);
					Assert.AreEqual(DiagnosticType.Deprecated, diagnostics[0].Type);
					Assert.Contains("Use the trigger WhileContainsText instead", diagnostics[0].Message);
				}
				var textInput = (TextInput)setup.Control;

				textInput.Value = "";
				root.PumpDeferred();
				Assert.AreEqual(0, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);

				textInput.Value = "some text";
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileEnabled()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput(), new WhileEnabled());

				setup.Control.IsEnabled = false;
				root.PumpDeferred();
				Assert.AreEqual(0, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);

				setup.Control.IsEnabled = true;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileEnabled_2()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput() { IsEnabled = false }, new WhileEnabled());

				setup.Control.IsEnabled = true;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				setup.Control.IsEnabled = false;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileDisabled()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput(), new WhileDisabled());

				setup.Control.IsEnabled = false;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				setup.Control.IsEnabled = true;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileDisabled_2()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput() { IsEnabled = false }, new WhileDisabled());

				setup.Control.IsEnabled = true;
				root.PumpDeferred();
				Assert.AreEqual(0, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);

				setup.Control.IsEnabled = false;
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void Removing()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new TextInput(), new RemovingAnimation());

				setup.Panel.BeginRemoveChild(setup.Control);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void Focusing()
		{
			var focusPanel = new Panel();
			Focus.SetIsFocusable(focusPanel, true);

			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, focusPanel, new WhileFocused());

				Focus.GiveTo(setup.Control);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				Focus.Release();
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void WhileFocusWithin()
		{
			var focusPanel = new Panel();
			Focus.SetIsFocusable(focusPanel, true);

			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, focusPanel, new WhileFocusWithin());

				Focus.GiveTo(setup.Control);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				Focus.Release();
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void ScrollRange()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new ScrollView() { AllowedScrollDirections = ScrollDirections.Vertical }, new ScrollingAnimation() { From = 0, To = 10 });
				var scrollView = (ScrollView)setup.Control;

				scrollView.ScrollPosition = float2 (0,20);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(0, setup.BackwardAction.PerformedCount);

				scrollView.ScrollPosition = float2 (0,0);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void ScrollRange_2()
		{
			using (var root = new TestRootPanel())
			{
				var setup = SetupHelper.Setup(root, new ScrollView() { AllowedScrollDirections = ScrollDirections.Vertical, ScrollPosition = float2 (0,20) }, new ScrollingAnimation() { From = 0, To = 10 });
				var scrollView = (ScrollView)setup.Control;

				scrollView.ScrollPosition = float2 (0,0);
				root.PumpDeferred();
				Assert.AreEqual(0, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);

				scrollView.ScrollPosition = float2 (0,10);
				root.PumpDeferred();
				Assert.AreEqual(1, setup.ForwardAction.PerformedCount);
				Assert.AreEqual(1, setup.BackwardAction.PerformedCount);
			}
		}

		[Test]
		public void ProgressAnimationSource()
		{
			var p = new UX.ProgressAnimation.Source();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.S.Value = 10;
				Assert.AreEqual(10, p.T.X, 1e-3);

				p.P.Source = p.S;
				p.S.Value = 20;
				Assert.AreEqual(20, p.T.X, 1e-3);

				p.W.Value = false;
				root.StepFrame(0.1f);
				root.StepFrame(0.1f);
				p.S.Value = 60;
				Assert.AreEqual(0, p.T.X);

				p.W.Value = true;
				root.StepFrame(0.1f);
				Assert.AreEqual(60, p.T.X, 1e-3);
			}
		}

		[Test]
		public void RemovingAnimationSameFrame()
		{
			var p = new UX.RemovingAnimation.SameFrame();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				Assert.AreEqual(p, p.C.Parent);
				p.W.Value = false;
				root.StepFrame(0.5f);
				root.StepFrame(0.1f);
				Assert.AreEqual(null, p.C.Parent);
			}
		}

		[Test]
		public void RangeAnimationInitial()
		{
			var p = new UX.RangeAnimation.Initial();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(50, p.T.X, 1e-3);
				p.R.Value = 25;
				Assert.AreEqual(25, p.T.X, 1e-3);
				p.R.Maximum = 50;
				Assert.AreEqual(50, p.T.X, 1e-3);
				p.R.Minimum = 50;
				Assert.AreEqual(0, p.T.X, 1e-3);
			}
		}

		[Test]
		public void ActionZeroDelay()
		{
			var p = new UX.Trigger.ActionZeroDelay();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				p.W.Value = true;
				root.StepFrame(0.1f);
				Assert.AreEqual(1, p.F.PerformedCount);
				Assert.AreEqual(0, p.B.PerformedCount);

				p.W.Value = false;
				root.StepFrame(0.1f);
				Assert.AreEqual(1, p.F.PerformedCount);
				Assert.AreEqual(1, p.B.PerformedCount);
			}
		}

		[Test]
		public void RangeAnimationLimits()
		{
			var p = new UX.RangeAnimation.Limits();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.StepFrame(0.1f);
				Assert.AreEqual(0, p.C.PerformedCount);
				p.R.Maximum = 50;
				root.StepFrame(0.1f);
				Assert.AreEqual(1, p.C.PerformedCount);

				p.R.Minimum = 50;
				Assert.AreEqual(0, p.R.Progress);
				p.R.Value = 51;
				Assert.AreEqual(1, p.R.Progress);
			}
		}
	}
}
