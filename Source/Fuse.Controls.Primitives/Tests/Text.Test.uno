using Uno;
using Uno.Testing;
using Fuse.Drawing;
using Fuse;
using Fuse.Controls;
using Fuse.Controls.FuseTextRenderer;
using FuseTest;

namespace Fuse.Controls.Primitives.Test
{
	public class TextTest : TestBase
	{
		[Test]
		public void LineSpacingAffectsHeight()
		{
			var e = new UX.LineSpacingText();
			var sp = new StackPanel();
			sp.Children.Add(e);
			using (var root = TestRootPanel.CreateWithChild(sp))
			{
				Assert.IsTrue(e.ActualSize.Y > 0);

				var previousHeight = e.ActualSize.Y;
				e.LineSpacing = 10;
				root.UpdateLayout();
				Assert.IsTrue(e.ActualSize.Y > previousHeight);

				previousHeight = e.ActualSize.Y;
				e.LineSpacing = 20;
				root.UpdateLayout();
				Assert.IsTrue(e.ActualSize.Y > previousHeight);
			}
		}

		[Test]
		public void TextWrappingAffectsSize()
		{
			var e = new UX.TextWrappingText();
			var sp = new StackPanel();
			sp.Children.Add(e);
			using (var root = TestRootPanel.CreateWithChild(sp, int2(100, 600)))
			{
				var noWrapSize = e.ActualSize;
				Assert.IsTrue(noWrapSize.X > 0 && noWrapSize.Y > 0);

				e.TextWrapping = TextWrapping.Wrap;
				root.UpdateLayout();
				var wrapSize = e.ActualSize;

				Assert.IsTrue(wrapSize.Y > noWrapSize.Y);
			}
		}

		[Test]
		public extern(USE_HARFBUZZ) void TextTruncationAffectsRenderBounds()
		{
			var e = new UX.TextWrappingText();
			var sp = new StackPanel();
			sp.Children.Add(e);
			using (var root = TestRootPanel.CreateWithChild(sp, int2(100, 600)))
			{
				root.TestDraw();
				var noneTruncatedSize = e.RenderBoundsWithoutEffects.FlatRect.Size;
				Assert.IsTrue(noneTruncatedSize.X > 0 && noneTruncatedSize.Y > 0);

				e.TextTruncation = TextTruncation.Standard;
				root.UpdateLayout();
				root.TestDraw();
				var truncatedSize = e.RenderBoundsWithoutEffects.FlatRect.Size;

				Assert.IsTrue(truncatedSize.X < noneTruncatedSize.X);
			}
		}

		[Test]
		[Ignore("https://github.com/fuse-open/fuselibs/issues/671", "Android || iOS")]
		public void FontSizeAffectsHeight()
		{
			var e = new UX.TextWrappingText();
			var sp = new StackPanel();
			sp.Children.Add(e);
			using (var root = TestRootPanel.CreateWithChild(sp))
			{
				var smallSize = e.ActualSize;
				Assert.IsTrue(smallSize.X > 0 && smallSize.Y > 0);

				e.FontSize = 100;
				root.UpdateLayout();
				var bigSize = e.ActualSize;

				Assert.IsTrue(bigSize.Y > smallSize.Y);
			}
		}

		[Test]
		public void OutlineAndFillDefaults()
		{
			var t = new Text();
			Assert.AreEqual(0, t.StrokeWidth);
			Assert.AreEqual(float4(0, 0, 0, 1), t.StrokeColor);
			Assert.IsTrue(t.Fill == null);

			t.StrokeWidth = 3;
			t.StrokeColor = float4(1, 0, 0, 1);
			Assert.AreEqual(3, t.StrokeWidth);
			Assert.AreEqual(float4(1, 0, 0, 1), t.StrokeColor);
		}

		[Test]
		public void TextFillSetsTheFillOfItsText()
		{
			var brush = new LinearGradient(new GradientStop(float4(1), 0), new GradientStop(float4(0), 1));
			var text = new Text{ Value = "gradient" };
			var fill = new TextFill{ Brush = brush };
			text.Children.Add(fill);

			using (var diagnostics = new RecordDiagnosticGuard())
			using (var root = TestRootPanel.CreateWithChild(text))
			{
				Assert.IsTrue(text.Fill == brush);

				text.Children.Remove(fill);
				Assert.IsTrue(text.Fill == null);
				Assert.AreEqual(1, diagnostics.DequeueAll().Count);
			}
		}

