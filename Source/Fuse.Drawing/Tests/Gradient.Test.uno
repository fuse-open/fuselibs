using Uno;
using Uno.Testing;

using FuseTest;

namespace Fuse.Drawing.Test
{
	public class GradientTest : TestBase
	{
		[Test]
		public void RadialDefaults()
		{
			var g = new RadialGradient();
			Assert.AreEqual(float2(0.5f), g.CenterPoint);
			Assert.AreEqual(0, g.StartRadius);
			Assert.AreEqual(0.5f, g.EndRadius);
		}

		[Test]
		public void RadialGeometryUsesShorterSide()
		{
			var g = new RadialGradient();
			g.CenterPoint = float2(0.25f, 0.5f);
			g.StartRadius = 0.1f;
			g.EndRadius = 0.5f;

			var size = float2(200, 100);
			Assert.AreEqual(float2(50, 50), g.GetEffectiveCenter(size));
			Assert.AreEqual(10, g.GetEffectiveStartRadius(size), 1e-4f);
			Assert.AreEqual(50, g.GetEffectiveEndRadius(size), 1e-4f);
		}

		[Test]
		public void RadialFocalPointDefaultsToTheCenter()
		{
			var g = new RadialGradient();
			g.CenterPoint = float2(0.4f, 0.6f);
			Assert.IsFalse(g.HasFocalPoint);
			Assert.AreEqual(g.CenterPoint, g.FocalPoint);
			AssertNear(float4(80, 120, 0, 0), float4(g.GetEffectiveFocus(float2(200)), 0, 0));
			g.FocalPoint = float2(0.4f, 0.6f);
			Assert.IsFalse(g.HasFocalPoint);
		}

		[Test]
		public void RadialFocalPointMovesTheFocus()
		{
			var g = new RadialGradient();
			g.FocalPoint = float2(0.4f, 0.5f);
			Assert.IsTrue(g.HasFocalPoint);
			AssertNear(float4(80, 100, 0, 0), float4(g.GetEffectiveFocus(float2(200)), 0, 0));
		}

		[Test]
		public void RadialFocalPointStaysInsideTheOuterCircle()
		{
			var g = new RadialGradient();
			g.FocalPoint = float2(5, 0.5f);
			var size = float2(200);
			var focus = g.GetEffectiveFocus(size);
			var distance = Vector.Length(focus - g.GetEffectiveCenter(size));
			Assert.IsTrue(distance < g.GetEffectiveEndRadius(size));
			Assert.IsTrue(distance > g.GetEffectiveEndRadius(size) * 0.9f);
		}

		[Test]
		public void RadialEndRadiusNeverBeforeStart()
		{
			var g = new RadialGradient();
			g.StartRadius = 0.4f;
			g.EndRadius = 0.2f;
			Assert.IsTrue(g.GetEffectiveEndRadius(float2(100)) > g.GetEffectiveStartRadius(float2(100)));
		}

		[Test]
		public void AngularAngleUnits()
		{
			var g = new AngularGradient();
			Assert.AreEqual(0, g.StartAngle);
			g.StartAngleDegrees = 90;
			Assert.AreEqual(Math.PIf / 2, g.StartAngle, 1e-5f);
			g.StartAngle = Math.PIf;
			Assert.AreEqual(180, g.StartAngleDegrees, 1e-3f);
			Assert.AreEqual(float2(30, 20), new AngularGradient{ CenterPoint = float2(0.3f, 0.2f) }.GetEffectiveCenter(float2(100)));
		}

		[Test]
		public void StopsAreShared()
		{
			var radial = new RadialGradient(new GradientStop(float4(1), 0), new GradientStop(float4(0), 1));
			var angular = new AngularGradient(new GradientStop(float4(1), 0), new GradientStop(float4(0), 1));
			var linear = new LinearGradient(new GradientStop(float4(1), 0), new GradientStop(float4(0), 1));
			Assert.AreEqual(2, radial.SortedStops.Length);
			Assert.AreEqual(2, angular.SortedStops.Length);
			Assert.AreEqual(2, linear.SortedStops.Length);
			Assert.IsTrue(radial is GradientBrush && angular is GradientBrush && linear is GradientBrush);
		}

		static MeshGradient TwoByTwo()
		{
			return new MeshGradient(2,
				new MeshPoint(float4(1, 0, 0, 1)), new MeshPoint(float4(0, 1, 0, 1)),
				new MeshPoint(float4(0, 0, 1, 1)), new MeshPoint(float4(1, 1, 1, 1)));
		}

