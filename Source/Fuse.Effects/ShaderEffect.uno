using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.UX;
using OpenGL;
using Fuse.Controls.Native;
using Fuse.Input;
using Fuse.Internal;
using Fuse.Elements;

namespace Fuse.Effects
{
	/** Runs your own GLSL fragment shader over an @Element.
		@examples Docs/ShaderEffect/Examples.md
		@remarks Docs/ShaderEffect/Remarks.md
	*/
	public sealed class ShaderEffect : BasicEffect, IImageContainerOwner
	{
		readonly ImageContainer _container;

		public ShaderEffect() : base(EffectType.Composition)
		{
			_container = new ImageContainer(this);
			_container.StretchMode = StretchMode.Fill;
		}

		void IImageContainerOwner.OnSourceChanged() { OnRenderingChanged(); }
		void IImageContainerOwner.OnParamChanged() { OnRenderingChanged(); }
		void IImageContainerOwner.OnSizingChanged() { OnRenderingChanged(); }

		/** An image the shader can read as `uTexture1`, loaded from a bundled file. */
		[UXContent]
		public FileSource File
		{
			get { return _container.File; }
			set { _container.File = value; }
		}

		/** The address of an image the shader can read as `uTexture1`. */
		public string Url
		{
			get { return _container.Url; }
			set { _container.Url = value; }
		}

		readonly RootableList<ShaderUniform> _uniforms = new RootableList<ShaderUniform>();
		/** Named values for the shader, each one a @ShaderFloat or a @ShaderVector. */
		[UXContent]
		public IList<ShaderUniform> Uniforms { get { return _uniforms; } }

		void OnUniformAdded(ShaderUniform uniform)
		{
			uniform.Changed += OnUniformChanged;
			OnRenderingChanged();
		}

		void OnUniformRemoved(ShaderUniform uniform)
		{
			uniform.Changed -= OnUniformChanged;
			OnRenderingChanged();
		}

		void OnUniformChanged()
		{
			OnRenderingChanged();
		}

		string _fragment;
		/** The body of a GLSL ES 1.00 fragment shader, with `precision`, `uTexture`, `uSize`, `uTime`, `uParam` and `vUV` already declared. It must define `vec4 effect(vec2 uv)` and return a premultiplied colour. */
		[UXContent, UXVerbatim]
		public string Fragment
		{
			get { return _fragment; }
			set
			{
				if (_fragment != value)
				{
					_fragment = value;
					_programDirty = true;
					_failed = false;
					UpdatePointerSubscription();
					OnRenderingChanged();
				}
			}
		}

		float4 _param;
		/** Four numbers handed to the shader as `uParam`. They can be animated and bound like any other property. */
		public float4 Param
		{
			get { return _param; }
			set
			{
				if (_param != value)
				{
					_param = value;
					OnRenderingChanged();
				}
			}
		}

		bool _animated;
		/** When true the effect is redrawn on every frame so `uTime` keeps moving. Leave it off for shaders that only depend on the element and `Param`. */
		public bool Animated
		{
			get { return _animated; }
			set
			{
				if (_animated != value)
				{
					_animated = value;
					UpdateSubscription();
					OnRenderingChanged();
				}
			}
		}

		public override bool Active
		{
			get { return !_failed && !string.IsNullOrEmpty(_fragment); }
		}

		public override string NativeUnsupportedHint
		{
			get { return "Put the element inside a <GraphicsView> to use ShaderEffect"; }
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			return !Active;
		}

		bool _subscribed;
		double _startTime;

		void UpdateSubscription()
		{
			var want = _animated && Element != null;
			if (want == _subscribed)
				return;
			_subscribed = want;
			if (want)
			{
				_startTime = Fuse.Time.FrameTime;
				UpdateManager.AddAction(OnUpdate);
			}
			else
				UpdateManager.RemoveAction(OnUpdate);
		}

		void OnUpdate()
		{
			OnRenderingChanged();
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			_container.IsRooted = true;
			_uniforms.RootSubscribe(OnUniformAdded, OnUniformRemoved);
			UpdateSubscription();
			UpdatePointerSubscription();
		}

		bool _pointerSubscribed;
		bool _pointerDown;
		float2 _pointerLocal;

		void UpdatePointerSubscription()
		{
			var want = Element != null && _fragment != null && _fragment.Contains("uPointer");
			if (want == _pointerSubscribed)
				return;
			_pointerSubscribed = want;
			if (want)
			{
				Pointer.Pressed.AddHandler(Element, OnPointerPressed);
				Pointer.Moved.AddHandler(Element, OnPointerMoved);
				Pointer.Released.AddHandler(Element, OnPointerReleased);
			}
			else
			{
				_pointerDown = false;
				Pointer.Pressed.RemoveHandler(Element, OnPointerPressed);
				Pointer.Moved.RemoveHandler(Element, OnPointerMoved);
				Pointer.Released.RemoveHandler(Element, OnPointerReleased);
			}
		}

