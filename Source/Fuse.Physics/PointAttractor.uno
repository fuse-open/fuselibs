using Uno;

namespace Fuse.Physics
{
	/**
		@mount Physics
	*/
	public class PointAttractor: ForceField
	{
		float3 _offset;
		public float3 Offset
		{
			get { return _offset; }
			set { _offset = value; Wake(); }
		}

		float _radius = 100.0f;
		public float Radius
		{
			get { return _radius; }
			set { _radius = value; Wake(); }
		}

		float _strength = 100.0f;
		public float Strength
		{
			get { return _strength; }
			set { _strength = value; Wake(); }
		}

		float3 TargetPoint
		{
			get { return Vector.Transform(Parent.LocalBounds.Center, Parent.WorldTransform).XYZ + Offset; }
		}

		public bool Exclusive { get; set; }

		float3 DirectionTo(Body b)
		{
			return TargetPoint - b.CenterPosition;
		}

		float CalcForce(Body b)
		{
			var dist = Vector.Length(DirectionTo(b));
			return Math.Max(_radius - dist, 0) / _radius;
		}

		bool AnyStrongerForce(Body b, float force, World w)
		{
			foreach (var r in w.Rules)
			{
				if (r == this) continue;

				var pa = r as PointAttractor;
				if (pa != null && pa._parentPlaced)
				{
					if (pa.CalcForce(b) > force)
						return true;
				}
			}
			return false;
		}

		public string Tag { get; set; }

		float Curve(float x)
		{
			return (float)Math.Sin(x * x * Math.PI);
		}

		bool _pulling;

		internal override bool IsIdle { get { return !_pulling; } }

		protected override void OnRooted()
		{
			base.OnRooted();
			_placed = Parent as Fuse.Elements.Element;
			_parentPlaced = _placed == null || _placed.ActualSize.X != 0 || _placed.ActualSize.Y != 0;
			if (_placed != null)
				_placed.Placed += OnPlaced;
		}

		bool _parentPlaced;

		protected override void OnUnrooted()
		{
			if (_placed != null)
				_placed.Placed -= OnPlaced;
			_placed = null;
			base.OnUnrooted();
		}

		Fuse.Elements.Element _placed;

		void OnPlaced(object sender, PlacedArgs args)
		{
			_parentPlaced = true;
			Wake();
		}

		protected override void OnUpdate(double deltaTime, World world)
		{
			_pulling = false;
			if (!_parentPlaced)
				return;
			foreach (var b in World.Bodies)
			{
				if (b.Visual == Parent || !b.IsPlaced) continue;

				var force = CalcForce(b);

				ForceFieldTrigger.SetForce(this, b, force);

				if (force == 0.0f) continue;

				if (Exclusive)
					if (AnyStrongerForce(b, force, world)) continue;


				var dir = DirectionTo(b);
				var dist = Vector.Length(dir);
				if (dist < 0.5f) continue;

				dir /= dist;

				dir *= Curve(force) * 50 * _strength;

				var f = dir * (float)deltaTime;
				b.ApplyForce(f);
				if (Vector.Length(f) >= Body.RestVelocity)
					_pulling = true;
			}
		}

	}


}