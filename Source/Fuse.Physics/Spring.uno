using Uno;

namespace Fuse.Physics
{
	/**
		@mount Physics
	*/
	public class Spring: Behavior, IRule, IIdleRule
	{
		[WeakReference]
		Visual _target;
		Body _targetBody;
		public Visual Target
		{
			get { return _target; }
			set
			{
				_target = value;
				if (_body != null)
				{
					Listen(_targetBody, false);
					if (_targetBody != null) _targetBody.Unpin();

					if (_target != null) _targetBody = Body.Pin(_target);
					else _targetBody = null;
					Listen(_targetBody, true);
					_body.World.Wake();
				}
			}
		}

		float _length = 1.0f;
		public float Length
		{
			get { return _length; }
			set { _length = value; Wake(); }
		}

		float _stiffness = 1.0f;
		public float Stiffness
		{
			get { return _stiffness; }
			set { _stiffness = value; Wake(); }
		}

		Body _body;

		protected override void OnRooted()
		{
			base.OnRooted();

			_body = Body.Pin(Parent);
			_body.World.AddRule(this);
			if (_target != null) _targetBody = Body.Pin(_target);
			Listen(_body, true);
			Listen(_targetBody, true);
		}

		void Listen(Body body, bool on)
		{
			var e = body != null ? body.Visual as Fuse.Elements.Element : null;
			if (e == null)
				return;
			if (on)
				e.Placed += OnPlaced;
			else
				e.Placed -= OnPlaced;
		}

		void OnPlaced(object sender, PlacedArgs args)
		{
			Wake();
		}

		void Wake()
		{
			if (_body != null)
				_body.World.Wake();
		}

		bool _pulling;

		bool IIdleRule.IsIdle { get { return !_pulling; } }

		protected override void OnUnrooted()
		{
			_body.World.RemoveRule(this);
			Listen(_body, false);
			Listen(_targetBody, false);

			_body.Unpin();
			_body = null;

			if (_targetBody != null)
			{
				_targetBody.Unpin();
				_targetBody = null;
			}

			base.OnUnrooted();
		}

		void IRule.Update(double deltaTime, World world)
		{
			_pulling = false;
			if (_body == null || _targetBody == null) return;
			if (!_body.IsPlaced || !_targetBody.IsPlaced) return;

			var vec = _body.WorldPosition - _targetBody.WorldPosition;

			var dist = Uno.Vector.Length(vec);

			if (Uno.Math.Abs(dist) < 0.001f) return;

			var dir = vec / dist;

			var force = dir * (dist - Length) * (float)deltaTime * _stiffness * 100.0f;

			_targetBody.ApplyForce(force);
			_body.ApplyForce(force * -1.0f);
			if (Uno.Vector.Length(force) >= Body.RestVelocity)
				_pulling = true;
		}
	}
}
