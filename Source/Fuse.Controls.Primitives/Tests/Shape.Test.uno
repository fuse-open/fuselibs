using Uno;
using Uno.Testing;

using Fuse.Controls;
using Fuse.Drawing;

using FuseTest;

namespace Fuse.Controls.Primitives.Test
{
	public class ShapeTest : TestBase
	{
		[Test]
		public void NullFill()
		{
			var s = new Rectangle();
			s.Fill = null;

			Assert.AreEqual(0, s.Fills.Count);
		}

		[Test]
		public void CornerSmoothingDefaultsToCircular()
		{
			var r = new Rectangle();
			Assert.AreEqual(0, r.CornerSmoothing);
			r.CornerSmoothing = 0.6f;
			Assert.AreEqual(0.6f, r.CornerSmoothing);
		}

		static float2 EllipseRadii(Rectangle r)
		{
			foreach (var s in r.GetOutlineSegments())
				if (s.Type == LineSegmentType.EllipticArc)
					return s.A;
			return float2(-1);
		}

		[Test]
		public void EllipticalCornersUseTheirOwnRadii()
		{
			var r = new Rectangle();
			r.Width = 200;
			r.Height = 100;
			r.CornerRadius = float4(40);
			r.CornerRadiusY = float4(20);
			using (var root = TestRootPanel.CreateWithChild(r))
			{
				Assert.AreEqual(float2(40, 20), EllipseRadii(r));
				var segments = r.GetOutlineSegments();
				Assert.AreEqual(float2(40, 0), segments[0].To);
			}
		}

		[Test]
		public void EllipticalRadiiAreLimitedToHalfTheSize()
		{
			var r = new Rectangle();
			r.Width = 100;
			r.Height = 40;
			r.CornerRadius = float4(80);
			r.CornerRadiusY = float4(60);
			using (var root = TestRootPanel.CreateWithChild(r))
				Assert.AreEqual(float2(50, 20), EllipseRadii(r));
		}

		[Test]
		public void RectangleGeometryIgnoresTheEffectOutline()
		{
			var r = new Rectangle();
			r.Width = 100;
			r.Height = 50;
			using (var root = TestRootPanel.CreateWithChild(r))
			{
				Assert.IsTrue(r.GetOutlineSegments() == null);
				var geometry = r.GetGeometrySegments();
				Assert.AreEqual(float2(0, 0), geometry[0].To);
				Assert.AreEqual(LineSegmentType.Close, geometry[geometry.Count - 1].Type);
			}
		}

		static PathText MakeText(string value, string data, PathTextAnchor anchor)
		{
			var t = new PathText();
			t.Data = data;
			t.Value = value;
			t.FontSize = 20;
			t.TextAnchor = anchor;
			t.FitMode = FitMode.GeometryMaximum;
			t.Width = 300;
			t.Height = 40;
			return t;
		}

		[Test]
		public extern(MOBILE) void PathTextPlacesLettersAlongThePath()
		{
			var t = MakeText("Hello", "M 0 0 L 300 0", PathTextAnchor.Start);
			using (var root = TestRootPanel.CreateWithChild(t))
			{
				var segments = t.GetOutlineSegments();
				Assert.IsTrue(segments.Count > 0);
				var bounds = LineMetrics.GetBounds(segments);
				var baseline = t.ActualSize.Y * 0.5f;
				Assert.IsTrue(bounds.Minimum.X >= -1);
				Assert.IsTrue(bounds.Maximum.X > 30 && bounds.Maximum.X < 120);
				Assert.IsTrue(bounds.Minimum.Y < baseline - 8);
				Assert.IsTrue(bounds.Maximum.Y < baseline + 8);
			}
		}

		[Test]
		public extern(MOBILE) void PathTextAnchorMovesTheText()
		{
			var start = MakeText("Hi", "M 0 0 L 300 0", PathTextAnchor.Start);
			var end = MakeText("Hi", "M 0 0 L 300 0", PathTextAnchor.End);
			using (var root = TestRootPanel.CreateWithChild(start))
			using (var root2 = TestRootPanel.CreateWithChild(end))
			{
				var a = LineMetrics.GetBounds(start.GetOutlineSegments());
				var b = LineMetrics.GetBounds(end.GetOutlineSegments());
				Assert.IsTrue(b.Minimum.X > a.Minimum.X + 200);
				Assert.IsTrue(b.Maximum.X <= 301);
			}
		}

