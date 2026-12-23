using Uno;
using Uno.Collections;
using Fuse.Elements;
using Fuse.Controls.Native;

namespace Fuse.Controls
{
	public partial class ScrollViewBase : Fuse.Input.INativeGestureParent
	{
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
	}
}
