using Uno;
using Uno.Testing;
using FuseTest;
using Fuse.Reactive;
using Fuse.Animations;
using Fuse.Motion;

namespace Fuse.Animations.Test
{
	class SourceExpression : Expression, IDisposable
	{
		public IListener L;
		public override IDisposable Subscribe(IContext c, IListener l) { L = l; return this; }
		public void Dispose() { }
		public void Send(object v) { L.OnNewData(this, v); }
		public void Lose() { L.OnLostData(this); }
	}
	class ResultListener : IListener, IDisposable
	{
		public object V; public int New, Lost; public IExpression LostSource; public IDisposable Sub; public bool KillOnNext;
		public void OnNewData(IExpression s, object v) { V = v; New++; if (KillOnNext) { KillOnNext = false; Sub.Dispose(); } }
		public void OnLostData(IExpression s) { V = null; Lost++; LostSource = s; }
		public void Dispose() { }
	}
	public class MotionExpressionTest : TestBase
	{
		[Test]
		public void SpringLostThenSameValue()
		{
			var p = new Fuse.Controls.Panel();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				var e = new SourceExpression();
				var f = new SpringFunction(e);
				var k = new ResultListener();
				k.Sub = f.Subscribe(null, k);
				e.Send(5f);
				e.Lose();
				e.Send(5f);
				root.StepFrame(2f);
				k.Sub.Dispose();
				Assert.IsTrue(k.V != null);
			}
		}

		[Test]
		public void SpringLostSource()
		{
			var e = new SourceExpression();
			var f = new SpringFunction(e);
			var k = new ResultListener();
			k.Sub = f.Subscribe(null, k);
			e.Send(5f);
			e.Lose();
			k.Sub.Dispose();
			Assert.IsTrue(k.LostSource == f);
		}

		[Test]
		public void AttractDisposeInHandler()
		{
			var p = new Fuse.Controls.Panel();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				var e = new SourceExpression();
				var f = new Attract(e, new AttractorConfig());
				var k = new ResultListener();
				k.Sub = f.Subscribe(null, k);
				e.Send(1f);
				root.StepFrame(0.1f);
				e.Send(9f);
				k.KillOnNext = true;
				root.StepFrame(1f);
				Assert.IsFalse(k.KillOnNext);
			}
		}

		[Test]
		public void RetargetVelocity()
		{
			foreach (var d in new[]{ 0.2f, 1f, 3f })
			{
				var p = new UX.Attractor.Retarget();
				p.at.Duration = d;
				using (var root = TestRootPanel.CreateWithChild(p))
				{
					root.StepFrame();
					p.at.Value = 500;
					var step = d / 100;
					var prev = 0f;
					var before = 0f;
					for (int i = 0; i < 40; ++i)
					{
						root.StepFrame(step);
						before = (p.tr.X - prev) / step;
						prev = p.tr.X;
					}

					p.at.Value = 0;
					root.StepFrame(step);
					var after = (p.tr.X - prev) / step;
					Assert.AreEqual(1f, after / before, 0.1f);

					root.StepFrame(d * 2);
					Assert.AreEqual(0f, p.tr.X, 0.01f);
				}
			}
		}

		[Test]
		public void ChangeAndShearDegrees()
		{
			var p = new UX.Change.Degrees();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual(float2(30,20), p.sh.Degrees, 0.01f);

				p.t.Value = true;
				root.StepFrame(1);
				Assert.AreEqual(float3(0,0,90), p.r.EulerAngleDegrees, 0.01f);
			}
		}
	}
}
