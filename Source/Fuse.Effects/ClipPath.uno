using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.UX;

using Fuse.Controls.Native;
using Fuse.Drawing;
using Fuse.Elements;

namespace Fuse.Effects
{
	/** How the path of a @ClipPath is fitted to the element. */
	public enum ClipFit
	{
		/** The bounds of the path are stretched to the size of the element. */
		Stretch,
		/** The coordinates of the path are points of the element, with `0,0` in its top-left corner. */
		None,
	}

	/** Something that can give the outline of a shape for a @ClipPath to clip to. */
	public interface IClipShape
	{
		/** The outline in the local coordinates of `ClipVisual`, or `null` if it has none. */
		IList<LineSegment> GetClipSegments();
		/** The element the outline belongs to, which gives its position and transform. */
		Visual ClipVisual { get; }
		/** Whether the outline has to be filled with the even-odd rule. */
		bool ClipEvenOdd { get; }
		void AddClipListener(Action changed);
		void RemoveClipListener(Action changed);
	}

	/**
		Clips an @Element and its children to a shape. What falls outside the shape is not drawn.

		The shape is given as SVG path data in `Data`, as for a @Path. By default the bounds of the path are stretched to the size of the element, so a circle stays a
		circle in an element of any size that is square, and an ellipse in one that is not.

		```xml
		<Image File="photo.jpg" Width="120" Height="120">
			<ClipPath Data="M 0 50 A 50 50 0 1 1 100 50 A 50 50 0 1 1 0 50 Z" />
		</Image>
		```

		Instead of `Data` the clip can be another shape, given by its name in `Shape`. It can be any @Shape, also a @BooleanShape, anywhere in the app: its outline is
		taken at its own position, size and transform, and the clip follows when they change. Hide the shape, for example with `Visibility="Hidden"`, if it should not be drawn itself.

		```xml
		<Panel Width="120" Height="120">
			<Rectangle Color="#3b82f6" />
			<Star ux:Name="clipStar" Width="120" Height="120" Visibility="Hidden" />
			<ClipPath Shape="clipStar" />
		</Panel>
		```

		With `Fit="None"` the coordinates are points of the element and the path keeps its size. The edges are smooth. `FillRule` decides which areas
		inside a path that crosses itself are kept.

		Touches are clipped too: the element can not be hit where it is clipped away. In native views the element needs to be a container such as a @Panel, @Image does not support it.
	*/
	public sealed class ClipPath : BasicEffect
	{
		public ClipPath() : base(EffectType.Composition)
		{
		}

		static Selector _shapeName = "Shape";
		[WeakReference]
		IClipShape _shape;

		/** A shape to clip to, instead of `Data`. */
		public IClipShape Shape
		{
			get { return _shape; }
			set
			{
				if (_shape != value)
				{
					Unsubscribe();
					_shape = value;
					Subscribe();
					Invalidate();
				}
			}
		}

		Action _shapeListener;
		bool _subscribed;

		void Subscribe()
		{
			if (_shape == null || Element == null || _subscribed)
				return;
			_subscribed = true;
			_shapeListener = OnShapeChanged;
			_shape.AddClipListener(_shapeListener);
		}

		void Unsubscribe()
		{
			if (!_subscribed)
				return;
			_subscribed = false;
			_shape.RemoveClipListener(_shapeListener);
			_shapeListener = null;
		}

		void OnShapeChanged()
		{
			_segments = null;
			Invalidate();
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			Subscribe();
		}

		static Selector _dataName = "Data";
		string _data;
		List<LineSegment> _segments;

		/** The shape to clip to, as SVG path data. */
		public string Data
		{
			get { return _data; }
			set
			{
				if (_data != value)
				{
					_data = value;
					_segments = null;
					Invalidate();
				}
			}
		}

		ClipFit _fit = ClipFit.Stretch;

		/** How the path is fitted to the element. The default is `Stretch`. */
		public ClipFit Fit
		{
			get { return _fit; }
			set
			{
				if (_fit != value)
				{
					_fit = value;
					Invalidate();
				}
			}
		}

		bool EvenOdd { get { return _fillRule == FillRule.EvenOdd || (_shape != null && _shape.ClipEvenOdd); } }

