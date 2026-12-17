using Uno;

using Fuse.Drawing;
using Fuse.Elements;
using Fuse.Controls.Native;

namespace Fuse.Controls
{
	extern(iOS || Android) static class NativeBackground
	{
		public static bool IsGradient(Brush brush)
		{
			return brush is GradientBrush && !(brush is MeshGradient);
		}

		public static bool TryApply(Element element, Brush brush, ViewHandle view)
		{
			var gradient = brush as GradientBrush;
			if (gradient == null)
				return false;

			var stops = gradient.SortedStops;
			if (stops.Length == 0)
				return false;
			if (stops.Length == 1)
			{
				if defined(Android)
					view.SetBackgroundColor((int)Uno.Color.ToArgb(stops[0].Color));
				else
					view.SetBackgroundColor(stops[0].Color);
				return true;
			}

			var size = element.ActualSize;
			if (size.X <= 0 || size.Y <= 0)
				return true;

			var colors = new float[stops.Length * 4];
			var offsets = new float[stops.Length];
			for (int i = 0; i < stops.Length; ++i)
			{
				var color = stops[i].Color;
				colors[i * 4 + 0] = color.X;
				colors[i * 4 + 1] = color.Y;
				colors[i * 4 + 2] = color.Z;
				colors[i * 4 + 3] = color.W;
				offsets[i] = Math.Clamp(stops[i].Offset, 0.0f, 1.0f);
			}

			var density = element.Viewport.PixelsPerPoint;
			var linear = brush as LinearGradient;
			var radial = brush as RadialGradient;
			var angular = brush as AngularGradient;
			if (linear != null)
			{
				var ends = linear.GetEffectiveEndPoints(size);
				view.SetBackgroundGradient(1, colors, offsets, ends.X, ends.Y, ends.Z, ends.W, size.X, size.Y, density);
				return true;
			}
			if (radial != null)
			{
				var center = radial.GetEffectiveCenter(size);
				view.SetBackgroundGradient(2, colors, offsets, center.X, center.Y, radial.GetEffectiveEndRadius(size), 0, size.X, size.Y, density);
				return true;
			}
			if (angular != null)
			{
				var center = angular.GetEffectiveCenter(size);
				view.SetBackgroundGradient(3, colors, offsets, center.X, center.Y, angular.StartAngle, 0, size.X, size.Y, density);
				return true;
			}
			return false;
		}
	}
}
