using Uno;
using Uno.Collections;
using Uno.Testing;
using Uno.UX;

using Fuse.Controls;
using Fuse.Controls.Native;
using Fuse.Drawing;
using Fuse.Elements;

using FuseTest;

namespace Fuse.Effects.Test
{
	public class RecordingEffectTarget : INativeEffectTarget
	{
		public int Clears;
		public int Shadows;
		public float4 ShadowColor;
		public float2 ShadowOffset;
		public float ShadowRadius;
		public float BlurSigma;
		public FileSource MaskFile;
		public int MaskMode = -1;
		public float[] ColorMatrix;
		public int BlendMode = -1;
		public float[] ClipOutline;
		public float2 ClipSize;
		public bool ClipEvenOdd;
		public float[] HalftoneValues;
		public float BackdropRadius = -1;
		public bool BackdropCircle;
		public object BackdropBackground;

		public void ClearEffects() { Clears++; }

		public bool SetBackdropBlur(float radius, float4 cornerRadius, bool circle, object background)
		{
			BackdropRadius = radius;
			BackdropCircle = circle;
			BackdropBackground = background;
			return true;
		}

		public bool SetHalftone(float spacing, float intensity, float smoothness, float dotTint, float paperTint)
		{
			HalftoneValues = new float[] { spacing, intensity, smoothness, dotTint, paperTint };
			return true;
		}

		public bool SetColorMatrix(float[] matrix)
		{
			ColorMatrix = matrix;
			return true;
		}

		public bool SetClipPath(float[] outline, float width, float height, float pixelsPerPoint, bool evenOdd)
		{
			ClipOutline = outline;
			ClipSize = float2(width, height);
			ClipEvenOdd = evenOdd;
			return true;
		}

		public bool SetBlend(int mode)
		{
			BlendMode = mode;
			return true;
		}

		public bool SetMask(FileSource file, int mode)
		{
			MaskFile = file;
			MaskMode = mode;
			return true;
		}

		public float4 InnerShadowColor;
		public float[] InnerShadowOutline;
		public bool TextInnerShadow;
		public bool SetTextInnerShadow(float4 color, float2 offset, float radius)
		{
			TextInnerShadow = true;
			InnerShadowColor = color;
			return true;
		}
		public bool SetInnerShadow(float4 color, float2 offset, float radius, float4 cornerRadius, float[] outline)
		{
			InnerShadowColor = color;
			InnerShadowOutline = outline;
			return true;
		}

		public bool SetBlur(float sigma)
		{
			BlurSigma = sigma;
			return true;
		}

		public bool SetShadow(float4 color, float2 offset, float radius, float spread)
		{
			Shadows++;
			ShadowColor = color;
			ShadowOffset = offset;
			ShadowRadius = radius;
			return true;
		}
	}

	public class NativeEffectsRenderer : Panel, ITreeRenderer, INativeEffectsTreeRenderer
	{
		public override ITreeRenderer TreeRenderer
		{
			get { return this; }
		}

		public HashSet<Element> EffectsChangedElements = new HashSet<Element>();
		void INativeEffectsTreeRenderer.EffectsChanged(Element e)
		{
			EffectsChangedElements.Add(e);
		}

		void ITreeRenderer.RootingStarted(Element e) { }
		void ITreeRenderer.Rooted(Element e) { }
		void ITreeRenderer.Unrooted(Element e) { }
		void ITreeRenderer.BackgroundChanged(Element e, Brush background) { }
		void ITreeRenderer.TransformChanged(Element e) { }
		void ITreeRenderer.Placed(Element e) { }
		void ITreeRenderer.IsVisibleChanged(Element e, bool isVisible) { }
		void ITreeRenderer.IsEnabledChanged(Element e, bool isEnabled) { }
		void ITreeRenderer.OpacityChanged(Element e, float opacity) { }
		void ITreeRenderer.ClipToBoundsChanged(Element e, bool clipToBounds) { }
		void ITreeRenderer.ZOrderChanged(Element e, Visual[] zorder) { }
		void ITreeRenderer.HitTestModeChanged(Element e, bool enabled) { }
		void ITreeRenderer.RenderBoundsChanged(Element e) { }

		bool ITreeRenderer.Measure(Element e, LayoutParams lp, out float2 size)
		{
			size = float2(0);
			return false;
		}
	}

	public class NoNativeEffect : Effect
	{
		public NoNativeEffect() : base(EffectType.Composition) { }
		public override void Render(DrawContext dc) { }
	}