		FillRule _fillRule = FillRule.NonZero;

		/** Which areas inside the path are kept. The default is `NonZero`. */
		public FillRule FillRule
		{
			get { return _fillRule; }
			set
			{
				if (_fillRule != value)
				{
					_fillRule = value;
					Invalidate();
				}
			}
		}

		void Invalidate()
		{
			DisposeTexture();
			OnRenderingChanged();
		}

		public override bool UsesNativeShape { get { return true; } }
		public override bool NativeDependsOnSize { get { return true; } }

		public override VisualBounds ModifyRenderBounds( VisualBounds inBounds )
		{
			return VisualBounds.Rect(float2(0), Element.ActualSize);
		}

		List<LineSegment> Parse()
		{
			if (_segments == null)
			{
				_segments = new List<LineSegment>();
				if (_shape != null)
				{
					var outline = _shape.GetClipSegments();
					var visual = _shape.ClipVisual;
					if (outline != null && visual != null && Element != null)
					{
						var transform = Matrix.Mul(visual.WorldTransform, Element.WorldTransformInverse);
						var current = float2(0);
						var start = float2(0);
						var arcs = new List<LineSegment>();
						for (int i = 0; i < outline.Count; ++i)
						{
							var s = outline[i];
							if (s.Type == LineSegmentType.EllipticArc)
							{
								arcs.Clear();
								SurfaceUtil.EllipticArcToBezierCurve(current, s, arcs);
								current = s.To;
								for (int j = 0; j < arcs.Count; ++j)
									_segments.Add(Placed(arcs[j], transform));
								continue;
							}
							if (s.Type == LineSegmentType.Move)
								start = s.To;
							current = s.Type == LineSegmentType.Close ? start : s.To;
							_segments.Add(Placed(s, transform));
						}
					}
				}
				else if (!string.IsNullOrEmpty(_data))
				{
					LineParser.ParseSVGPath(_data, _segments);
				}
			}
			return _segments;
		}

		static LineSegment Placed(LineSegment s, float4x4 transform)
		{
			if (s.Type != LineSegmentType.Close)
			{
				s.To = Vector.Transform(float4(s.To, 0, 1), transform).XY;
				if (s.Type == LineSegmentType.BezierCurve)
				{
					s.A = Vector.Transform(float4(s.A, 0, 1), transform).XY;
					s.B = Vector.Transform(float4(s.B, 0, 1), transform).XY;
				}
			}
			return s;
		}

		List<LineSegment> Fitted(float2 size)
		{
			var segments = Parse();
			var curves = new List<LineSegment>();
			var current = float2(0);
			var start = float2(0);
			var arcs = new List<LineSegment>();
			for (int i = 0; i < segments.Count; ++i)
			{
				var s = segments[i];
				if (s.Type == LineSegmentType.EllipticArc)
				{
					arcs.Clear();
					SurfaceUtil.EllipticArcToBezierCurve(current, s, arcs);
					for (int j = 0; j < arcs.Count; ++j)
						curves.Add(arcs[j]);
					current = s.To;
					continue;
				}
				if (s.Type == LineSegmentType.Move)
					start = s.To;
				current = s.Type == LineSegmentType.Close ? start : s.To;
				curves.Add(s);
			}

			if (_fit == ClipFit.Stretch && _shape == null && curves.Count > 0)
			{
				var bounds = LineMetrics.GetBounds(curves);
				var span = bounds.Maximum - bounds.Minimum;
				var scale = float2(span.X > 0 ? size.X / span.X : 1, span.Y > 0 ? size.Y / span.Y : 1);
				for (int i = 0; i < curves.Count; ++i)
				{
					var s = curves[i];
					if (s.Type != LineSegmentType.Close)
					{
						s.To = (s.To - bounds.Minimum) * scale;
						s.A = (s.A - bounds.Minimum) * scale;
						s.B = (s.B - bounds.Minimum) * scale;
					}
					curves[i] = s;
				}
			}
			return curves;
		}