		[Test]
		public void PathTextLeavesOutLettersBeyondThePath()
		{
			var t = MakeText("Hello world, this is long", "M 0 0 L 60 0", PathTextAnchor.Start);
			t.Width = 60;
			using (var root = TestRootPanel.CreateWithChild(t))
			{
				var bounds = LineMetrics.GetBounds(t.GetOutlineSegments());
				Assert.IsTrue(bounds.Maximum.X < 90);
			}
		}

		[Test]
		public void PathTextWithoutValueIsEmpty()
		{
			var t = MakeText("", "M 0 0 L 100 0", PathTextAnchor.Start);
			using (var root = TestRootPanel.CreateWithChild(t))
				Assert.AreEqual(0, t.GetOutlineSegments().Count);
		}

		[Test]
		public void BooleanShapeUsesASurface()
		{
			var shape = new BooleanShape();
			shape.Operation = ShapeOperation.Subtract;
			shape.Children.Add(new Rectangle());
			shape.Children.Add(new Circle());
			using (var root = TestRootPanel.CreateWithChild(shape))
			{
				Assert.IsTrue(shape.HasSurface);
				Assert.AreEqual(ShapeOperation.Subtract, shape.Operation);
			}
		}

		[Test]
		public void CircularCornersHaveNoOutline()
		{
			var r = new Rectangle();
			r.CornerRadius = float4(10);
			Assert.IsTrue(r.GetOutlineSegments() == null);
		}

		[Test]
		public void CornerRadiusYAfterRootingNeedsSurface()
		{
			var r = new Rectangle();
			using (var root = TestRootPanel.CreateWithChild(r))
			{
				Assert.IsFalse(r.HasSurface);
				r.CornerRadiusY = float4(10);
				Assert.IsTrue(r.HasSurface);
			}
		}

		[Test]
		public void SolidStrokeBecomesDashedAfterRooting()
		{
			var r = new Rectangle();
			r.StrokeWidth = 2;
			using (var root = TestRootPanel.CreateWithChild(r))
			{
				Assert.IsFalse(r.HasSurface);
				r.StrokeDashLength = 4;
				Assert.IsTrue(r.HasSurface);
			}
		}

		[Test]
		public void SquircleCornersAfterRootingNeedSurface()
		{
			var r = new Rectangle();
			using (var root = TestRootPanel.CreateWithChild(r))
			{
				Assert.IsFalse(r.HasSurface);
				r.CornerSmoothing = 0.6f;
				Assert.IsTrue(r.HasSurface);
			}
		}

		[Test]
		public void StrokeShorthandsReachTheStroke()
		{
			var r = new Rectangle();
			r.StrokeWidth = 2;
			r.StrokeDashLength = 5;
			r.StrokeDashOffset = 1;
			r.StrokeTrimStart = 0.25f;
			r.StrokeTrimEnd = 0.75f;

			var stroke = r.Strokes[0];
			Assert.AreEqual(5, stroke.DashLength);
			Assert.AreEqual(5, stroke.GapLength);
			Assert.AreEqual(1, stroke.DashOffset);
			Assert.AreEqual(0.25f, stroke.TrimStart);
			Assert.AreEqual(0.75f, stroke.TrimEnd);
			Assert.IsTrue(stroke.IsDashed && stroke.IsTrimmed);

			r.StrokeGapLength = 2;
			Assert.AreEqual(2, stroke.GapLength);
		}

		[Test]
		public void StrokeEdgeCombinations()
		{
			Assert.AreEqual(15, (int)StrokeEdges.All);
			Assert.AreEqual(StrokeEdges.Top | StrokeEdges.Bottom, StrokeEdges.TopAndBottom);
			Assert.AreEqual(StrokeEdges.Right | StrokeEdges.Bottom | StrokeEdges.Left, StrokeEdges.RightBottomAndLeft);

			var s = new Stroke();
			Assert.IsTrue(s.HasAllEdges);
			s.Edges = StrokeEdges.Bottom;
			Assert.IsFalse(s.HasAllEdges);
		}