		void OnPointerPressed(object sender, PointerPressedArgs args)
		{
			_pointerDown = true;
			_pointerLocal = Element.WindowToLocal(args.WindowPoint);
			OnRenderingChanged();
		}

		void OnPointerMoved(object sender, PointerMovedArgs args)
		{
			_pointerLocal = Element.WindowToLocal(args.WindowPoint);
			OnRenderingChanged();
		}

		void OnPointerReleased(object sender, PointerReleasedArgs args)
		{
			_pointerDown = false;
			_pointerLocal = Element.WindowToLocal(args.WindowPoint);
			OnRenderingChanged();
		}

		protected override void OnUnrooted()
		{
			UpdatePointerSubscriptionOff();
			_uniforms.RootUnsubscribe();
			_container.IsRooted = false;
			if (_subscribed)
			{
				_subscribed = false;
				UpdateManager.RemoveAction(OnUpdate);
			}
			DisposeGraphics();
			base.OnUnrooted();
		}

		void UpdatePointerSubscriptionOff()
		{
			if (!_pointerSubscribed)
				return;
			_pointerSubscribed = false;
			_pointerDown = false;
			Pointer.Pressed.RemoveHandler(Element, OnPointerPressed);
			Pointer.Moved.RemoveHandler(Element, OnPointerMoved);
			Pointer.Released.RemoveHandler(Element, OnPointerReleased);
		}

		bool _programDirty = true;
		bool _failed;

		extern(OPENGL) GLProgramHandle _program;
		bool _hasProgram;
		extern(OPENGL) VertexBuffer _quad;

		void DisposeGraphics()
		{
			if defined(OPENGL)
			{
				if (_hasProgram)
				{
					GL.DeleteProgram(_program);
					_hasProgram = false;
				}
				if (_quad != null)
				{
					((IDisposable)_quad).Dispose();
					_quad = null;
				}
			}
			_programDirty = true;
		}

		const string VertexSource =
			"attribute vec2 aPos;\n" +
			"uniform mat4 uLocalToClip;\n" +
			"uniform vec2 uOrigin;\n" +
			"uniform vec2 uVertexSize;\n" +
			"varying vec2 vUV;\n" +
			"void main() {\n" +
			"  vUV = vec2(aPos.x, 1.0 - aPos.y);\n" +
			"  gl_Position = uLocalToClip * vec4(uOrigin + aPos * uVertexSize, 0.0, 1.0);\n" +
			"}\n";

		const string FragmentPrefix =
			"precision mediump float;\n" +
			"uniform sampler2D uTexture;\n" +
			"uniform vec2 uSize;\n" +
			"uniform float uTime;\n" +
			"uniform vec4 uParam;\n" +
			"uniform sampler2D uTexture1;\n" +
			"uniform vec3 uPointer;\n" +
			"varying vec2 vUV;\n" +
			"vec4 sampleImage(vec2 uv) { return texture2D(uTexture1, vec2(uv.x, 1.0 - uv.y)); }\n";

		const string FragmentSuffix =
			"\nvoid main() { gl_FragColor = effect(vUV); }\n";

		extern(OPENGL) bool TryBuild(out GLProgramHandle program)
		{
			program = GLProgramHandle.Zero;
			var vs = Compile(GLShaderType.VertexShader, VertexSource);
			if (vs == GLShaderHandle.Zero)
				return false;
			var fs = Compile(GLShaderType.FragmentShader, FragmentPrefix + _fragment + FragmentSuffix);
			if (fs == GLShaderHandle.Zero)
			{
				GL.DeleteShader(vs);
				return false;
			}

			var p = GL.CreateProgram();
			GL.AttachShader(p, vs);
			GL.AttachShader(p, fs);
			GL.LinkProgram(p);
			GL.DeleteShader(vs);
			GL.DeleteShader(fs);
			if (GL.GetProgramParameter(p, GLProgramParameter.LinkStatus) == 0)
			{
				Fuse.Diagnostics.UserError("ShaderEffect does not link: " + GL.GetProgramInfoLog(p), this);
				GL.DeleteProgram(p);
				return false;
			}
			program = p;
			return true;
		}

