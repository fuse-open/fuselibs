package com.fuse.android.views;

import android.view.animation.Interpolator;
import android.widget.FrameLayout;
import android.view.View;
import android.view.ViewGroup;
import android.view.MotionEvent;

public class FuseScrollView extends FrameLayout implements ScrollEventHandler {

	private VerticalScrollView _verticalScrollView = null;
	private HorizontalScrollView _horizontalScrollView = null;
	private ViewGroup _currentScrollView = null;
	private boolean _isHorizontal = false;
	private boolean isScrolling = true;
	private boolean _userScrollCancelled = false;
	private boolean _touchActive = false;
	private boolean _userScrollReported = false;
	private long _lastScrollTime = 0;
	private boolean _touchStopsScroll = false;
	private int _pendingX = 0;
	private int _pendingY = 0;
	private boolean _hasPendingPosition = false;
	private android.widget.FrameLayout _container;

	public FuseScrollView(android.content.Context context) {
		super(context);
		_currentScrollView = _verticalScrollView = new VerticalScrollView(context);
		_currentScrollView.setClipChildren(false);
		_currentScrollView.setClipToPadding(false);
		_verticalScrollView.setScrollEventHandler(this);
		addView(_currentScrollView);
		setupContainer();
	}

	public void onScrollChanged(int x, int y, int oldX, int oldY) {
		_lastScrollTime = android.os.SystemClock.uptimeMillis();
		if (_touchActive)
			reportUserScroll();
		if (_hasPendingPosition)
			return;
		if (_scrollEventHandler != null)
			_scrollEventHandler.onScrollChanged(x, y, oldX, oldY);
	}

	ScrollEventHandler _scrollEventHandler;

	public void setScrollEventHandler(ScrollEventHandler scrollEventHandler) {
		_scrollEventHandler = scrollEventHandler;
	}

	ScrollInteractionEventHandler _scrollInteractionHandler;

	public void setScrollInteractionEventHandler(ScrollInteractionEventHandler scrollInteractionHandler) {
		_scrollInteractionHandler = scrollInteractionHandler;
	}

	public void setIsHorizontal(boolean isHorizontal) {
		if (_isHorizontal == isHorizontal)
			return;

		_isHorizontal = isHorizontal;

		removeView(_currentScrollView);

		View[] content = getContent();
		if (_isHorizontal) {
			if (_horizontalScrollView == null) {
				_horizontalScrollView = new HorizontalScrollView(getContext());
				_horizontalScrollView.setScrollEventHandler(this);
				_horizontalScrollView.setClipChildren(false);
				_horizontalScrollView.setClipToPadding(false);
			}
			_currentScrollView = _horizontalScrollView;
		} else {
			_currentScrollView = _verticalScrollView;
		}

		addView(_currentScrollView);
		setContent(content);
	}

	View[] getContent() {
		int childCount = _currentScrollView.getChildCount();
		View[] content = new View[childCount];
		for (int i = 0; i < childCount; i++) {
			content[i] = _currentScrollView.getChildAt(i);
		}
		_currentScrollView.removeAllViews();
		return content;
	}

	void setContent(View[] content) {
		for (View view : content) {
			_currentScrollView.addView(view);
		}
	}

	@Override
	public void addView(View child, ViewGroup.LayoutParams params) {
		if (child == _currentScrollView) {
			super.addView(child, params);
		} else {
			_container.addView(child, params);
		}
	}

	@Override
	public void addView(View child, int index) {
		if (_currentScrollView == child) {
			super.addView(child, index);
		} else {
			_container.addView(child, index);
		}

	}

	@Override
	public void addView(View child) {
		if (child == _currentScrollView) {
			super.addView(child);
		} else {
			_container.addView(child);
		}
	}

	@Override
	public void addView(View child, int width, int height) {
		if (_currentScrollView == child) {
			super.addView(child, width, height);
		} else {
			_container.addView(child, width, height);
		}
	}

	@Override
	public void removeView(View view) {
		if (_currentScrollView == view) {
			super.removeView(view);
		} else {
			_container.removeView(view);
		}
	}

	/*@Override
	public void removeViewAt(int index) {
		_currentScrollView.removeViewAt(index);
	}*/

	@Override
	public void setScrollX(int value) {
		_pendingX = value;
		_hasPendingPosition = true;
		_currentScrollView.setScrollX(value);
	}

	@Override
	public void setScrollY(int value) {
		_pendingY = value;
		_hasPendingPosition = true;
		_currentScrollView.setScrollY(value);
	}

	@Override
	protected void onLayout(boolean changed, int left, int top, int right, int bottom) {
		super.onLayout(changed, left, top, right, bottom);
		applyPendingPosition();
	}

	private void applyPendingPosition() {
		if (!_hasPendingPosition)
			return;
		View child = _currentScrollView.getChildCount() > 0 ? _currentScrollView.getChildAt(0) : null;
		int rangeX = child == null ? 0 : Math.max(0, child.getWidth() - _currentScrollView.getWidth());
		int rangeY = child == null ? 0 : Math.max(0, child.getHeight() - _currentScrollView.getHeight());
		if (_pendingX > rangeX || _pendingY > rangeY)
			return;
		_currentScrollView.scrollTo(_pendingX, _pendingY);
		_hasPendingPosition = false;
		int x = _currentScrollView.getScrollX();
		int y = _currentScrollView.getScrollY();
		if (_scrollEventHandler != null)
			_scrollEventHandler.onScrollChanged(x, y, x, y);
	}