		[Test]
		public void MeshValidity()
		{
			var g = new MeshGradient();
			Assert.AreEqual(3, g.Columns);
			Assert.IsFalse(g.IsValid);

			Assert.IsTrue(TwoByTwo().IsValid);
			Assert.AreEqual(2, TwoByTwo().Rows);

			var ragged = new MeshGradient(2, new MeshPoint(), new MeshPoint(), new MeshPoint());
			Assert.IsFalse(ragged.IsValid);

			var oneRow = new MeshGradient(3, new MeshPoint(), new MeshPoint(), new MeshPoint());
			Assert.IsFalse(oneRow.IsValid);
		}

		[Test]
		public void MeshCornersHaveTheColorsOfTheirPoints()
		{
			var colors = TwoByTwo().BakeColors();
			var n = MeshGradient.BakedSize;
			Assert.AreEqual(n * n, colors.Length);
			AssertNear(float4(1, 0, 0, 1), colors[0]);
			AssertNear(float4(0, 1, 0, 1), colors[n - 1]);
			AssertNear(float4(0, 0, 1, 1), colors[(n - 1) * n]);
			AssertNear(float4(1, 1, 1, 1), colors[n * n - 1]);
		}

		[Test]
		public void MeshBlendsBetweenItsPoints()
		{
			var colors = TwoByTwo().BakeColors();
			var n = MeshGradient.BakedSize;
			var middle = colors[(n / 2) * n + n / 2];
			Assert.IsTrue(middle.X > 0.3f && middle.X < 0.7f);
			Assert.IsTrue(middle.Y > 0.3f && middle.Y < 0.7f);
			Assert.IsTrue(middle.Z > 0.3f && middle.Z < 0.7f);
			Assert.AreEqual(1, middle.W, 1e-4f);
		}

		static MeshGradient RedCentre(out MeshPoint centre)
		{
			var b = float4(0, 0, 1, 1);
			centre = new MeshPoint(float4(1, 0, 0, 1));
			return new MeshGradient(3,
				new MeshPoint(b), new MeshPoint(b), new MeshPoint(b),
				new MeshPoint(b), centre, new MeshPoint(b),
				new MeshPoint(b), new MeshPoint(b), new MeshPoint(b));
		}

		[Test]
		public void MeshWithoutOffsetsIsUnchanged()
		{
			MeshPoint centre;
			var g = RedCentre(out centre);
			var n = MeshGradient.BakedSize;
			var before = g.BakeColors();
			centre.X = 0.2f;
			centre.X = 0;
			var after = g.BakeColors();
			for (int i = 0; i < before.Length; ++i)
				AssertNear(before[i], after[i]);
		}

		[Test]
		public void MovingAMeshPointMovesItsColor()
		{
			MeshPoint centre;
			var g = RedCentre(out centre);
			var n = MeshGradient.BakedSize;
			var at = (n / 2) * n + (n * 3 / 4);
			var home = g.BakeColors()[at].X;
			centre.X = 0.25f;
			var moved = g.BakeColors();
			Assert.IsTrue(moved[at].X > home + 0.2f);
			Assert.IsTrue(moved[(n / 2) * n + n / 4].X < g.BakeColors()[(n / 2) * n + n / 4].X + 1e-4f);
			Assert.AreEqual(1, moved[at].W, 1e-4f);
		}

		[Test]
		public void MovingAMeshPointNeverLeavesHoles()
		{
			MeshPoint centre;
			var g = RedCentre(out centre);
			centre.X = 0.4f;
			centre.Y = -0.4f;
			var colors = g.BakeColors();
			for (int i = 0; i < colors.Length; ++i)
				Assert.AreEqual(1, colors[i].W, 1e-4f);
		}

		static Pattern MakePattern(PatternKind kind)
		{
			var p = new Pattern();
			p.Kind = kind;
			p.Color = float4(1, 0, 0, 1);
			p.BackgroundColor = float4(0, 0, 1, 1);
			p.CellSize = 10;
			return p;
		}

		[Test]
		public void PatternThicknessDefaultsToAPartOfTheCell()
		{
			var p = MakePattern(PatternKind.Stripes);
			Assert.AreEqual(2.5f, p.Thickness, 1e-4f);
			p.Kind = PatternKind.Dots;
			Assert.AreEqual(5, p.Thickness, 1e-4f);
			p.Thickness = 3;
			Assert.AreEqual(3, p.Thickness, 1e-4f);
		}

		[Test]
		public void PatternPeriodIsTwoCellsForCheckers()
		{
			Assert.AreEqual(10, MakePattern(PatternKind.Stripes).Period, 1e-4f);
			Assert.AreEqual(20, MakePattern(PatternKind.Checkers).Period, 1e-4f);
		}

