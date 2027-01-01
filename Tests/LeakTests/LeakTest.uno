using Uno;
using Uno.Testing;

using Fuse;
using Fuse.Controls;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class LeakTest : TestBase
	{
		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void TextControlsUnrooted()
		{
			using (var root = TestRootPanel.CreateWithChild(new Panel()))
			{
				_textRoot = root;
				LeakCounter.Reset();
				LeakCheck.InPool(MakeTextControls);
				LeakCheck.InPool(TwoFrames);
				_textRoot = null;
				Assert.IsTrue(LeakCounter.Alive <= 2, "Kept " + LeakCounter.Alive + " of " + (2 * LeakCheck.Cycles));
			}
		}

		static TestRootPanel _textRoot;
		static void TwoFrames()
		{
			_textRoot.IncrementFrame();
			_textRoot.IncrementFrame();
		}

		static void MakeTextControls()
		{
			for (int i = 0; i < LeakCheck.Cycles; i++)
			{
				var t = new TextInput();
				t.Children.Add(new LeakCounter());
				var v = new TextView();
				v.Children.Add(new LeakCounter());
			}
		}

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Plain() { LeakCheck.AssertFreed(NewPlain); }
		static Node NewPlain() { return new UX.Leaks.Plain(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void LayoutAnim() { LeakCheck.AssertFreed(NewLayoutAnim); }
		static Node NewLayoutAnim() { return new UX.Leaks.LayoutAnim(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void VisInSV() { LeakCheck.AssertFreed(NewVisInSV); }
		static Node NewVisInSV() { return new UX.Leaks.VisInSV(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void EdgeSwipe() { LeakCheck.AssertFreed(NewEdgeSwipe); }
		static Node NewEdgeSwipe() { return new UX.Leaks.EdgeSwipe(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void MoveTarget() { LeakCheck.AssertFreed(NewMoveTarget); }
		static Node NewMoveTarget() { return new UX.Leaks.MoveTarget(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void MoveRel() { LeakCheck.AssertFreed(NewMoveRel); }
		static Node NewMoveRel() { return new UX.Leaks.MoveRel(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Spin() { LeakCheck.AssertFreed(NewSpin); }
		static Node NewSpin() { return new UX.Leaks.Spin(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Resize() { LeakCheck.AssertFreed(NewResize); }
		static Node NewResize() { return new UX.Leaks.Resize(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Translation() { LeakCheck.AssertFreed(NewTranslation); }
		static Node NewTranslation() { return new UX.Leaks.Translation(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SwipeNav() { LeakCheck.AssertFreed(NewSwipeNav); }
		static Node NewSwipeNav() { return new UX.Leaks.SwipeNav(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Pan() { LeakCheck.AssertFreed(NewPan); }
		static Node NewPan() { return new UX.Leaks.Pan(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ZoomPan() { LeakCheck.AssertFreed(NewZoomPan); }
		static Node NewZoomPan() { return new UX.Leaks.ZoomPan(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ExclusiveTaps() { LeakCheck.AssertFreed(NewExclusiveTaps); }
		static Node NewExclusiveTaps() { return new UX.Leaks.ExclusiveTaps(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void CanGoBack() { LeakCheck.AssertFreed(NewCanGoBack); }
		static Node NewCanGoBack() { return new UX.Leaks.CanGoBack(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Interacting() { LeakCheck.AssertFreed(NewInteracting); }
		static Node NewInteracting() { return new UX.Leaks.Interacting(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Scrollable() { LeakCheck.AssertFreed(NewScrollable); }
		static Node NewScrollable() { return new UX.Leaks.Scrollable(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Draggable() { LeakCheck.AssertFreed(NewDraggable); }
		static Node NewDraggable() { return new UX.Leaks.Draggable(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Drop() { LeakCheck.AssertFreed(NewDrop); }
		static Node NewDrop() { return new UX.Leaks.Drop(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Spring() { LeakCheck.AssertFreed(NewSpring); }
		static Node NewSpring() { return new UX.Leaks.Spring(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SrcValue() { LeakCheck.AssertFreed(NewSrcValue); }
		static Node NewSrcValue() { return new UX.Leaks.SrcValue(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Set() { LeakCheck.AssertFreed(NewSet); }
		static Node NewSet() { return new UX.Leaks.Set(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Toggle() { LeakCheck.AssertFreed(NewToggle); }
		static Node NewToggle() { return new UX.Leaks.Toggle(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void TargetNode() { LeakCheck.AssertFreed(NewTargetNode); }
		static Node NewTargetNode() { return new UX.Leaks.TargetNode(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ScrollTo() { LeakCheck.AssertFreed(NewScrollTo); }
		static Node NewScrollTo() { return new UX.Leaks.ScrollTo(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void GiveFocus() { LeakCheck.AssertFreed(NewGiveFocus); }
		static Node NewGiveFocus() { return new UX.Leaks.GiveFocus(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Cancel() { LeakCheck.AssertFreed(NewCancel); }
		static Node NewCancel() { return new UX.Leaks.Cancel(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Timeline() { LeakCheck.AssertFreed(NewTimeline); }
		static Node NewTimeline() { return new UX.Leaks.Timeline(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Pulse() { LeakCheck.AssertFreed(NewPulse); }
		static Node NewPulse() { return new UX.Leaks.Pulse(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void State() { LeakCheck.AssertFreed(NewState); }
		static Node NewState() { return new UX.Leaks.State(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void Nav() { LeakCheck.AssertFreed(NewNav); }
		static Node NewNav() { return new UX.Leaks.Nav(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NavToggle() { LeakCheck.AssertFreed(NewNavToggle); }
		static Node NewNavToggle() { return new UX.Leaks.NavToggle(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void FocusDelegate() { LeakCheck.AssertFreed(NewFocusDelegate); }
		static Node NewFocusDelegate() { return new UX.Leaks.FocusDelegate(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void TransformChild() { LeakCheck.AssertFreed(NewTransformChild); }
		static Node NewTransformChild() { return new UX.Leaks.TransformChild(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void KeepInViewSelf() { LeakCheck.AssertFreed(NewKeepInViewSelf); }
		static Node NewKeepInViewSelf() { return new UX.Leaks.KeepInViewSelf(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SwipeGestureSelf() { LeakCheck.AssertFreed(NewSwipeGestureSelf); }
		static Node NewSwipeGestureSelf() { return new UX.Leaks.SwipeGestureSelf(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void PageControlPages() { LeakCheck.AssertFreed(NewPageControlPages); }
		static Node NewPageControlPages() { return new UX.Leaks.PageControlPages(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void EdgeNavigatorPages() { LeakCheck.AssertFreed(NewEdgeNavigatorPages); }
		static Node NewEdgeNavigatorPages() { return new UX.Leaks.EdgeNavigatorPages(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NavigatorTemplates() { LeakCheck.AssertFreed(NewNavigatorTemplates); }
		static Node NewNavigatorTemplates() { return new UX.Leaks.NavigatorTemplates(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void CodeBehindSelf() { LeakCheck.AssertFreed(NewCodeBehindSelf); }
		static Node NewCodeBehindSelf() { return new UX.Leaks.CodeBehindSelf(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void CodeBehindChild() { LeakCheck.AssertFreed(NewCodeBehindChild); }
		static Node NewCodeBehindChild() { return new UX.Leaks.CodeBehindChild(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void BringFront() { LeakCheck.AssertFreed(NewBringFront); }
		static Node NewBringFront() { return new UX.Leaks.BringFront(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void TransLayout() { LeakCheck.AssertFreed(NewTransLayout); }
		static Node NewTransLayout() { return new UX.Leaks.TransLayout(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void LoadImg() { LeakCheck.AssertFreed(NewLoadImg); }
		static Node NewLoadImg() { return new UX.Leaks.LoadImg(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void PulseDir() { LeakCheck.AssertFreed(NewPulseDir); }
		static Node NewPulseDir() { return new UX.Leaks.PulseDir(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RaiseEvent() { LeakCheck.AssertFreed(NewRaiseEvent); }
		static Node NewRaiseEvent() { return new UX.Leaks.RaiseEvent(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SwipeActive() { LeakCheck.AssertFreed(NewSwipeActive); }
		static Node NewSwipeActive() { return new UX.Leaks.SwipeActive(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RouterActions() { LeakCheck.AssertFreed(NewRouterActions); }
		static Node NewRouterActions() { return new UX.Leaks.RouterActions(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void PanConstraint() { LeakCheck.AssertFreed(NewPanConstraint); }
		static Node NewPanConstraint() { return new UX.Leaks.PanConstraint(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void CanGoFwd() { LeakCheck.AssertFreed(NewCanGoFwd); }
		static Node NewCanGoFwd() { return new UX.Leaks.CanGoFwd(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SwipeLengthNode() { LeakCheck.AssertFreed(NewSwipeLengthNode); }
		static Node NewSwipeLengthNode() { return new UX.Leaks.SwipeLengthNode(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ClickedPlain() { LeakCheck.AssertFreed(NewClickedPlain); }
		static Node NewClickedPlain() { return new UX.Leaks.ClickedPlain(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ClosureNames() { LeakCheck.AssertFreed(NewClosureNames); }
		static Node NewClosureNames() { return new UX.Leaks.ClosureNames(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ReadPropThis() { LeakCheck.AssertFreed(NewReadPropThis); }
		static Node NewReadPropThis() { return new UX.Leaks.ReadPropThis(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void GlassAncestorBg() { LeakCheck.AssertFreed(NewGlassAncestorBg); }
		static Node NewGlassAncestorBg() { return new UX.Leaks.GlassAncestorBg(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NavigatorRouter() { LeakCheck.AssertFreed(NewNavigatorRouter); }
		static Node NewNavigatorRouter() { return new UX.Leaks.NavigatorRouter(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NavigatorBusy() { LeakCheck.AssertFreed(NewNavigatorBusy); }
		static Node NewNavigatorBusy() { return new UX.Leaks.NavigatorBusy(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void NavigatorTransition() { LeakCheck.AssertFreed(NewNavigatorTransition); }
		static Node NewNavigatorTransition() { return new UX.Leaks.NavigatorTransition(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ShaderEffectLeak() { LeakCheck.AssertFreed(NewShaderEffectLeak); }
		static Node NewShaderEffectLeak() { return new UX.Leaks.ShaderEffectLeak(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ShaderEffectInputsLeak() { LeakCheck.AssertFreed(NewShaderEffectInputsLeak); }
		static Node NewShaderEffectInputsLeak() { return new UX.Leaks.ShaderEffectInputsLeak(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepClipPath() { LeakCheck.AssertFreed(NewSweepClipPath); }
		static Node NewSweepClipPath() { return new UX.Leaks.Clipped(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void PageIndicatorPages() { LeakCheck.AssertFreed(NewPageIndicatorPages); }
		static Node NewPageIndicatorPages() { return new UX.Leaks.PageIndicatorPages(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void DropShadowEffect() { LeakCheck.AssertFreed(NewDropShadowEffect); }
		static Node NewDropShadowEffect() { return new UX.Leaks.DropShadowEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void BlurEffect() { LeakCheck.AssertFreed(NewBlurEffect); }
		static Node NewBlurEffect() { return new UX.Leaks.BlurEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void DesaturateEffect() { LeakCheck.AssertFreed(NewDesaturateEffect); }
		static Node NewDesaturateEffect() { return new UX.Leaks.DesaturateEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void DuotoneEffect() { LeakCheck.AssertFreed(NewDuotoneEffect); }
		static Node NewDuotoneEffect() { return new UX.Leaks.DuotoneEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void HalftoneEffect() { LeakCheck.AssertFreed(NewHalftoneEffect); }
		static Node NewHalftoneEffect() { return new UX.Leaks.HalftoneEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ColorAdjustEffect() { LeakCheck.AssertFreed(NewColorAdjustEffect); }
		static Node NewColorAdjustEffect() { return new UX.Leaks.ColorAdjustEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void InnerShadowEffect() { LeakCheck.AssertFreed(NewInnerShadowEffect); }
		static Node NewInnerShadowEffect() { return new UX.Leaks.InnerShadowEffect(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepTextFillStroke() { LeakCheck.AssertFreed(NewSweepTextFillStroke, 1, true); }
		static Node NewSweepTextFillStroke() { return new UX.Leaks.TextFillStroke(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepMeshFill() { LeakCheck.AssertFreed(NewSweepMeshFill); }
		static Node NewSweepMeshFill() { return new UX.Leaks.MeshFill(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepCombinedShape() { LeakCheck.AssertFreed(NewSweepCombined); }
		static Node NewSweepCombined() { return new UX.Leaks.Combined(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepTextOnPath() { LeakCheck.AssertFreed(NewSweepTextOnPath); }
		static Node NewSweepTextOnPath() { return new UX.Leaks.TextOnPath(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepPatternFill() { LeakCheck.AssertFreed(NewSweepPatternFill); }
		static Node NewSweepPatternFill() { return new UX.Leaks.PatternFill(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void SweepClipToShape() { LeakCheck.AssertFreed(NewSweepClipToShape); }
		static Node NewSweepClipToShape() { return new UX.Leaks.ClippedToShape(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void RemovedWhileDeactivating() { LeakCheck.AssertFreed(NewRemovedWhileDeactivating); }
		static Node NewRemovedWhileDeactivating() { return new UX.Leaks.RemovedWhileDeactivating(); }

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void ChangeRemovedWhileActive() { LeakCheck.AssertFreed(NewChangeRemovedWhileActive); }
		static Node NewChangeRemovedWhileActive() { return new UX.Leaks.ChangeRemovedWhileActive(); }
	}
}
