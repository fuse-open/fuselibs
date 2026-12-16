package com.fuse.android.views;

import android.graphics.Bitmap;
import android.graphics.BlurMaskFilter;
import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PixelFormat;
import android.graphics.PorterDuff;
import android.graphics.PorterDuffXfermode;
import android.graphics.RectF;
import android.graphics.drawable.Drawable;
import android.os.Build;
import android.text.Layout;
import android.text.TextPaint;
import android.view.Gravity;
import android.view.View;
import android.widget.TextView;
import java.lang.ref.WeakReference;
import java.util.WeakHashMap;

public class TextInnerShadow {

	private static final WeakHashMap<View, WeakReference<ShadowDrawable>> _drawables = new WeakHashMap<View, WeakReference<ShadowDrawable>>();

	public static boolean set(View view, int color, float dx, float dy, float sigma) {
		if (!(view instanceof TextView))
			return false;
		clear(view);
		float density = view.getResources().getDisplayMetrics().density;
		ShadowDrawable drawable = new ShadowDrawable((TextView)view, color, dx * density, dy * density, sigma * density);
		view.getOverlay().add(drawable);
		view.addOnAttachStateChangeListener(drawable);
		_drawables.put(view, new WeakReference<ShadowDrawable>(drawable));
		view.invalidate();
		return true;
	}

	public static void clear(View view) {
		WeakReference<ShadowDrawable> reference = _drawables.remove(view);
		ShadowDrawable drawable = reference != null ? reference.get() : null;
		if (drawable == null)
			return;
		view.removeOnAttachStateChangeListener(drawable);
		view.getOverlay().remove(drawable);
		drawable.release();
		view.invalidate();
	}

	private static float blurRadius(float sigma) {
		return sigma > 0.5f ? (sigma - 0.5f) / 0.57735f : 0f;
	}

	private static class ShadowDrawable extends Drawable implements View.OnAttachStateChangeListener {
		private final TextView _view;
		private final int _color;
		private final float _dx;
		private final float _dy;
		private final float _radius;
		private final Paint _bitmapPaint = new Paint();
		private final Paint _glyphPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
		private final Paint _shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
		private final Paint _maskPaint = new Paint();
		private final Path _glyphs = new Path();
		private final Path _line = new Path();
		private final Path _ring = new Path();
		private final Path _simplified = new Path();
		private final Path _empty = new Path();
		private final Canvas _canvas = new Canvas();
		private final Canvas _maskCanvas = new Canvas();

		private Bitmap _bitmap;
		private Bitmap _mask;
		private int _originX;
		private int _originY;
		private final RectF _bounds = new RectF();
		private String _lastText;
		private int _lastWidth;
		private int _lastHeight;
		private float _lastSize;
		private int _lastTypeface;
		private float _lastSpacing;
		private int _lastLines;
		private int _lastGravity;
		private int _lastMaxLines;
		private int _lastFlags;
		private int _lastPaddingLeft;
		private int _lastPaddingTop;

