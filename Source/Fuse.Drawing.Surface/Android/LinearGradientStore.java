package com.fuse.drawing.surface;

// since we need to provide the linear gradient with
// different stops based on the rotation of the phone
// this class is used as a holder for all that until the
// gradient is actually drawn
public class LinearGradientStore
{
	public int[] colors;
	public float[] stops;
	public android.graphics.SweepGradient sweep;
	public float sweepX;
	public float sweepY;
	public android.graphics.Matrix matrix;

	public String toString()
	{
		return (" " + colors
			+ " " + stops);
	}
}