		float[] Encode(IList<LineSegment> curves)
		{
			var result = new float[curves.Count * 7];
			for (int i = 0; i < curves.Count; ++i)
			{
				var s = curves[i];
				var o = i * 7;
				result[o] = s.Type == LineSegmentType.Move ? 0 : s.Type == LineSegmentType.Straight ? 1 : s.Type == LineSegmentType.BezierCurve ? 2 : 3;
				if (s.Type != LineSegmentType.Close)
				{
					result[o + 1] = s.To.X;
					result[o + 2] = s.To.Y;
				}
				if (s.Type == LineSegmentType.BezierCurve)
				{
					result[o + 3] = s.A.X;
					result[o + 4] = s.A.Y;
					result[o + 5] = s.B.X;
					result[o + 6] = s.B.Y;
				}
			}
			return result;
		}

		public override bool ClipsHitTest(float2 localPoint)
		{
			var size = Element.ActualSize;
			if (size.X <= 0 || size.Y <= 0 || Parse().Count == 0)
				return false;
			return !GeometryHitTest.Contains(Fitted(size), localPoint, EvenOdd);
		}

		public override bool ApplyNative(INativeEffectTarget target)
		{
			var size = Element.ActualSize;
			if (Parse().Count == 0 || size.X <= 0 || size.Y <= 0)
				return true;
			return target.SetClipPath(Encode(Fitted(size)), size.X, size.Y, Element.Viewport.PixelsPerPoint, EvenOdd);
		}

		public override string NativeUnsupportedHint
		{
			get { return "ClipPath needs an element that is a container, such as a Panel"; }
		}

		texture2D _texture;
		float2 _textureSize;

		void DisposeTexture()
		{
			if (_texture != null)
			{
				_texture.Dispose();
				_texture = null;
			}
		}

		protected override void OnUnrooted()
		{
			Unsubscribe();
			DisposeTexture();
			base.OnUnrooted();
		}

		texture2D GetTexture()
		{
			var size = Element.ActualSize;
			if (size.X <= 0 || size.Y <= 0 || Parse().Count == 0)
				return null;

			if (_texture != null && _textureSize == size)
				return _texture;

			DisposeTexture();
			var scale = Math.Min(Element.Viewport.PixelsPerPoint, 4.0f);
			var width = Math.Clamp((int)Math.Ceil(size.X * scale), 1, 1024);
			var height = Math.Clamp((int)Math.Ceil(size.Y * scale), 1, 1024);
			var pixels = PathRasterizer.Rasterize(Fitted(size), size, width, height, EvenOdd);
			_texture = new texture2D(int2(width, height), Format.RGBA8888, false);
			_texture.Update(pixels);
			_textureSize = size;
			return _texture;
		}

		protected override void OnRender(DrawContext dc, Rect elementRect)
		{
			elementRect = Rect.Intersect( new Rect(float2(0), Element.ActualSize), elementRect );
			var texture = GetTexture();
			if (texture == null)
				return;

			var original = Element.CaptureRegion(dc, elementRect, float2(0));
			if (original == null)
				return;

			Drawer.Instance.Draw(dc, Element, elementRect, original.ColorBuffer, texture);
			FramebufferPool.Release(original);
		}

		class Drawer
		{
			static Drawer _instance;
			public static Drawer Instance
			{
				get { return _instance ?? (_instance = new Drawer()); }
			}

			public void Draw(DrawContext dc, Element element, Rect elementRect, texture2D originalTexture, texture2D texture)
			{
				var scale = elementRect.Size / element.ActualSize;
				var bias = (elementRect.LeftTop / elementRect.Size) * scale;
				draw Fuse.Drawing.Planar.Image
				{
					DrawContext: dc;
					Visual: element;
					Position: elementRect.Minimum;
					Invert: true;
					Size: elementRect.Size;
					Texture: originalTexture;

					float2 uv2: float2(TexCoord.X, 1 - TexCoord.Y) * scale + bias;
					float4 m: sample(texture, uv2, SamplerState.LinearClamp);
					PixelColor: TextureColor * m.W;

					apply PreMultipliedAlphaCompositing;
					DepthTestEnabled: false;
				};
			}
		}
	}

	static class PathRasterizer
	{
		const int SubRows = 4;