	@Override
	public void setLayoutParams(ViewGroup.LayoutParams params) {
		super.setLayoutParams(params);
		//_currentScrollView.setLayoutParams(new ViewGroup.LayoutParams(params));
	}

	private void reportUserScroll() {
		if (_userScrollReported || _userScrollCancelled)
			return;
		_userScrollReported = true;
		if (_scrollInteractionHandler != null)
			_scrollInteractionHandler.onUserScrollStarted();
	}

	public void cancelUserScroll() {
		if (_userScrollCancelled)
			return;
		_userScrollCancelled = true;
		long now = android.os.SystemClock.uptimeMillis();
		MotionEvent cancel = MotionEvent.obtain(now, now, MotionEvent.ACTION_CANCEL, 0, 0, 0);
		_currentScrollView.onTouchEvent(cancel);
		cancel.recycle();
		if (_scrollInteractionHandler != null)
			_scrollInteractionHandler.onInteractionChanged(false);
	}

	@Override
	public boolean onInterceptTouchEvent(MotionEvent ev) {
		if (!_userScrollCancelled)
			_currentScrollView.onInterceptTouchEvent(ev);
		return true;
	}

	@Override
	public boolean dispatchTouchEvent(MotionEvent ev) {
		int action = ev.getActionMasked();
		if (action == MotionEvent.ACTION_DOWN) {
			_hasPendingPosition = false;
			_touchStopsScroll = android.os.SystemClock.uptimeMillis() - _lastScrollTime < 100;
			_userScrollCancelled = false;
			_userScrollReported = false;
			_touchActive = true;
		} else if (_touchStopsScroll) {
			reportUserScroll();
		}
		if (!_userScrollCancelled)
			_currentScrollView.dispatchTouchEvent(ev);
		boolean handled = super.dispatchTouchEvent(ev);
		if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL)
			_touchActive = false;
		return handled;
	}


	@Override
	public boolean onTouchEvent(MotionEvent ev) {
		if (this.isScrolling && !_userScrollCancelled) {
			if (_scrollInteractionHandler != null) {
				if (ev.getAction() == MotionEvent.ACTION_DOWN)
					_scrollInteractionHandler.onInteractionChanged(true);
				else if (ev.getAction() == MotionEvent.ACTION_UP || ev.getAction() == MotionEvent.ACTION_CANCEL)
					_scrollInteractionHandler.onInteractionChanged(false);
			}
			return _currentScrollView.onTouchEvent(ev);
		} else {
			return super.onTouchEvent(ev);
		}
	}

	public void smoothScrollTo(int x, int y) {
		_hasPendingPosition = false;
		if (_currentScrollView instanceof VerticalScrollView)
			((VerticalScrollView)_currentScrollView).smoothScrollTo(x, y);
		else
			((HorizontalScrollView)_currentScrollView).smoothScrollTo(x, y);
	}

	public void setScrolling(boolean isScrolling) {
        this.isScrolling = isScrolling;
    }

	public void setDisableBounceStart(boolean disableBounceStart) {
		if (_currentScrollView instanceof VerticalScrollView)
			((VerticalScrollView)_currentScrollView).setDisableBounceStart(!disableBounceStart);
		else
			((HorizontalScrollView)_currentScrollView).setDisableBounceStart(!disableBounceStart);
	}

	public void setDisableBounceEnd(boolean disableBounceEnd) {
		if (_currentScrollView instanceof VerticalScrollView)
			((VerticalScrollView)_currentScrollView).setDisableBounceEnd(!disableBounceEnd);
		else
			((HorizontalScrollView)_currentScrollView).setDisableBounceEnd(!disableBounceEnd);
	}

	private void setupContainer() {
		_container = new android.widget.FrameLayout(com.fuse.Activity.getRootActivity());
		_container.setFocusable(true);
		_container.setFocusableInTouchMode(true);
		_container.setClipChildren(false);
		_container.setClipToPadding(false);
		if (_currentScrollView instanceof VerticalScrollView)
			_container.setLayoutParams(new android.widget.LinearLayout.LayoutParams(android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.WRAP_CONTENT));
		else
			_container.setLayoutParams(new android.widget.LinearLayout.LayoutParams(android.view.ViewGroup.LayoutParams.WRAP_CONTENT, android.view.ViewGroup.LayoutParams.MATCH_PARENT));
		_currentScrollView.addView(_container);
	}

	public static class DefaultQuartOutInterpolator implements Interpolator {

		@Override
		public float getInterpolation(float input) {
			return (float) (1.0f - Math.pow(1 - input, 4));
		}
	}

	public interface OnOverScrollListener {
		/**
		 * @param fromStart LTR, the left is start; RTL, the right is start.
		 */
		void onOverScrolling(boolean fromStart, int overScrolledDistance);
	}
}