		[Test]
		public void PatternCoverageFollowsTheKind()
		{
			var stripes = MakePattern(PatternKind.Stripes);
			Assert.AreEqual(1, stripes.Coverage(0.1f, 0.7f));
			Assert.AreEqual(0, stripes.Coverage(0.5f, 0.7f));
			Assert.AreEqual(1, stripes.Coverage(3.1f, 0.0f));

			var grid = MakePattern(PatternKind.Grid);
			Assert.AreEqual(1, grid.Coverage(0.5f, 0.1f));
			Assert.AreEqual(0, grid.Coverage(0.5f, 0.5f));

			var dots = MakePattern(PatternKind.Dots);
			Assert.AreEqual(1, dots.Coverage(0.5f, 0.5f));
			Assert.AreEqual(0, dots.Coverage(0.05f, 0.05f));

			var checkers = MakePattern(PatternKind.Checkers);
			Assert.AreEqual(0, checkers.Coverage(0.5f, 0.5f));
			Assert.AreEqual(1, checkers.Coverage(1.5f, 0.5f));
			Assert.AreEqual(0, checkers.Coverage(1.5f, 1.5f));
		}

		[Test]
		public void PatternPeriodIsTwoCellsForBricks()
		{
			Assert.AreEqual(20, MakePattern(PatternKind.Bricks).Period, 1e-4f);
			Assert.AreEqual(10, MakePattern(PatternKind.Waves).Period, 1e-4f);
			Assert.AreEqual(10, MakePattern(PatternKind.Custom).Period, 1e-4f);
		}

		[Test]
		public void PatternMoreKindsCoverage()
		{
			var crosses = MakePattern(PatternKind.Crosses);
			Assert.AreEqual(1, crosses.Coverage(0.5f, 0.5f));
			Assert.AreEqual(1, crosses.Coverage(0.5f, 0.2f));
			Assert.AreEqual(0, crosses.Coverage(0.05f, 0.05f));
			Assert.AreEqual(0, crosses.Coverage(0.5f, 0.05f));

			var waves = MakePattern(PatternKind.Waves);
			Assert.AreEqual(1, waves.Coverage(0.25f, 0.75f));
			Assert.AreEqual(0, waves.Coverage(0.25f, 0.2f));

			var zigzag = MakePattern(PatternKind.Zigzag);
			Assert.AreEqual(1, zigzag.Coverage(0.5f, 0.25f));
			Assert.AreEqual(0, zigzag.Coverage(0.5f, 0.8f));

			var diamonds = MakePattern(PatternKind.Diamonds);
			Assert.AreEqual(1, diamonds.Coverage(0.5f, 0.5f));
			Assert.AreEqual(0, diamonds.Coverage(0.9f, 0.9f));

			var bricks = MakePattern(PatternKind.Bricks);
			Assert.AreEqual(1, bricks.Coverage(0.5f, 0.1f));
			Assert.AreEqual(0, bricks.Coverage(0.5f, 0.5f));
			Assert.AreEqual(1, bricks.Coverage(0.05f, 0.5f));
			Assert.AreEqual(1, bricks.Coverage(1.05f, 1.5f));
			Assert.AreEqual(0, bricks.Coverage(0.05f, 1.5f));

			var triangles = MakePattern(PatternKind.Triangles);
			Assert.AreEqual(1, triangles.Coverage(0.5f, 0.5f));
			Assert.AreEqual(0, triangles.Coverage(0.1f, 0.2f));
		}

		[Test]
		public void PatternCustomTileUsesTheData()
		{
			var p = MakePattern(PatternKind.Custom);
			Assert.AreEqual(0, p.Coverage(0.5f, 0.5f));
			p.Data = "M 25,25 L 75,25 L 75,75 L 25,75 Z";
			Assert.AreEqual(1, p.Coverage(0.5f, 0.5f));
			Assert.AreEqual(1, p.Coverage(3.5f, 2.5f));
			Assert.AreEqual(0, p.Coverage(0.1f, 0.1f));
		}

		[Test]
		public void PatternCustomTileHonorsTheFillRule()
		{
			var p = MakePattern(PatternKind.Custom);
			p.Data = "M 10,10 L 90,10 L 90,90 L 10,90 Z M 30,30 L 70,30 L 70,70 L 30,70 Z";
			Assert.AreEqual(1, p.Coverage(0.5f, 0.5f));
			p.FillRule = FillRule.EvenOdd;
			Assert.AreEqual(0, p.Coverage(0.5f, 0.5f));
			Assert.AreEqual(1, p.Coverage(0.2f, 0.2f));
		}