		extern(OPENGL) GLShaderHandle Compile(GLShaderType type, string source)
		{
			var shader = GL.CreateShader(type);
			GL.ShaderSource(shader, source);
			GL.CompileShader(shader);
			if (GL.GetShaderParameter(shader, GLShaderParameter.CompileStatus) == 0)
			{
				Fuse.Diagnostics.UserError("ShaderEffect.Fragment does not compile: " + GL.GetShaderInfoLog(shader), this);
				GL.DeleteShader(shader);
				return GLShaderHandle.Zero;
			}
			return shader;
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			if defined(OPENGL)
			{
				if (!Active)
					return;

				if (_programDirty)
				{
					if (_hasProgram)
					{
						GL.DeleteProgram(_program);
						_hasProgram = false;
					}
					_programDirty = false;
					_hasProgram = TryBuild(out _program);
				}

				if (!_hasProgram)
				{
					_failed = true;
					UpdateManager.PerformNextFrame(OnRenderingChanged);
					return;
				}

				var original = Element.CaptureRegion(dc, elementRect, int2(0));
				if (original == null)
					return;

				if (_quad == null)
				{
					_quad = new VertexBuffer(new float2[] { float2(0, 0), float2(1, 0), float2(1, 1), float2(1, 1), float2(0, 1), float2(0, 0) }, BufferUsage.Immutable);
				}

				var handle = _program;
				GL.UseProgram(handle);

				GL.Enable(GLEnableCap.Blend);
				GL.BlendFunc(GLBlendingFactor.One, GLBlendingFactor.OneMinusSrcAlpha);
				GL.Disable(GLEnableCap.DepthTest);
				GL.Disable(GLEnableCap.CullFace);

				var pos = GL.GetAttribLocation(handle, "aPos");
				GL.EnableVertexAttribArray(pos);
				GL.BindBuffer(GLBufferTarget.ArrayBuffer, _quad.GLBufferHandle);
				GL.VertexAttribPointer(pos, 2, GLDataType.Float, false, sizeof(float2), 0);
				GL.BindBuffer(GLBufferTarget.ArrayBuffer, GLBufferHandle.Zero);

				GL.UniformMatrix4(GL.GetUniformLocation(handle, "uLocalToClip"), false, dc.GetLocalToClipTransform(Element));
				GL.Uniform2(GL.GetUniformLocation(handle, "uOrigin"), elementRect.Minimum);
				GL.Uniform2(GL.GetUniformLocation(handle, "uVertexSize"), elementRect.Size);
				GL.Uniform2(GL.GetUniformLocation(handle, "uSize"), elementRect.Size);
				GL.Uniform1(GL.GetUniformLocation(handle, "uTime"), (float)(Fuse.Time.FrameTime - _startTime));
				GL.Uniform4(GL.GetUniformLocation(handle, "uParam"), _param);

				GL.ActiveTexture(GLTextureUnit.Texture0);
				GL.BindTexture(GLTextureTarget.Texture2D, original.ColorBuffer.GLTextureHandle);
				GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.MinFilter, GLTextureParameterValue.Linear);
				GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.MagFilter, GLTextureParameterValue.Linear);
				GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.WrapS, GLTextureParameterValue.ClampToEdge);
				GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.WrapT, GLTextureParameterValue.ClampToEdge);
				GL.Uniform1(GL.GetUniformLocation(handle, "uTexture"), 0);

				var pointer = (_pointerLocal - elementRect.Minimum) / elementRect.Size;
				GL.Uniform3(GL.GetUniformLocation(handle, "uPointer"), float3(pointer.X, 1.0f - pointer.Y, _pointerDown ? 1.0f : 0.0f));

				var extra = _container.GetTexture();
				if (extra != null)
				{
					GL.ActiveTexture(GLTextureUnit.Texture1);
					GL.BindTexture(GLTextureTarget.Texture2D, extra.GLTextureHandle);
					GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.MinFilter, GLTextureParameterValue.Linear);
					GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.MagFilter, GLTextureParameterValue.Linear);
					GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.WrapS, GLTextureParameterValue.ClampToEdge);
					GL.TexParameter(GLTextureTarget.Texture2D, GLTextureParameterName.WrapT, GLTextureParameterValue.ClampToEdge);
					GL.Uniform1(GL.GetUniformLocation(handle, "uTexture1"), 1);
					GL.ActiveTexture(GLTextureUnit.Texture0);
				}

				for (int i = 0; i < _uniforms.Count; i++)
					_uniforms[i].Apply(handle);

				GL.DrawArrays(GLPrimitiveType.Triangles, 0, 6);

				GL.DisableVertexAttribArray(pos);
				GL.BindTexture(GLTextureTarget.Texture2D, GLTextureHandle.Zero);
				if (extra != null)
				{
					GL.ActiveTexture(GLTextureUnit.Texture1);
					GL.BindTexture(GLTextureTarget.Texture2D, GLTextureHandle.Zero);
					GL.ActiveTexture(GLTextureUnit.Texture0);
				}

				FramebufferPool.Release(original);
			}
		}
	}
}