		[Test]
		public extern(USE_HARFBUZZ) void QuantizeRenderScaleBucketsAndHysteresis()
		{
			// Zoomed-out / 1x / invalid scales stay at 1.0x
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 0.5f));
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 1.0f));
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 1.04f));
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(2.0f, float.NaN));
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(2.0f, float.PositiveInfinity));

			// Exact crisp bucket hits across 1.5x..4.0x and clamp above 4.0x
			Assert.AreEqual(1.5f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 1.5f));
			Assert.AreEqual(2.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 2.0f));
			Assert.AreEqual(2.5f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 2.5f));
			Assert.AreEqual(3.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 3.0f));
			Assert.AreEqual(4.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 4.0f));
			Assert.AreEqual(4.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(1.0f, 6.0f));

			// Smooth zoom 1.0x -> 2.5x: few discrete transitions and never > 1.15x upscale
			float cur = 1.0f;
			int transitions = 0;
			for (int i = 0; i <= 30; ++i)
			{
				float raw = 1.0f + i * 0.05f;
				float next = FuseTextRenderer.TextRenderer.QuantizeRenderScale(cur, raw);
				if (next != cur)
				{
					transitions++;
					cur = next;
				}
				Assert.IsTrue(raw / cur <= 1.15f);
			}
			Assert.AreEqual(2.5f, cur);
			Assert.IsTrue(transitions <= 3);

			// Jitter near bucket threshold (2.25x <-> 2.15x) must NOT thrash
			int jitterTransitions = 0;
			cur = 2.5f;
			float[] jitter = new float[] { 2.24f, 2.18f, 2.26f, 2.15f, 2.30f, 2.20f, 2.50f };
			for (int i = 0; i < jitter.Length; ++i)
			{
				float next = FuseTextRenderer.TextRenderer.QuantizeRenderScale(cur, jitter[i]);
				if (next != cur)
				{
					jitterTransitions++;
					cur = next;
				}
			}
			Assert.AreEqual(0, jitterTransitions);
			Assert.AreEqual(2.5f, cur);

			// Returning to 1.0x drops cleanly back to 1.0f
			Assert.AreEqual(1.0f, FuseTextRenderer.TextRenderer.QuantizeRenderScale(cur, 1.0f));
		}

		[Test]
		public extern(USE_HARFBUZZ) void ScaledTextRasterizesAtZoomedPixelSize()
		{
			var scaling = new Scaling();
			scaling.Factor = 1.0f;

			var text = new Text();
			text.Value = "Simplex FBM\nDomain Warp";
			text.FontSize = 12;
			text.LineSpacing = 4;
			text.TextAlignment = TextAlignment.Center;
			text.TextWrapping = TextWrapping.Wrap;

			var host = new Panel();
			host.Width = 180;
			host.Children.Add(scaling);
			host.Children.Add(text);

			using (var root = TestRootPanel.CreateWithChild(host, int2(400, 200)))
			{
				root.TestDraw();
				var renderer = text._textRenderer as FuseTextRenderer.TextRenderer;
				Assert.AreNotEqual(null, renderer);

				var baseLayoutSize = text.ActualSize;
				var baseBounds = renderer.GetRenderBounds();
				var basePixelSize = renderer.FontPixelSize;
				Assert.AreEqual(12, basePixelSize);
				Assert.AreEqual(1.0f, renderer.RenderScale);

				// Zoom to 2.5x: glyph rasterization scales up (>= 2x) while layout size stays unchanged
				scaling.Factor = 2.5f;
				root.TestDraw();

				Assert.AreEqual(baseLayoutSize, text.ActualSize);
				Assert.AreEqual(2.5f, renderer.RenderScale);
				Assert.IsTrue(renderer.FontPixelSize >= basePixelSize * 2);
				Assert.AreEqual(30, renderer.FontPixelSize);

				// Steady zoomed frames + GetRenderBounds must NOT ping-pong font or cache state
				var zoomedBounds = renderer.GetRenderBounds();
				Assert.IsTrue(Math.Abs(zoomedBounds.Size.X - baseBounds.Size.X) < baseBounds.Size.X * 0.25f);
				Assert.IsTrue(Math.Abs(zoomedBounds.Size.Y - baseBounds.Size.Y) < baseBounds.Size.Y * 0.25f);

				int rebuildsAfterZoom = renderer.FontRebuildCount;
				var stableCache = renderer.CacheStateToken;
				for (int i = 0; i < 5; ++i)
				{
					renderer.GetRenderBounds();
					root.TestDraw();
					Assert.AreEqual(rebuildsAfterZoom, renderer.FontRebuildCount);
					Assert.AreEqual(stableCache, renderer.CacheStateToken);
				}

				// Return to 1.0x: pixel size and render scale cleanly restore
				scaling.Factor = 1.0f;
				root.TestDraw();
				Assert.AreEqual(basePixelSize, renderer.FontPixelSize);
				Assert.AreEqual(1.0f, renderer.RenderScale);
				Assert.AreEqual(baseLayoutSize, text.ActualSize);
			}
		}

		[Test]
		public extern(USE_HARFBUZZ) void ScaledTextRespectsMaxFontPixelSizeCap()
		{
			var scaling = new Scaling();
			scaling.Factor = 3.0f;

			var text = new Text();
			text.Value = "Big";
			text.FontSize = 200;

			var host = new Panel();
			host.Children.Add(scaling);
			host.Children.Add(text);

			using (var root = TestRootPanel.CreateWithChild(host, int2(600, 400)))
			{
				root.TestDraw();
				var renderer = text._textRenderer as FuseTextRenderer.TextRenderer;
				Assert.AreNotEqual(null, renderer);
				// EffectivePixelsPerPoint must clamp to 400 / 200 = 2.0x so draw scale matches clamped 400px font
				Assert.AreEqual(400, renderer.FontPixelSize);
				Assert.AreEqual(2.0f, renderer.EffectivePixelsPerPoint / text.Viewport.PixelsPerPoint, 0.01f);
			}
		}

		[Test]
		public extern(USE_HARFBUZZ) void ScaledTextDoesNotSpuriouslyTruncateSmallFont()
		{
			var scaling = new Scaling();
			scaling.Factor = 1.0f;

			var fieldLabel = new Text();
			fieldLabel.Value = "Field";
			fieldLabel.FontSize = 9;
			fieldLabel.TextTruncation = TextTruncation.Standard;
			fieldLabel.TextAlignment = TextAlignment.Right;

			var sourceLabel = new Text();
			sourceLabel.Value = "Source";
			sourceLabel.FontSize = 9;
			sourceLabel.TextTruncation = TextTruncation.Standard;

			var clippedLabel = new Text();
			clippedLabel.Value = "Very Long Overflowing Title";
			clippedLabel.FontSize = 9;
			clippedLabel.Width = 24;
			clippedLabel.TextTruncation = TextTruncation.Standard;

			var stack = new StackPanel();
			stack.Alignment = Fuse.Elements.Alignment.TopLeft;
			stack.Children.Add(scaling);
			stack.Children.Add(fieldLabel);
			stack.Children.Add(sourceLabel);
			stack.Children.Add(clippedLabel);

			using (var root = TestRootPanel.CreateWithChild(stack, int2(400, 200)))
			{
				root.TestDraw();
				var fieldRenderer = fieldLabel._textRenderer as FuseTextRenderer.TextRenderer;
				var sourceRenderer = sourceLabel._textRenderer as FuseTextRenderer.TextRenderer;
				var clippedRenderer = clippedLabel._textRenderer as FuseTextRenderer.TextRenderer;
				Assert.AreNotEqual(null, fieldRenderer);
				Assert.AreNotEqual(null, sourceRenderer);
				Assert.AreNotEqual(null, clippedRenderer);
				Assert.IsFalse(fieldRenderer.IsTruncated);
				Assert.IsFalse(sourceRenderer.IsTruncated);
				Assert.IsTrue(clippedRenderer.IsTruncated);

				// Zoom to 2.5x: 9 * 2.5 = 22.5 -> rounds to 23px; draw density matches 23 / 9 exactly
				// and labels that fit at 1.0x must NOT spuriously truncate ("F..." / "So...")
				scaling.Factor = 2.5f;
				root.TestDraw();

				Assert.AreEqual(23, fieldRenderer.FontPixelSize);
				Assert.AreEqual(23.0f / 9.0f, fieldRenderer.EffectivePixelsPerPoint, 0.001f);
				Assert.IsFalse(fieldRenderer.IsTruncated);
				Assert.IsFalse(sourceRenderer.IsTruncated);

				// Constrained overflowing label must still truncate cleanly at 2.5x
				Assert.AreEqual(23, clippedRenderer.FontPixelSize);
				Assert.IsTrue(clippedRenderer.IsTruncated);
			}
		}
	}
}
