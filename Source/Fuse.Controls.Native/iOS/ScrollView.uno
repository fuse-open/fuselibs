using Uno;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native.iOS
{
	extern(!iOS) public class ScrollView
	{
		[UXConstructor]
		public ScrollView([UXParameter("Host")]IScrollViewHost host) { }
	}

	[Require("source.include", "iOS/Helpers.h")]
	[Require("source.include", "UIKit/UIKit.h")]
	[Require("source.include", "CoreGraphics/CoreGraphics.h")]
	extern(iOS) public class ScrollView : View, IScrollView, ICancelUserScroll
	{
		ObjC.Object _delegateHandle;
		IScrollViewHost _host;

		ScrollDirections _scrollDirection;
		public ScrollDirections AllowedScrollDirections
		{
			set { _scrollDirection = value; }
		}

		public bool UserScroll
		{
			set { SetUserScroll(Handle, value); }
		}

		bool _snapMinTransform;
		public bool SnapMinTransform
		{
			set { _snapMinTransform = value; }
		}

		bool _snapMaxTransform;
		public bool SnapMaxTransform
		{
			set { _snapMaxTransform = value; }
		}

		void ICancelUserScroll.CancelUserScroll()
		{
			CancelUserScroll(Handle);
		}

		[Foreign(Language.ObjC)]
		static void CancelUserScroll(ObjC.Object handle)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			scrollView.panGestureRecognizer.enabled = NO;
			scrollView.panGestureRecognizer.enabled = YES;
		@}

		[Foreign(Language.ObjC)]
		static void SetUserScroll(ObjC.Object handle, bool isScroll)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			scrollView.scrollEnabled = isScroll;
		@}

		float2 _pendingPosition;
		bool _hasPendingPosition;

		public float2 ScrollPosition
		{
			set
			{
				_pendingPosition = value;
				_hasPendingPosition = true;
				SetContentOffset(Handle, value.X, value.Y, false);
			}
		}

		public float2 Goto
		{
			set
			{
				_hasPendingPosition = false;
				SetContentOffset(Handle, value.X, value.Y, true);
			}
		}

		void ApplyPendingPosition(float2 contentSize)
		{
			if (!_hasPendingPosition)
				return;
			float x, y;
			GetContentOffset(Handle, out x, out y);
			if (x != _pendingPosition.X || y != _pendingPosition.Y)
			{
				SetContentOffset(Handle, _pendingPosition.X, _pendingPosition.Y, false);
				GetContentOffset(Handle, out x, out y);
			}
			var room = contentSize - Size;
			if (Math.Abs(x - _pendingPosition.X) < 0.5f && Math.Abs(y - _pendingPosition.Y) < 0.5f
				&& room.X >= _pendingPosition.X - 0.5f && room.Y >= _pendingPosition.Y - 0.5f)
			{
				_hasPendingPosition = false;
				_host.OnScrollPositionChanged(float2(x, y));
			}
		}

		[UXConstructor]
		public ScrollView([UXParameter("Host")]IScrollViewHost host) : base(Create())
		{
			_host = host;
			_delegateHandle = AddCallback(Handle, OnScrollViewDidScroll, OnInteractionChanged);
			SetShouldBeginUserScroll(Handle, ShouldBeginUserScroll);
		}

		bool ShouldBeginUserScroll(float x, float y)
		{
			var host = _host as IUserScrollHost;
			return host == null || host.ShouldBeginUserScroll(float2(x, y));
		}

		[Foreign(Language.ObjC)]
		static void SetShouldBeginUserScroll(ObjC.Object handle, Func<float, float, bool> callback)
		@{
			FuseUIScrollView* scrollView = (FuseUIScrollView*)handle;
			[scrollView setShouldBeginUserScroll: callback];
		@}

		public override void Dispose()
		{
			ClearDelegate(Handle);
			_delegateHandle = null;
			_host = null;
			base.Dispose();
		}

		[Foreign(Language.ObjC)]
		static void ClearDelegate(ObjC.Object handle)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			[scrollView setDelegate:nil];
			[(FuseUIScrollView*)scrollView setShouldBeginUserScroll:nil];
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object Create()
		@{
			::UIScrollView* scrollView = [[FuseUIScrollView alloc] init];
			[scrollView setMultipleTouchEnabled:true];
			[scrollView setOpaque:true];
			scrollView.showsHorizontalScrollIndicator = false;
			scrollView.showsVerticalScrollIndicator = false;
			// Fuse lays the content out around the safe area itself (ClientPanel, SafeEdgePanel).
			// Left to UIKit, the scroll view also insets its content by the part of the safe area
			// it overlaps, which shifts the content when Fuse first places the view.
			scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
			scrollView.delaysContentTouches = NO;
			[scrollView addGestureRecognizer:[[TouchStopsScrollRecognizer alloc] init]];
			return  scrollView;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object AddCallback(ObjC.Object handle, Action<ObjC.Object> callback, Action<bool> interactingCallback)
		@{
			ScrollViewDelegate* del = [[ScrollViewDelegate alloc] init];
			[del setDidScrollCallback: callback];
			[del setDidInteractinglCallback: interactingCallback];
			::UIScrollView* scrollView =  (::UIScrollView*)handle;
			[scrollView setDelegate:del];
			return del;
		@}

		void OnScrollViewDidScroll(ObjC.Object scrollViewHandle)
		{
			float x = 0.0f;
			float y = 0.0f;
			GetContentOffset(Handle, out x, out y);
			if (!_hasPendingPosition)
				_host.OnScrollPositionChanged(float2(x, y));
			if (!_snapMinTransform)
				SetDisableBounceStart(Handle, _scrollDirection == ScrollDirections.Horizontal);
			if (!_snapMaxTransform)
				SetDisableBounceEnd(Handle, _scrollDirection == ScrollDirections.Horizontal);
		}

		void OnInteractionChanged(bool isInteracting)
		{
			if (isInteracting)
				_hasPendingPosition = false;
			_host.OnInteractionChanged(isInteracting);
		}

		internal protected override void OnSizeChanged()
		{
			var contentSize = _host.ContentSize;
			SetContentSize(Handle, contentSize.X, contentSize.Y);
			ApplyPendingPosition(contentSize);
		}

		[Foreign(Language.ObjC)]
		static void SetDisableBounceStart(ObjC.Object handle, bool isHorizontal)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			if (isHorizontal)
			{
				if (scrollView.contentOffset.x < 0) {
					scrollView.contentOffset = CGPointMake(0, scrollView.contentOffset.y);
				}
			}
			else
			{
				if (scrollView.contentOffset.y < 0) {
					scrollView.contentOffset = CGPointMake(scrollView.contentOffset.x, 0);
				}
			}
		@}

		[Foreign(Language.ObjC)]
		static void SetDisableBounceEnd(ObjC.Object handle, bool isHorizontal)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			if (isHorizontal)
			{
				CGFloat rightOffset = scrollView.contentSize.width - scrollView.bounds.size.width;
				if (rightOffset > 0 && scrollView.contentOffset.x > rightOffset) {
					scrollView.contentOffset = CGPointMake(rightOffset, scrollView.contentOffset.y);
				}
			}
			else
			{
				CGFloat bottomOffset = scrollView.contentSize.height - scrollView.bounds.size.height;
				if (scrollView.contentOffset.y > bottomOffset) {
					scrollView.contentOffset = CGPointMake(scrollView.contentOffset.x, bottomOffset);
				}
			}
		@}

		[Foreign(Language.ObjC)]
		static void SetContentOffset(ObjC.Object handle, float x, float y, bool animated)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			CGPoint p = { 0 };
			p.x = (CGFloat)x;
			p.y = (CGFloat)y;
			[scrollView setContentOffset:p animated:animated];
		@}

		[Foreign(Language.ObjC)]
		static void GetContentOffset(ObjC.Object handle, out float x, out float y)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			CGPoint offset = [scrollView contentOffset];
			*x = offset.x;
			*y = offset.y;
		@}

		[Foreign(Language.ObjC)]
		static void SetContentSize(ObjC.Object handle, float w, float h)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			CGSize size = { 0 };
			size.width = (CGFloat)w;
			size.height = (CGFloat)h;
			[scrollView setContentSize:size];
		@}

		[Foreign(Language.ObjC)]
		static void GetContentSize(ObjC.Object handle, out float w, out float h)
		@{
			::UIScrollView* scrollView = (::UIScrollView*)handle;
			CGSize size = [scrollView contentSize];
			*w = (float)size.width;
			*h = (float)size.height;
		@}

	}
}