		ShadowDrawable(TextView view, int color, float dx, float dy, float sigma) {
			_view = view;
			_color = color;
			_dx = dx;
			_dy = dy;
			_radius = blurRadius(sigma);
			_glyphPaint.setColor(0xff000000);
			_shadowPaint.setColor(color);
			if (_radius > 0)
				_shadowPaint.setMaskFilter(new BlurMaskFilter(_radius, BlurMaskFilter.Blur.NORMAL));
			_maskPaint.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.DST_IN));
		}

		void release() {
			if (_bitmap != null) {
				_bitmap.recycle();
				_bitmap = null;
			}
			if (_mask != null) {
				_mask.recycle();
				_mask = null;
			}
			_canvas.setBitmap(null);
			_maskCanvas.setBitmap(null);
			_glyphs.reset();
			_line.reset();
			_ring.reset();
			_simplified.reset();
			_lastText = null;
		}

		@Override
		public void onViewAttachedToWindow(View v) {
		}

		@Override
		public void onViewDetachedFromWindow(View v) {
			release();
		}

		private boolean upToDate(Layout layout, int w, int h) {
			if (_lastText == null)
				return false;
			TextPaint paint = layout.getPaint();
			int flags = (paint.isFakeBoldText() ? 1 : 0) | (paint.isAntiAlias() ? 2 : 0);
			return w == _lastWidth && h == _lastHeight
				&& paint.getTextSize() == _lastSize
				&& System.identityHashCode(paint.getTypeface()) == _lastTypeface
				&& paint.getLetterSpacing() == _lastSpacing
				&& layout.getLineCount() == _lastLines
				&& _view.getGravity() == _lastGravity
				&& _view.getMaxLines() == _lastMaxLines
				&& flags == _lastFlags
				&& _view.getCompoundPaddingLeft() == _lastPaddingLeft
				&& _view.getExtendedPaddingTop() == _lastPaddingTop
				&& _lastText.contentEquals(layout.getText());
		}

		private void remember(Layout layout, int w, int h) {
			TextPaint paint = layout.getPaint();
			_lastText = layout.getText().toString();
			_lastWidth = w;
			_lastHeight = h;
			_lastSize = paint.getTextSize();
			_lastTypeface = System.identityHashCode(paint.getTypeface());
			_lastSpacing = paint.getLetterSpacing();
			_lastLines = layout.getLineCount();
			_lastGravity = _view.getGravity();
			_lastMaxLines = _view.getMaxLines();
			_lastFlags = (paint.isFakeBoldText() ? 1 : 0) | (paint.isAntiAlias() ? 2 : 0);
			_lastPaddingLeft = _view.getCompoundPaddingLeft();
			_lastPaddingTop = _view.getExtendedPaddingTop();
		}

		private void buildGlyphs(Layout layout, int w, int h) {
			_glyphs.rewind();
			CharSequence text = layout.getText();
			String string = text.toString();
			TextPaint paint = layout.getPaint();
			int boxHeight = h - _view.getExtendedPaddingTop() - _view.getExtendedPaddingBottom();
			int offsetY = 0;
			int vertical = _view.getGravity() & Gravity.VERTICAL_GRAVITY_MASK;
			if (vertical == Gravity.BOTTOM)
				offsetY = boxHeight - layout.getHeight();
			else if (vertical == Gravity.CENTER_VERTICAL)
				offsetY = (boxHeight - layout.getHeight()) / 2;
			float originX = _view.getCompoundPaddingLeft();
			float originY = _view.getExtendedPaddingTop() + Math.max(0, offsetY);

			for (int i = 0; i < layout.getLineCount(); i++) {
				int start = layout.getLineStart(i);
				int end = layout.getLineEnd(i);
				while (end > start && text.charAt(end - 1) == '\n')
					end--;
				int from = start;
				int to = end;
				boolean ellipsis = layout.getEllipsisCount(i) > 0;
				if (ellipsis)
					to = Math.min(start + layout.getEllipsisStart(i), end);
				if (to > from) {
					_line.rewind();
					paint.getTextPath(string, from, to, 0, 0, _line);
					_glyphs.addPath(_line, originX + layout.getLineLeft(i), originY + layout.getLineBaseline(i));
				}
				if (ellipsis) {
					_line.rewind();
					float advance = paint.measureText(text, from, to);
					paint.getTextPath("\u2026", 0, 1, advance, 0, _line);
					_glyphs.addPath(_line, originX + layout.getLineLeft(i), originY + layout.getLineBaseline(i));
				}
			}

			if (Build.VERSION.SDK_INT >= 19) {
				_simplified.rewind();
				if (_simplified.op(_glyphs, _empty, Path.Op.UNION)) {
					_glyphs.rewind();
					_glyphs.addPath(_simplified);
				}
			}
		}

		private static Bitmap fit(Bitmap bitmap, int w, int h) {
			if (bitmap != null && bitmap.getAllocationByteCount() >= w * h * 4) {
				bitmap.reconfigure(w, h, Bitmap.Config.ARGB_8888);
				bitmap.eraseColor(0);
				return bitmap;
			}
			if (bitmap != null)
				bitmap.recycle();
			return Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
		}

		private void rebuild(Layout layout, int w, int h) {
			buildGlyphs(layout, w, h);
			remember(layout, w, h);

			_glyphs.computeBounds(_bounds, true);
			if (_bounds.isEmpty()) {
				if (_bitmap != null)
					_bitmap.recycle();
				_bitmap = null;
				return;
			}

			int pad = (int)Math.ceil(_radius * 2) + (int)Math.ceil(Math.max(Math.abs(_dx), Math.abs(_dy))) + 3;
			_originX = (int)Math.floor(_bounds.left) - 1;
			_originY = (int)Math.floor(_bounds.top) - 1;
			int bw = (int)Math.ceil(_bounds.right) - _originX + 1;
			int bh = (int)Math.ceil(_bounds.bottom) - _originY + 1;

			_mask = fit(_mask, bw, bh);
			_maskCanvas.setBitmap(_mask);
			_maskCanvas.save();
			_maskCanvas.translate(-_originX, -_originY);
			_maskCanvas.drawPath(_glyphs, _glyphPaint);
			_maskCanvas.restore();

			_bitmap = fit(_bitmap, bw, bh);
			_canvas.setBitmap(_bitmap);
			_ring.rewind();
			_ring.setFillType(Path.FillType.EVEN_ODD);
			_ring.addRect(_bounds.left - pad, _bounds.top - pad, _bounds.right + pad, _bounds.bottom + pad, Path.Direction.CW);
			_ring.addPath(_glyphs);
			_canvas.save();
			_canvas.translate(-_originX + _dx, -_originY + _dy);
			_canvas.drawPath(_ring, _shadowPaint);
			_canvas.restore();
			_canvas.drawBitmap(_mask, 0, 0, _maskPaint);
		}

		@Override
		public void draw(Canvas canvas) {
			Layout layout = _view.getLayout();
			int w = _view.getWidth();
			int h = _view.getHeight();
			if (layout == null || w <= 0 || h <= 0 || layout.getText().length() == 0)
				return;
			if (!upToDate(layout, w, h))
				rebuild(layout, w, h);
			if (_bitmap != null)
				canvas.drawBitmap(_bitmap, _originX, _originY, _bitmapPaint);
		}

		@Override
		public void setAlpha(int alpha) {
		}

		@Override
		public void setColorFilter(ColorFilter colorFilter) {
		}

		@Override
		public int getOpacity() {
			return PixelFormat.TRANSLUCENT;
		}
	}
}
