package com.fuse.android.views;

public class StrokedTextView extends android.widget.TextView {

	private float _strokeWidth;
	private int _strokeColor;
	private boolean _drawing;

	public StrokedTextView(android.content.Context context) {
		super(context);
	}

	public void setStroke(int color, float widthInPixels) {
		_strokeColor = color;
		_strokeWidth = widthInPixels;
		invalidate();
	}

	public void setFillShader(android.graphics.Shader shader) {
		getPaint().setShader(shader);
		invalidate();
	}

	@Override
	public void invalidate() {
		if (!_drawing)
			super.invalidate();
	}

	@Override
	protected void onDraw(android.graphics.Canvas canvas) {
		super.onDraw(canvas);
		if (_strokeWidth <= 0)
			return;

		android.text.TextPaint paint = getPaint();
		int color = getCurrentTextColor();
		android.graphics.Shader shader = paint.getShader();
		_drawing = true;
		try {
			paint.setStyle(android.graphics.Paint.Style.STROKE);
			paint.setStrokeWidth(_strokeWidth);
			paint.setStrokeJoin(android.graphics.Paint.Join.ROUND);
			paint.setShader(null);
			setTextColor(_strokeColor);
			super.onDraw(canvas);
		} finally {
			paint.setStyle(android.graphics.Paint.Style.FILL);
			paint.setShader(shader);
			setTextColor(color);
			_drawing = false;
		}
	}
}