		[Test]
		public void LineDefaultsToAHorizontalRule()
		{
			var l = new Line();
			Assert.AreEqual(float2(0, 0.5f), l.StartPoint);
			Assert.AreEqual(float2(1, 0.5f), l.EndPoint);
		}

		[Test]
		public void RingDefaults()
		{
			var r = new Ring();
			Assert.AreEqual(0.6f, r.InnerRadius);
			r.InnerRadius = 0;
			Assert.AreEqual(0, r.InnerRadius);
		}

		[Test]
		public void PointListsAreParsed()
		{
			using (var diagnostics = new RecordDiagnosticGuard())
			{
				var p = new Polygon();
				p.Points = "0,0 1,0; 0.5 1";
				Assert.AreEqual("0,0 1,0; 0.5 1", p.Points);

				var l = new Polyline();
				l.Points = "  0,1\n0.5,0 \t 1,1 ";
				Assert.AreEqual(0, diagnostics.DequeueAll().Count);
			}
		}

		[Test]
		public void BadPointListsReportAnError()
		{
			using (var diagnostics = new RecordDiagnosticGuard())
			{
				new Polygon().Points = "0,0 1,x 2";
				Assert.AreEqual(1, diagnostics.DequeueAll().Count);

				new Polyline().Points = "0,0 1,1 2";
				Assert.AreEqual(1, diagnostics.DequeueAll().Count);
			}
		}

		[Test]
		public void NullStoke()
		{
			var s = new Rectangle();
			s.Stroke = null;

			Assert.AreEqual(0, s.Strokes.Count);
		}

		[Test]
		public void LoadingResource()
		{
			var p = new UX.Shape.LoadingResource();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(1, TriggerProgress(p.WL));
				Assert.AreEqual(1, TriggerProgress(p.WB));

				p.LB.IsLoading = false;
				root.PumpDeferred();
				Assert.AreEqual(0, TriggerProgress(p.WL));
				Assert.AreEqual(0, TriggerProgress(p.WB));
			}
		}

		[Test]
		/* Assuming LoadingResource is working this is the quickest way to test that ImageFill
			reports loading as well */
		public void LoadingImageFill()
		{
			var p = new UX.Shape.LoadingImageFill();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				//the image source starts pending, which also triggers the IsLoading (should it?)
				Assert.AreEqual(1, TriggerProgress(p.WL));
				Assert.AreEqual(1, TriggerProgress(p.WB));

				p.LI.MarkLoading();
				root.PumpDeferred();
				Assert.AreEqual(1, TriggerProgress(p.WL));
				Assert.AreEqual(1, TriggerProgress(p.WB));

				p.LI.MarkReady();
				root.PumpDeferred();
				Assert.AreEqual(0, TriggerProgress(p.WL));
				Assert.AreEqual(0, TriggerProgress(p.WB));
			}
		}
	
		[Test]
		[extern(MSVC) Ignore("no surface backend")]
		public void HitTest()
		{
			var p = new UX.Shape.HitTest();
			using (var root = TestRootPanel.CreateWithChild(p,int2(300,200)))
			{
				Assert.AreEqual(p.tri, p.GetHitWindowPoint(float2(50,80)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(5,20)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(95,20)));

				Assert.AreEqual(null, p.GetHitWindowPoint(float2(150,80)));

				Assert.AreEqual(p.ring, p.GetHitWindowPoint(float2(200,0) + float2(50,10)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(200,0) + float2(50,50)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(200,0) + float2(3,3)));

				Assert.AreEqual(p.poly, p.GetHitWindowPoint(float2(0,100) + float2(50,70)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(0,100) + float2(5,10)));

				Assert.AreEqual(p.star, p.GetHitWindowPoint(float2(100,100) + float2(50,50)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(100,100) + float2(3,3)));

				Assert.AreEqual(p.curve, p.GetHitWindowPoint(float2(200,100) + float2(50,40)));
				Assert.AreEqual(null, p.GetHitWindowPoint(float2(200,100) + float2(50,90)));
			}
		}
	}

}
