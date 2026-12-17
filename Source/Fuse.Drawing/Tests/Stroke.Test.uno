using Uno;
using Uno.Testing;
using Uno.UX;

using FuseTest;

namespace Fuse.Drawing.Test
{
	public class StrokeTest : TestBase
	{
		[Test]
		public void Issue3217()
		{
			var p = new UX.Issue3217();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.StepFrameJS();
			}
		}

		[Test]
		public void TrimAndDashAreAnimatable()
		{
			var p = new UX.Stroke.Animate();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(0.2f, p.S.TrimEnd);
				Assert.AreEqual(0, p.S.DashOffset);
				Assert.AreEqual(4, p.S.GapLength);

				p.Go.Value = true;
				root.StepFrame(5);

				Assert.AreEqual(0.9f, p.S.TrimEnd);
				Assert.AreEqual(0.1f, p.S.TrimStart);
				Assert.AreEqual(6, p.S.DashOffset);
				Assert.AreEqual(2, p.S.GapLength);
				Assert.IsTrue(p.S.IsTrimmed);
				Assert.IsTrue(p.S.IsDashed);
			}
		}

		[Test]
		public void SolidByDefault()
		{
			var s = new Stroke();
			Assert.IsFalse(s.IsDashed);
			Assert.AreEqual(0, s.DashLength);
			Assert.AreEqual(0, s.GapLength);
			Assert.AreEqual(0, s.DashOffset);
		}

		[Test]
		public void GapDefaultsToDashLength()
		{
			var s = new Stroke();
			s.DashLength = 6;
			Assert.IsTrue(s.IsDashed);
			Assert.AreEqual(6, s.GapLength);

			s.GapLength = 2;
			Assert.AreEqual(2, s.GapLength);
			Assert.IsTrue(s.IsDashed);

			s.GapLength = 0;
			Assert.IsFalse(s.IsDashed);
		}

		[Test]
		public void FullStrokeByDefault()
		{
			var s = new Stroke();
			Assert.AreEqual(0, s.TrimStart);
			Assert.AreEqual(1, s.TrimEnd);
			Assert.IsFalse(s.IsTrimmed);
		}

		[Test]
		public void TrimmedWhenEitherEndMoves()
		{
			var s = new Stroke();
			s.TrimEnd = 0.5f;
			Assert.IsTrue(s.IsTrimmed);
			s.TrimEnd = 1;
			Assert.IsFalse(s.IsTrimmed);
			s.TrimStart = 0.25f;
			Assert.IsTrue(s.IsTrimmed);
		}

		[Test]
		public void DotsNeedACap()
		{
			var s = new Stroke();
			s.GapLength = 5;
			Assert.IsFalse(s.IsDashed);

			s.LineCap = LineCap.Round;
			Assert.IsTrue(s.IsDashed);
		}
	}
}