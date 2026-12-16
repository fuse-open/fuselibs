using Uno;
using Uno.UX;

namespace Fuse.Effects
{
	/** A named value handed to the shader of a @ShaderEffect. */
	public abstract class ShaderUniform : PropertyObject
	{
		static Selector _uniformNameName = "UniformName";

		string _uniformName;
		/** The name of the `uniform` declared in the shader. */
		public string UniformName
		{
			get { return _uniformName; }
			set
			{
				if (_uniformName != value)
				{
					_uniformName = value;
					OnPropertyChanged(_uniformNameName);
					RaiseChanged();
				}
			}
		}

		internal event Action Changed;

		internal void RaiseChanged()
		{
			if (Changed != null)
				Changed();
		}

		extern(OPENGL) internal abstract void Apply(OpenGL.GLProgramHandle program);
	}

	/** A `uniform float` for a @ShaderEffect. */
	public sealed class ShaderFloat : ShaderUniform
	{
		static Selector _valueName = "Value";

		float _value;
		/** The value of the uniform. It can be animated and bound. */
		public float Value
		{
			get { return _value; }
			set
			{
				if (_value != value)
				{
					_value = value;
					OnPropertyChanged(_valueName);
					RaiseChanged();
				}
			}
		}

		extern(OPENGL) internal override void Apply(OpenGL.GLProgramHandle program)
		{
			if (UniformName == null)
				return;
			var location = OpenGL.GL.GetUniformLocation(program, UniformName);
			if (location >= 0)
				OpenGL.GL.Uniform1(location, _value);
		}
	}

	/** A `uniform vec4` for a @ShaderEffect, such as a colour or a point. */
	public sealed class ShaderVector : ShaderUniform
	{
		static Selector _valueName = "Value";

		float4 _value;
		/** The value of the uniform. It can be a colour such as `#ff8800`. It can be animated and bound. */
		public float4 Value
		{
			get { return _value; }
			set
			{
				if (_value != value)
				{
					_value = value;
					OnPropertyChanged(_valueName);
					RaiseChanged();
				}
			}
		}

		extern(OPENGL) internal override void Apply(OpenGL.GLProgramHandle program)
		{
			if (UniformName == null)
				return;
			var location = OpenGL.GL.GetUniformLocation(program, UniformName);
			if (location >= 0)
				OpenGL.GL.Uniform4(location, _value);
		}
	}
}