		public static byte[] Rasterize(IList<LineSegment> curves, float2 size, int width, int height, bool evenOdd)
		{
			var edges = new List<float4>();
			var current = float2(0);
			var start = float2(0);
			var toPixels = float2(width / size.X, height / size.Y);
			for (int i = 0; i < curves.Count; ++i)
			{
				var s = curves[i];
				switch (s.Type)
				{
					case LineSegmentType.Move:
						CloseEdge(edges, current, start);
						start = current = s.To * toPixels;
						break;
					case LineSegmentType.Straight:
						AddEdge(edges, current, s.To * toPixels);
						current = s.To * toPixels;
						break;
					case LineSegmentType.BezierCurve:
					{
						var a = s.A * toPixels;
						var b = s.B * toPixels;
						var to = s.To * toPixels;
						var previous = current;
						for (int k = 1; k <= 24; ++k)
						{
							var t = (float)k / 24;
							var u = 1 - t;
							var point = u * u * u * current + 3 * u * u * t * a + 3 * u * t * t * b + t * t * t * to;
							AddEdge(edges, previous, point);
							previous = point;
						}
						current = to;
						break;
					}
					case LineSegmentType.Close:
						CloseEdge(edges, current, start);
						current = start;
						break;
				}
			}
			CloseEdge(edges, current, start);

			var coverage = new float[width * height];
			var crossings = new List<float2>();
			for (int row = 0; row < height; ++row)
			{
				for (int sub = 0; sub < SubRows; ++sub)
				{
					var y = row + (sub + 0.5f) / SubRows;
					crossings.Clear();
					for (int e = 0; e < edges.Count; ++e)
					{
						var edge = edges[e];
						var y0 = edge.Y;
						var y1 = edge.W;
						if ((y0 <= y && y1 > y) || (y1 <= y && y0 > y))
						{
							var x = edge.X + (y - y0) / (y1 - y0) * (edge.Z - edge.X);
							crossings.Add(float2(x, y1 > y0 ? 1 : -1));
						}
					}
					Sort(crossings);

					var winding = 0;
					for (int c = 0; c < crossings.Count - 1; ++c)
					{
						winding += (int)crossings[c].Y;
						bool inside = evenOdd ? ((c + 1) % 2 == 1) : winding != 0;
						if (inside)
							AddSpan(coverage, row * width, width, crossings[c].X, crossings[c + 1].X);
					}
				}
			}

			var pixels = new byte[width * height * 4];
			for (int i = 0; i < coverage.Length; ++i)
			{
				var a = (byte)(Math.Clamp(coverage[i] / SubRows, 0.0f, 1.0f) * 255 + 0.5f);
				pixels[i * 4 + 0] = a;
				pixels[i * 4 + 1] = a;
				pixels[i * 4 + 2] = a;
				pixels[i * 4 + 3] = a;
			}
			return pixels;
		}

		static void AddEdge(List<float4> edges, float2 from, float2 to)
		{
			if (from.Y != to.Y)
				edges.Add(float4(from.X, from.Y, to.X, to.Y));
		}

		static void CloseEdge(List<float4> edges, float2 current, float2 start)
		{
			if (current != start)
				AddEdge(edges, current, start);
		}

		static void Sort(List<float2> list)
		{
			for (int i = 1; i < list.Count; ++i)
			{
				var item = list[i];
				int j = i - 1;
				while (j >= 0 && list[j].X > item.X)
				{
					list[j + 1] = list[j];
					--j;
				}
				list[j + 1] = item;
			}
		}

		static void AddSpan(float[] coverage, int offset, int width, float x0, float x1)
		{
			x0 = Math.Clamp(x0, 0.0f, (float)width);
			x1 = Math.Clamp(x1, 0.0f, (float)width);
			if (x1 <= x0)
				return;
			int first = (int)Math.Floor(x0);
			int last = Math.Min((int)Math.Floor(x1), width - 1);
			for (int x = first; x <= last; ++x)
			{
				var left = Math.Max(x0, (float)x);
				var right = Math.Min(x1, (float)(x + 1));
				if (right > left)
					coverage[offset + x] += right - left;
			}
		}
	}
}