	public class NativeEffectsTest : TestBase
	{
		[Test]
		public void DropShadowIsApplied()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var shadow = new DropShadow();
			shadow.Size = 10;
			shadow.Distance = 4;
			shadow.Angle = 90;
			shadow.Color = float4(1, 0, 0, 0.5f);
			r.Children.Add(shadow);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Assert.IsTrue(host.EffectsChangedElements.Contains(r));

				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(1, target.Clears);
				Assert.AreEqual(1, target.Shadows);
				Assert.AreEqual(float4(1, 0, 0, 0.5f), target.ShadowColor);
				Assert.AreEqual(0, target.ShadowOffset.X, 1e-4f);
				Assert.AreEqual(4, target.ShadowOffset.Y, 1e-4f);
				Assert.AreEqual(10, target.ShadowRadius);

				host.EffectsChangedElements.Clear();
				shadow.Size = 20;
				Assert.IsTrue(host.EffectsChangedElements.Contains(r));
				r.ApplyNativeEffects(target);
				Assert.AreEqual(20, target.ShadowRadius);
			}
		}

		[Test]
		public void NoEffectsNoNotification()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Assert.IsFalse(host.EffectsChangedElements.Contains(r));

				var shadow = new DropShadow();
				shadow.Size = 4;
				r.Children.Add(shadow);
				Assert.IsTrue(host.EffectsChangedElements.Contains(r));

				host.EffectsChangedElements.Clear();
				r.Children.Remove(shadow);
				Assert.IsTrue(host.EffectsChangedElements.Contains(r));

				host.EffectsChangedElements.Clear();
				r.Opacity = 0.5f;
				Assert.IsFalse(host.EffectsChangedElements.Contains(r));
			}
		}

		[Test]
		public void RemovingEffectNotifies()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var shadow = new DropShadow();
			shadow.Size = 10;
			r.Children.Add(shadow);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				host.EffectsChangedElements.Clear();
				r.Children.Remove(shadow);
				Assert.IsTrue(host.EffectsChangedElements.Contains(r));

				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(1, target.Clears);
				Assert.AreEqual(0, target.Shadows);
			}
		}

		[Test]
		public void BlurIsApplied()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var blur = new Blur();
			blur.Radius = 7;
			r.Children.Add(blur);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(7, target.BlurSigma);
			}
		}

		[Test]
		public void MaskIsApplied()
		{
			var p = new global::UX.MaskRGBAWithWhite();
			var host = new NativeEffectsRenderer();
			host.Children.Add(p);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Assert.IsTrue(host.EffectsChangedElements.Contains(p));
				var target = new RecordingEffectTarget();
				p.ApplyNativeEffects(target);
				Assert.IsTrue(target.MaskFile != null);
				Assert.AreEqual(2, target.MaskMode);
			}
		}

		[Test]
		public void ClipPathSendsAFittedOutlineToTheNativeView()
		{
			var host = new NativeEffectsRenderer();
			var p = new Panel();
			p.Width = 200;
			p.Height = 100;
			var clip = new ClipPath();
			clip.Data = "M 0 0 L 10 0 L 10 10 L 0 10 Z";
			p.Children.Add(clip);
			host.Children.Add(p);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				p.ApplyNativeEffects(target);
				Assert.AreEqual(float2(200, 100), target.ClipSize);
				Assert.IsFalse(target.ClipEvenOdd);
				Assert.AreEqual(5 * 7, target.ClipOutline.Length);
				Assert.AreEqual(1, target.ClipOutline[7]);
				Assert.AreEqual(200, target.ClipOutline[8], 1e-3f);
				Assert.AreEqual(0, target.ClipOutline[9], 1e-3f);
				Assert.AreEqual(100, target.ClipOutline[3 * 7 + 2], 1e-3f);

				clip.Fit = ClipFit.None;
				clip.FillRule = FillRule.EvenOdd;
				p.ApplyNativeEffects(target);
				Assert.AreEqual(10, target.ClipOutline[8], 1e-3f);
				Assert.IsTrue(target.ClipEvenOdd);
			}
		}

		[Test]
		public void ClipPathCanClipToAShape()
		{
			var host = new NativeEffectsRenderer();
			var p = new Panel();
			p.Width = 200;
			p.Height = 100;
			var shape = new Rectangle();
			shape.Width = 50;
			shape.Height = 20;
			shape.Alignment = Alignment.TopLeft;
			shape.Margin = float4(10, 5, 0, 0);
			p.Children.Add(shape);
			var clip = new ClipPath();
			clip.Shape = shape;
			p.Children.Add(clip);
			host.Children.Add(p);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				p.ApplyNativeEffects(target);
				var minX = 1e9f;
				var maxX = -1e9f;
				var minY = 1e9f;
				var maxY = -1e9f;
				for (int i = 0; i + 6 < target.ClipOutline.Length; i += 7)
				{
					if (target.ClipOutline[i] == 3)
						continue;
					minX = Math.Min(minX, target.ClipOutline[i + 1]);
					maxX = Math.Max(maxX, target.ClipOutline[i + 1]);
					minY = Math.Min(minY, target.ClipOutline[i + 2]);
					maxY = Math.Max(maxY, target.ClipOutline[i + 2]);
				}
				Assert.AreEqual(10, minX, 1e-3f);
				Assert.AreEqual(60, maxX, 1e-3f);
				Assert.AreEqual(5, minY, 1e-3f);
				Assert.AreEqual(25, maxY, 1e-3f);

				shape.Width = 80;
				root.StepFrame();
				p.ApplyNativeEffects(target);
				maxX = -1e9f;
				for (int i = 0; i + 6 < target.ClipOutline.Length; i += 7)
					if (target.ClipOutline[i] != 3)
						maxX = Math.Max(maxX, target.ClipOutline[i + 1]);
				Assert.AreEqual(90, maxX, 1e-3f);
			}
		}

		[Test]
		public void BlendSendsItsModeToTheNativeView()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var blend = new Blend();
			r.Children.Add(blend);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual((int)BlendMode.Multiply, target.BlendMode);

				blend.Mode = BlendMode.Screen;
				r.ApplyNativeEffects(target);
				Assert.AreEqual((int)BlendMode.Screen, target.BlendMode);

				blend.Mode = BlendMode.Add;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(3, target.BlendMode);

				blend.Mode = BlendMode.Luminosity;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(16, target.BlendMode);
				Assert.AreEqual(4, (int)BlendMode.Overlay);
			}
		}

		[Test]
		public void DesaturateAndDuotoneMatrices()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var desaturate = new Desaturate();
			desaturate.Amount = 1;
			r.Children.Add(desaturate);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0.299f, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(0.587f, target.ColorMatrix[1], 1e-4f);
				Assert.AreEqual(0.114f, target.ColorMatrix[5 + 2], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[15 + 3]);

				desaturate.Amount = 0;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(1, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(0, target.ColorMatrix[1], 1e-4f);
			}

			var duotone = new Duotone();
			duotone.Light = float3(0, 1, 0);
			duotone.Shadow = float3(0, 0, 1);
			var m = NativeColorMatrix.Duotone(duotone.Shadow, duotone.Light, 1).ToArray();
			Assert.AreEqual(0, m[4], 1e-4f);
			Assert.AreEqual(0, m[9], 1e-4f);
			Assert.AreEqual(1, m[14], 1e-4f);
			Assert.AreEqual(0.299f * -1, m[10], 1e-4f);
		}

		[Test]
		public void ColorAdjustMatrix()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var adjust = new ColorAdjust();
			r.Children.Add(adjust);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				target.ColorMatrix = null;
				r.ApplyNativeEffects(target);
				Assert.IsTrue(target.ColorMatrix == null);

				adjust.Invert = 1;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(-1, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[4], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[15 + 3], 1e-4f);

				adjust.Invert = 0;
				adjust.Saturation = 0;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0.299f, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(0.587f, target.ColorMatrix[1], 1e-4f);

				adjust.Saturation = 1;
				adjust.Tint = float4(1, 0, 0, 1);
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[4], 1e-4f);
				Assert.AreEqual(0, target.ColorMatrix[9], 1e-4f);

				adjust.Tint = float4(0);
				adjust.Hue = 360;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(1, target.ColorMatrix[0], 1e-3f);
				Assert.AreEqual(0, target.ColorMatrix[1], 1e-3f);
			}
		}

		[Test]
		public void ColorTransformMatrix()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var transform = new ColorTransform();
			r.Children.Add(transform);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				target.ColorMatrix = null;
				r.ApplyNativeEffects(target);
				Assert.IsTrue(target.ColorMatrix == null);

				transform.Matrix = "0, 1, 0, 0, 0.1  1 0 0 0 0  0,0,1,0,0  0,0,0,0.5,0";
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[1], 1e-4f);
				Assert.AreEqual(0.1f, target.ColorMatrix[4], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[5], 1e-4f);
				Assert.AreEqual(0.5f, target.ColorMatrix[18], 1e-4f);

				transform.Amount = 0.5f;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0.5f, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(0.5f, target.ColorMatrix[1], 1e-4f);
				Assert.AreEqual(0.05f, target.ColorMatrix[4], 1e-4f);
				Assert.AreEqual(0.75f, target.ColorMatrix[18], 1e-4f);

				target.ColorMatrix = null;
				transform.Amount = 0;
				r.ApplyNativeEffects(target);
				Assert.IsTrue(target.ColorMatrix == null);
			}
		}

		[Test]
		public void ColorTransformPreset()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var transform = new ColorTransform();
			r.Children.Add(transform);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				target.ColorMatrix = null;
				transform.Preset = ColorPreset.Sepia;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0.393f, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[18], 1e-4f);

				transform.Preset = ColorPreset.Grayscale;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(target.ColorMatrix[0], target.ColorMatrix[5], 1e-4f);
				Assert.AreEqual(target.ColorMatrix[1], target.ColorMatrix[6], 1e-4f);

				transform.Preset = ColorPreset.Invert;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(-1, target.ColorMatrix[0], 1e-4f);
				Assert.AreEqual(1, target.ColorMatrix[4], 1e-4f);

				transform.Matrix = "1,0,0,0,0 0,1,0,0,0 0,0,1,0,0 0,0,0,1,0";
				Assert.AreEqual(ColorPreset.None, transform.Preset);

				target.ColorMatrix = null;
				transform.Matrix = null;
				r.ApplyNativeEffects(target);
				Assert.IsTrue(target.ColorMatrix == null);
			}
		}

		[Test]
		public void ShaderEffectActive()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var shader = new ShaderEffect();
			r.Children.Add(shader);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Assert.IsFalse(shader.Active);
				Assert.IsTrue(shader.ApplyNative(new RecordingEffectTarget()));

				shader.Fragment = "vec4 effect(vec2 uv) { return texture2D(uTexture, uv); }";
				Assert.IsTrue(shader.Active);
				Assert.IsFalse(shader.ApplyNative(new RecordingEffectTarget()));

				shader.Param = float4(1, 2, 3, 4);
				Assert.AreEqual(float4(1, 2, 3, 4), shader.Param);

				shader.Animated = true;
				shader.Animated = false;
				Assert.IsTrue(shader.Active);
			}
		}

		[Test]
		public void ShaderEffectUniforms()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var shader = new ShaderEffect();
			var amount = new ShaderFloat();
			amount.UniformName = "uAmount";
			var tint = new ShaderVector();
			tint.UniformName = "uTint";
			shader.Uniforms.Add(amount);
			shader.Uniforms.Add(tint);
			shader.Fragment = "uniform float uAmount; uniform vec4 uTint; vec4 effect(vec2 uv) { return uTint * uAmount; }";
			r.Children.Add(shader);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Assert.AreEqual(2, shader.Uniforms.Count);
				amount.Value = 0.5f;
				tint.Value = float4(1, 0, 0, 1);
				Assert.AreEqual(0.5f, amount.Value);
				Assert.AreEqual(float4(1, 0, 0, 1), tint.Value);
				Assert.AreEqual("uAmount", amount.UniformName);
			}
		}

		[Test]
		public void MaskWithoutFileExplainsNative()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			r.Children.Add(new Mask());
			host.Children.Add(r);

			using (var dg = new RecordDiagnosticGuard())
			using (var root = TestRootPanel.CreateWithChild(host))
			{
				dg.DequeueAll();
				r.ApplyNativeEffects(new RecordingEffectTarget());
				var d = dg.DequeueAll();
				Assert.AreEqual(1, d.Count);
				Assert.IsTrue(d[0].Message.Contains("bundled File"));
			}
		}

		[Test]
		public void ElevationLevel()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var elevation = new Elevation();
			r.Children.Add(elevation);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(0, target.Shadows);

				elevation.Level = 2;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(1, target.Shadows);
				var low = target.ShadowColor.W;
				var lowRadius = target.ShadowRadius;
				Assert.IsTrue(low > 0.1f);

				elevation.Level = 16;
				r.ApplyNativeEffects(target);
				Assert.IsTrue(target.ShadowColor.W > low);
				Assert.IsTrue(target.ShadowRadius > lowRadius);

				elevation.Level = 100;
				Assert.AreEqual(24.0f, elevation.Level, 1e-4f);

				var before = target.Shadows;
				elevation.Level = 0;
				r.ApplyNativeEffects(target);
				Assert.AreEqual(before, target.Shadows);
			}
		}

		[Test]
		public void InnerShadowIsApplied()
		{
			var host = new NativeEffectsRenderer();
			var c = new Circle();
			var shadow = new InnerShadow();
			shadow.Color = float4(1, 0, 0, 0.5f);
			c.Children.Add(shadow);
			var panel = new Panel();
			panel.Children.Add(new InnerShadow());
			host.Children.Add(c);
			host.Children.Add(panel);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				c.ApplyNativeEffects(target);
				Assert.AreEqual(0.5f, target.InnerShadowColor.W);
				Assert.IsTrue(target.InnerShadowOutline != null);
				Assert.AreEqual(0, target.InnerShadowOutline.Length % 7);
				Assert.AreEqual(0, target.InnerShadowOutline[0]);

				target = new RecordingEffectTarget();
				panel.ApplyNativeEffects(target);
				Assert.AreEqual(0.5f, target.InnerShadowColor.W);
				Assert.IsTrue(target.InnerShadowOutline == null);
			}
		}

		[Test]
		public void InnerShadowOnText()
		{
			var host = new NativeEffectsRenderer();
			var text = new Text();
			text.Value = "Inner";
			var shadow = new InnerShadow();
			shadow.Color = float4(0, 0, 0, 0.4f);
			text.Children.Add(shadow);
			host.Children.Add(text);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				text.ApplyNativeEffects(target);
				Assert.IsTrue(target.TextInnerShadow);
				Assert.AreEqual(0.4f, target.InnerShadowColor.W);
				Assert.IsTrue(target.InnerShadowOutline == null);
			}
		}

		[Test]
		public void InnerShadowOnImage()
		{
			var host = new NativeEffectsRenderer();
			var image = new Image();
			image.Width = 100;
			image.Height = 60;
			var shadow = new InnerShadow();
			shadow.Color = float4(0, 0, 0, 0.5f);
			image.Children.Add(shadow);
			host.Children.Add(image);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				image.ApplyNativeEffects(target);
				Assert.IsFalse(target.TextInnerShadow);
				Assert.AreEqual(0.5f, target.InnerShadowColor.W);
				Assert.IsTrue(target.InnerShadowOutline == null);
			}
		}

		[Test]
		public void HalftoneIsApplied()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var halftone = new Halftone();
			halftone.Spacing = 8;
			halftone.Intensity = 2;
			r.Children.Add(halftone);
			host.Children.Add(r);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				var target = new RecordingEffectTarget();
				r.ApplyNativeEffects(target);
				Assert.AreEqual(8, target.HalftoneValues[0]);
				Assert.AreEqual(2, target.HalftoneValues[1]);
			}
		}

		[Test]
		public void GlassUsesBackdropBlur()
		{
			var host = new NativeEffectsRenderer();
			var background = new Panel();
			var glassHost = new Rectangle();
			var glass = new Glass();
			glass.Radius = 6;
			glass.Background = background;
			glassHost.Children.Add(glass);
			host.Children.Add(glassHost);
			host.Children.Add(background);

			using (var root = TestRootPanel.CreateWithChild(host))
			{
				Rectangle underlay = null;
				for (var c = glassHost.FirstChild<Rectangle>(); c != null; c = c.NextSibling<Rectangle>())
					underlay = c;
				Assert.IsTrue(underlay != null);
				Assert.AreEqual(0, underlay.Color.W);

				var target = new RecordingEffectTarget();
				underlay.ApplyNativeEffects(target);
				Assert.AreEqual(6, target.BackdropRadius);
				Assert.IsFalse(target.BackdropCircle);
				Assert.IsTrue(target.BackdropBackground == background);
			}
		}

		[Test]
		public void UnsupportedEffectReports()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			r.Children.Add(new NoNativeEffect());
			host.Children.Add(r);

			using (var dg = new RecordDiagnosticGuard())
			using (var root = TestRootPanel.CreateWithChild(host))
			{
				dg.DequeueAll();
				r.ApplyNativeEffects(new RecordingEffectTarget());
				var d = dg.DequeueAll();
				Assert.AreEqual(1, d.Count);
				Assert.AreEqual(DiagnosticType.Unsupported, d[0].Type);
			}
		}

		[Test]
		public void ShaderEffectUnsupportedExplainsGraphicsView()
		{
			var host = new NativeEffectsRenderer();
			var r = new Rectangle();
			var shader = new ShaderEffect();
			shader.Fragment = "vec4 effect(vec2 uv) { return texture2D(uTexture, uv); }";
			r.Children.Add(shader);
			host.Children.Add(r);

			using (var dg = new RecordDiagnosticGuard())
			using (var root = TestRootPanel.CreateWithChild(host))
			{
				dg.DequeueAll();
				r.ApplyNativeEffects(new RecordingEffectTarget());
				var d = dg.DequeueAll();
				Assert.AreEqual(1, d.Count);
				Assert.AreEqual(DiagnosticType.Unsupported, d[0].Type);
				Assert.IsTrue(d[0].Message.Contains("GraphicsView"));
			}
		}
	}
}
