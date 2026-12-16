using Uno;
using Uno.Testing;

using Fuse.Controls;
using FuseTest;

namespace Fuse.Effects.Test
{
	public class ColorEffectsTest : TestBase
	{
		const float Luminance = 0.5468f;

		[Test]
		public void GlassShowsBlurredBackground()
		{
			var root = new Panel();
			var background = new Panel();
			var red = new Rectangle();
			red.Color = float4(1, 0, 0, 1);
			background.Children.Add(red);
			var glassHost = new Rectangle();
			glassHost.Children.Add(new Glass { Radius = 2, Background = background });
			root.Children.Add(glassHost);
			root.Children.Add(background);

			using (var testRoot = TestRootPanel.CreateWithChild(root, int2(10)))
			{
				testRoot.StepFrame(2);
				using (var fb = testRoot.CaptureDraw())
					fb.AssertPixel(float4(1, 0, 0, 1), int2(5, 5), 0.06f);
			}
		}

		[Test]
		public void Desaturate()
		{
			var p = new global::UX.DesaturateRed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(10)))
			{
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(float4(Luminance, Luminance, Luminance, 1), int2(5, 5), 0.02f);
			}
		}

		[Test]
		public void DesaturateNone()
		{
			var p = new global::UX.DesaturateNone();
			using (var root = TestRootPanel.CreateWithChild(p, int2(10)))
			{
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(float4(1, 0, 0, 1), int2(5, 5), 0.02f);
			}
		}

		[Test]
		public void Duotone()
		{
			var p = new global::UX.DuotoneRed();
			using (var root = TestRootPanel.CreateWithChild(p, int2(10)))
			{
				using (var fb = root.CaptureDraw())
					fb.AssertPixel(float4(0, Luminance, 1 - Luminance, 1), int2(5, 5), 0.02f);
			}
		}
	}
}