		[Test]
		public void PatternCustomTileBakesAndVersions()
		{
			var p = MakePattern(PatternKind.Custom);
			var version = p.TileVersion;
			p.Data = "M 0,0 L 100,0 L 100,100 L 0,100 Z";
			Assert.AreNotEqual(version, p.TileVersion);
			var n = p.TilePixels(1);
			var bytes = p.BakePremultipliedBytes(1);
			Assert.AreEqual(255, bytes[(n / 2 * n + n / 2) * 4 + 0]);
			version = p.TileVersion;
			p.FillRule = FillRule.EvenOdd;
			Assert.AreNotEqual(version, p.TileVersion);
		}

		[Test]
		public void PatternTileHasBothColors()
		{
			var p = MakePattern(PatternKind.Checkers);
			var n = p.TilePixels(1);
			Assert.AreEqual(20, n);
			var bytes = p.BakePremultipliedBytes(1);
			Assert.AreEqual(n * n * 4, bytes.Length);
			Assert.AreEqual(0, bytes[(5 * n + 5) * 4 + 0]);
			Assert.AreEqual(255, bytes[(5 * n + 5) * 4 + 2]);
			Assert.AreEqual(255, bytes[(5 * n + 15) * 4 + 0]);
			Assert.AreEqual(0, bytes[(5 * n + 15) * 4 + 2]);
			Assert.AreEqual(255, bytes[(5 * n + 15) * 4 + 3]);
		}

		[Test]
		public void PatternTileKeepsAlphaPremultiplied()
		{
			var p = MakePattern(PatternKind.Stripes);
			p.Color = float4(1, 1, 1, 0.5f);
			p.BackgroundColor = float4(0);
			var bytes = p.BakePremultipliedBytes(1);
			Assert.AreEqual(128, bytes[0 * 4 + 3], 1);
			Assert.AreEqual(128, bytes[0 * 4 + 0], 1);
			Assert.AreEqual(0, bytes[(0 * 10 + 8) * 4 + 3]);
		}

		[Test]
		public void PatternTileVersionIgnoresAngleAndShift()
		{
			var p = MakePattern(PatternKind.Stripes);
			var version = p.TileVersion;
			p.AngleDegrees = 30;
			p.Shift = float2(3, 4);
			Assert.AreEqual(version, p.TileVersion);
			p.CellSize = 20;
			Assert.AreNotEqual(version, p.TileVersion);
			version = p.TileVersion;
			p.Color = float4(0, 1, 0, 1);
			Assert.AreNotEqual(version, p.TileVersion);
		}

		[Test]
		public void MeshCanBeBakedAtASmallerSize()
		{
			var g = TwoByTwo();
			var small = g.BakeColors(MeshGradient.NativeBakedSize);
			var n = MeshGradient.NativeBakedSize;
			Assert.AreEqual(n * n, small.Length);
			var big = g.BakeColors();
			var m = MeshGradient.BakedSize;
			AssertNear(big[(m / 2) * m + m / 2], small[(n / 2) * n + n / 2]);
			Assert.AreEqual(n * n * 4, g.BakePremultipliedBytes(n).Length);
			Assert.AreEqual(n * n, g.BakeArgb(n).Length);
		}

		[Test]
		public void InvalidMeshUsesItsFirstColor()
		{
			var g = new MeshGradient(3, new MeshPoint(float4(0, 1, 0, 1)), new MeshPoint(float4(1, 0, 0, 1)));
			var colors = g.BakeColors();
			AssertNear(float4(0, 1, 0, 1), colors[0]);
			AssertNear(float4(0, 1, 0, 1), colors[colors.Length / 2]);
		}

		[Test]
		public void MeshBytesArePremultiplied()
		{
			var g = new MeshGradient(2, new MeshPoint(float4(1, 0, 0, 0.5f)), new MeshPoint(float4(1, 0, 0, 0.5f)),
				new MeshPoint(float4(1, 0, 0, 0.5f)), new MeshPoint(float4(1, 0, 0, 0.5f)));
			var bytes = g.BakePremultipliedBytes();
			Assert.AreEqual(MeshGradient.BakedSize * MeshGradient.BakedSize * 4, bytes.Length);
			Assert.AreEqual(128, (int)bytes[0], 1);
			Assert.AreEqual(0, (int)bytes[1]);
			Assert.AreEqual(128, (int)bytes[3], 1);
		}

		static void AssertNear(float4 expected, float4 actual)
		{
			Assert.AreEqual(expected.X, actual.X, 0.05f);
			Assert.AreEqual(expected.Y, actual.Y, 0.05f);
			Assert.AreEqual(expected.Z, actual.Z, 0.05f);
			Assert.AreEqual(expected.W, actual.W, 0.05f);
		}
	}
}
