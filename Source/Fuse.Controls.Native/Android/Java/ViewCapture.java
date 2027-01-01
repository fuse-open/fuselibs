package com.fuse.android.views;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.graphics.Picture;
import android.os.Build;
import android.view.TextureView;
import android.view.View;
import java.io.FileOutputStream;
import java.io.IOException;

public class ViewCapture {

	private static final int TILE_SIZE = 4096;
	private static boolean _softwareCapture;

	public static String savePng(View view, float x, float y, int width, int height, String path) {
		Bitmap bitmap = null;
		try {
			bitmap = Build.VERSION.SDK_INT >= 28
				? drawHardware(view, x, y, width, height)
				: drawSoftware(view, x, y, width, height);
			try (FileOutputStream stream = new FileOutputStream(path)) {
				if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream))
					throw new IOException("PNG compression failed");
			}
			return null;
		} catch (Exception | OutOfMemoryError e) {
			return e.toString();
		} finally {
			if (bitmap != null)
				bitmap.recycle();
		}
	}

	private static Bitmap drawHardware(View view, float x, float y, int width, int height) {
		if (width <= TILE_SIZE && height <= TILE_SIZE)
			return drawTile(view, x, y, width, height);

		Bitmap result = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
		Canvas canvas = new Canvas(result);
		for (int top = 0; top < height; top += TILE_SIZE) {
			for (int left = 0; left < width; left += TILE_SIZE) {
				Bitmap tile = drawTile(view, x + left, y + top, Math.min(TILE_SIZE, width - left), Math.min(TILE_SIZE, height - top));
				Bitmap pixels = tile.copy(Bitmap.Config.ARGB_8888, false);
				tile.recycle();
				canvas.drawBitmap(pixels, left, top, null);
				pixels.recycle();
			}
		}
		return result;
	}

	private static Bitmap drawTile(final View view, final float x, final float y, final int width, final int height) {
		Bitmap tile = Bitmap.createBitmap(new Picture() {
			@Override
			public int getWidth() { return width; }

			@Override
			public int getHeight() { return height; }

			@Override
			public boolean requiresHardwareAcceleration() { return true; }

			@Override
			public void draw(Canvas canvas) {
				canvas.drawColor(Color.WHITE);
				canvas.translate(-x - view.getScrollX(), -y - view.getScrollY());
				view.draw(canvas);
			}
		});
		if (tile == null)
			throw new IllegalStateException("Could not draw the view");
		return tile;
	}

	private static Bitmap drawSoftware(View view, float x, float y, int width, int height) {
		Bitmap result = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
		result.eraseColor(Color.WHITE);
		Canvas canvas = new Canvas(result);
		canvas.translate(-x, -y);
		_softwareCapture = true;
		try {
			if (view instanceof TextureView)
				drawTexture((TextureView)view, canvas, 1f);
			else {
				canvas.translate(-view.getScrollX(), -view.getScrollY());
				view.draw(canvas);
			}
		} finally {
			_softwareCapture = false;
		}
		return result;
	}

	static boolean isSoftwareCapture(Canvas canvas) {
		return _softwareCapture && !canvas.isHardwareAccelerated();
	}

	static boolean beginChild(Canvas canvas, View child) {
		child.destroyDrawingCache();

		if (child instanceof TextureView) {
			canvas.save();
			canvas.translate(child.getLeft(), child.getTop());
			canvas.concat(child.getMatrix());
			drawTexture((TextureView)child, canvas, child.getAlpha());
			canvas.restore();
			return false;
		}

		canvas.save();
		Matrix inverse = new Matrix();
		if (child.getClipToOutline() && child.getMatrix().invert(inverse)) {
			canvas.translate(child.getLeft(), child.getTop());
			canvas.concat(child.getMatrix());
			canvas.clipRect(0, 0, child.getWidth(), child.getHeight());
			canvas.concat(inverse);
			canvas.translate(-child.getLeft(), -child.getTop());
		}
		return true;
	}

	static void endChild(Canvas canvas, View child) {
		canvas.restore();
		child.destroyDrawingCache();
	}

	private static void drawTexture(TextureView view, Canvas canvas, float alpha) {
		Bitmap content = view.getBitmap();
		if (content == null)
			return;
		Paint paint = new Paint(Paint.FILTER_BITMAP_FLAG);
		paint.setAlpha(Math.round(alpha * 255));
		canvas.drawBitmap(content, view.getTransform(null), paint);
		content.recycle();
	}
}
