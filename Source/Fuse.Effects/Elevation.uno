using Uno;
using Uno.UX;

namespace Fuse.Effects
{
	/** Raises an @Element above the surface behind it with a shadow, from a single level.
		@examples Docs/Elevation/Examples.md
		@remarks Docs/Elevation/Remarks.md
	*/
	public sealed class Elevation : DropShadow
	{
		public Elevation()
		{
			Size = 0;
			Distance = 0;
			Color = float4(0);
		}

		float _level;
		/** How high the element is raised, from `0` (no shadow) to `24`. Higher levels give a larger, softer and darker shadow that falls further down. */
		public float Level
		{
			get { return _level; }
			set
			{
				value = Math.Clamp(value, 0, 24);
				if (_level != value)
				{
					_level = value;
					Angle = 90;
					Size = value <= 0 ? 0.0f : 1 + value * 1.5f;
					Distance = value * 0.5f;
					Color = float4(0, 0, 0, value <= 0 ? 0.0f : 0.14f + value * 0.006f);
				}
			}
		}
	}
}
