using Uno;
using Uno.Collections;
using Fuse.Elements;
using Fuse.Controls.Native;

namespace Fuse.Controls
{
	public partial class ScrollViewBase : Fuse.Input.INativeGestureParent, IUserScrollHost
	{
		void IUserScrollHost.OnUserScrollStarted()
		{
			Fuse.Input.Pointer.LoseSoftCapturesInside(this);
		}

		bool IUserScrollHost.ShouldBeginUserScroll(float2 translation)
		{
			float distance;
			switch (AllowedScrollDirections)
			{
				case ScrollDirections.Horizontal: distance = Math.Abs(translation.X); break;
				case ScrollDirections.Vertical: distance = Math.Abs(translation.Y); break;
				default: distance = Vector.Length(translation); break;
			}
			return !Fuse.Input.Pointer.IsClaimedInside(this, distance);
		}

		void Fuse.Input.INativeGestureParent.OnDescendantGestureCaptured()
		{
			var cancel = NativeView as ICancelUserScroll;
			if (cancel != null)
				cancel.CancelUserScroll();
		}

		IScrollView NativeScrollView
		{
			get { return NativeView as IScrollView; }
		}

		float IScrollViewHost.PixelsPerPoint
		{
			get { return Viewport.PixelsPerPoint; }
		}

		void IScrollViewHost.OnScrollPositionChanged(float2 newScrollPosition)
		{
			SetScrollPosition(newScrollPosition, null);
		}

		void IScrollViewHost.OnInteractionChanged(bool isInteracting)
		{
			if (isInteracting)
				BeginInteraction(_interactionId, OnCancelInteraction);
			else
				EndInteraction(_interactionId);
		}

		void OnCancelInteraction()
		{
			EndInteraction(_interactionId);
		}

		float2 IScrollViewHost.ContentSize
		{
			get
			{
				var content = FirstChild<Element>();
				return content != null ? content.ActualSize : float2(0.0f);
			}
		}

		internal sealed override void CompensateForScrollView(ref float4x4 t)
		{
			t.M41 = t.M41 + ScrollPosition.X;
			t.M42 = t.M42 + ScrollPosition.Y;
		}

		protected override void PushPropertiesToNativeView()
		{
			base.PushPropertiesToNativeView();
			UpdateNativeScrollViewParam();
			PushScrollPositionToNativeView();
		}

		private void UpdateNativeScrollViewParam()
		{
			var nsv = NativeScrollView;
			if (nsv != null)
			{
				nsv.AllowedScrollDirections = AllowedScrollDirections;
				nsv.UserScroll = UserScroll;
				nsv.SnapMinTransform = SnapMinTransform;
				nsv.SnapMaxTransform = SnapMaxTransform;
			}
		}

		void PushScrollPositionToNativeView()
		{
			var nsv = NativeScrollView;
			if (nsv != null)
				nsv.ScrollPosition = ScrollPosition;
		}
	}
}
