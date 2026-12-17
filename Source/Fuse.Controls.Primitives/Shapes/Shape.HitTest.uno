using Uno;
using Uno.Collections;

using Fuse.Drawing;

namespace Fuse.Controls
{
	public abstract partial class Shape
	{
		internal virtual bool HitTestsGeometry { get { return true; } }

		protected override void OnHitTestLocalVisual(HitTestContext htc)
		{
			base.OnHitTestLocalVisual(htc);

			if (!HitTestsGeometry || !HasFills || !IsPointInside(htc.LocalPoint))
				return;

			var segments = GetGeometrySegments();
			if (segments == null)
				return;

			if (GeometryHitTest.Contains(segments, htc.LocalPoint, ClipUsesEvenOdd))
				htc.Hit(this);
		}
	}
}
