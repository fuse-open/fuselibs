using Uno;
using Uno.Collections;
using Uno.UX;
using Fuse.Elements;

namespace Fuse.Physics
{
	internal class Body: IPropertyListener
	{
		static readonly PropertyHandle _frictionHandle = Properties.CreateHandle();

		internal static float GetFriction(Visual n)
		{
			var f = n.Properties.Get(_frictionHandle);
			if (f == null) return 0.05f;
			else return (float)f;
		}

		internal static void SetFriction(Visual n, float friction)
		{
			n.Properties.Set(_frictionHandle, friction);
		}

		internal float Friction
		{
			get { return GetFriction(Visual); }
			set { SetFriction(Visual, value); }
		}

		internal readonly World World;
		internal readonly Visual Visual;

		internal int PinCount;

		readonly Translation _translation;
		readonly Draggable _draggable;

		internal float3 _deltaFromCenter = float3(0);
		internal ITransformOrigin _prevTransform;

		float2 _pivot;

		internal float2 Pivot { get { return _pivot; } }

		internal float2 PivotWindowPosition
		{
			get { return Vector.Transform(float3(_pivot, 0), Visual.WorldTransform).XY; }
		}

		public void SetPointerPosition (float3 worldPos) {
			_deltaFromCenter = float3(0);
			Element ele = Visual as Element;
			if (ele != null)
				SetPivot(ele.WindowToLocal(worldPos.XY));
		}

		internal void SetPivot(float2 localPos)
		{
			_deltaFromCenter = float3(0);
			Element ele = Visual as Element;
			if (ele == null)
				return;

			_pivot = localPos;
			_deltaFromCenter = float3(localPos - ele.ActualSize / 2, 0);

			if (_prevTransform == null)
				_prevTransform = ele.TransformOrigin;
			var before = ele.TransformOrigin.GetOffset(ele).XY;
			ele.ExplicitTransformOrigin = new Size2(Size.Points(localPos.X), Size.Points(localPos.Y));
			KeepPlaceAfterOriginChange(ele, before);
		}

		internal void MoveToward(float2 windowTarget, float fraction)
		{
			var d = WorldToMotionDelta(float3(PivotWindowPosition, 0), float3(windowTarget, 0));
			_position += d * fraction;
		}

		public void ReleasePointer() {
			_deltaFromCenter = float3(0);
			Element ele = Visual as Element;

			if (ele != null && _prevTransform != null) {
				var before = ele.TransformOrigin.GetOffset(ele).XY;
				ele.TransformOrigin = _prevTransform;
				_prevTransform = null;
				KeepPlaceAfterOriginChange(ele, before);
			}
		}

		void KeepPlaceAfterOriginChange(Element ele, float2 before)
		{
			var d = ele.TransformOrigin.GetOffset(ele).XY - before;
			var m = ele.LocalTransform;
			var shift = d - float2(d.X * m.M11 + d.Y * m.M21, d.X * m.M12 + d.Y * m.M22);
			if (Vector.Length(shift) < 1e-4f)
				return;

			_position -= float3(shift, 0);
			_translation.Vector = _position;
			if (_draggable != null)
				_draggable.Translation = float2(_position.X, _position.Y);
		}

		internal float3 CenterPosition
		{
			get
			{
				return Vector.Transform(Visual.LocalBounds.Center + _deltaFromCenter, Visual.WorldTransform).XYZ;
			}
		}

		internal Body(World world, Visual node)
		{
			Visual = node;

			_translation = new Translation();
			_draggable = Visual.FirstChild<Draggable>();
			if (_draggable != null)
				_position = float3(_draggable.Translation.X, _draggable.Translation.Y, 0);
			_translation.Vector = _position;

			Visual.Children.Insert(0, _translation);

			World = world;

			if (_draggable != null)
				_draggable.AddPropertyListener(this);

			_element = Visual as Element;
			if (_element != null)
			{
				_isPlaced = _element.ActualSize.X != 0 || _element.ActualSize.Y != 0;
				_element.Placed += OnPlaced;
			}
			else
			{
				_isPlaced = true;
			}
		}

		Element _element;
		bool _isPlaced;

		internal bool IsPlaced { get { return _isPlaced; } }

		void OnPlaced(object sender, PlacedArgs args)
		{
			if (_isPlaced)
				return;
			_isPlaced = true;
			World.Wake();
		}

		internal void Dispose()
		{
			if (_element != null)
				_element.Placed -= OnPlaced;
			_element = null;
			if (_draggable != null)
				_draggable.RemovePropertyListener(this);
			Visual.Children.Remove(_translation);
			_arrived = null;
		}

		internal static Body Pin(Visual n)
		{
			return World.FindWorld(n).PinBody(n);
		}

		internal void Unpin()
		{
			World.UnpinBody(this);
		}

		object _motionOwner = null;

		internal bool TryLockMotion(object owner)
		{
			if (_motionOwner != null) return false;

			_motionOwner = owner;
			ClearGoal();
			DraggableTrigger.DragBegan(Visual);

			for (var fft = Visual.FirstChild<DragStarted>(); fft != null; fft = fft.NextSibling<DragStarted>())
			{
				fft.OnTriggered(this, _position);
			}

			return true;
		}

		internal bool TryFollow(object owner)
		{
			if (_motionOwner != null) return false;
			_motionOwner = owner;
			ClearGoal();
			_velocity = float3(0);
			DraggableTrigger.DragBegan(Visual);
			return true;
		}

		internal void StopFollowing()
		{
			ReleasePointer();
			_motionOwner = null;
			DraggableTrigger.DragEnded(Visual);
		}

		internal void UnlockMotion(bool drop)
		{
			_motionOwner = null;
			DraggableTrigger.DragEnded(Visual);

			for (var fft = Visual.FirstChild<DragEnded>(); fft != null; fft = fft.NextSibling<DragEnded>())
			{
				fft.OnTriggered(this, _position);
			}

			if (drop)
			{
				Dropped best = null;
				Element bestTarget = null;
				var bestRatio = 0f;
				for (var dropped = Visual.FirstChild<Dropped>(); dropped != null; dropped = dropped.NextSibling<Dropped>())
				{
					float ratio;
					var target = dropped.FindHit(out ratio);
					if (target != null && (best == null || ratio > bestRatio))
					{
						best = dropped;
						bestTarget = target;
						bestRatio = ratio;
					}
				}
				if (best != null && Dropped.IsAccepted(bestTarget, Visual as Element))
					best.DropOn(this, bestTarget);
				else
				{
					for (var dropped = Visual.FirstChild<Dropped>(); dropped != null; dropped = dropped.NextSibling<Dropped>())
						dropped.Missed(this);
				}
			}
		}

		internal void Move(float3 delta)
		{
			_position += delta;
		}

		Element _constraint;

		internal void ConstrainToBounds(Element elm)
		{
			_constraint = elm;

		}

		internal void ApplyForce(float3 force)
		{
			_velocity += force;
		}

		internal float3 Position { get { return _position; } }

		internal bool IsAtRest
		{
			get { return _motionOwner == null && !_hasGoal && _velocity.X == 0 && _velocity.Y == 0 && _velocity.Z == 0; }
		}

		internal float3 WorldPosition
		{
			get
			{
				return Visual.WorldPosition;
			}
		}

		float3 _velocity;
		float3 _position;

		internal void Update(double deltaTime)
		{
			ApplyFriction(deltaTime);
			ApplyMotion(deltaTime);

			_translation.Vector = _position;

			if (_constraint != null)
			{
				var p = WorldPosition;
				var s = float2(0);
				if (Visual is Element)
				{
					s = (Visual as Element).ActualSize;
				}

				var bmin = _constraint.WorldPosition;
				var bmax = float3(_constraint.ActualSize,0) + bmin;

				p.X = Math.Max(p.X, bmin.X);
				p.Y = Math.Max(p.Y, bmin.Y);
				p.Z = Math.Max(p.Z, bmin.Z);

				p.X = Math.Min(p.X, bmax.X-s.X);
				p.Y = Math.Min(p.Y, bmax.Y-s.Y);
				p.Z = Math.Min(p.Z, bmax.Z);

				var d = (p-WorldPosition);

				if (Vector.Length(d) > 0.01)
				{
					_position += WorldToMotionDelta(WorldPosition, p);
					_translation.Vector = _position;
					_velocity = float3(0);
				}
			}

			if (_draggable != null)
				_draggable.Translation = float2(_position.X, _position.Y);
		}

		float3 WorldToMotionDelta(float3 from, float3 to)
		{
			var space = Visual.Parent;
			if (space == null)
				return to - from;
			return float3(space.WindowToLocal(to.XY) - space.WindowToLocal(from.XY), 0);
		}

		void ApplyFriction(double deltaTime)
		{
			var friction = Friction;

			for (double t = 0; t < deltaTime; t += 0.001)
			{
				_velocity *= 1.0f - friction;
			}
		}

		bool _hasGoal;
		float3 _goal;

		internal bool HasGoal
		{
			get { return _hasGoal; }
		}
		Action _arrived;

		internal void AnimateTo(float2 goal)
		{
			AnimateTo(goal, null);
		}

		internal void AnimateTo(float2 goal, Action arrived)
		{
			ClearGoal();
			_goal = float3(goal, 0);
			_hasGoal = true;
			_arrived = arrived;
			_velocity = float3(0);
			World.Wake();
		}

		void ClearGoal()
		{
			_hasGoal = false;
			var arrived = _arrived;
			_arrived = null;
			if (arrived != null)
				UpdateManager.AddDeferredAction(arrived);
		}

		const float GoalSpeed = 12;

		void ApplyMotion(double deltaTime)
		{
			if (_motionOwner != null) return;
			if (_hasGoal)
			{
				var d = _goal - _position;
				if (Vector.Length(d) < 0.5f)
				{
					_position = _goal;
					ClearGoal();
				}
				else
				{
					_position += d * Math.Min(1f, (float)deltaTime * GoalSpeed);
				}
				_velocity = float3(0);
				return;
			}
			_position += _velocity * (float)deltaTime * 5;
			if (Vector.Length(_velocity) < RestVelocity)
				_velocity = float3(0);
		}

		internal const float RestVelocity = 0.01f;

		void IPropertyListener.OnPropertyChanged(PropertyObject obj, Selector prop)
		{
			if (obj == _draggable && prop.Equals("Translation")) {
				var t = _draggable.Translation;
				if (t.X != _position.X || t.Y != _position.Y)
				{
					_position = float3(t.X, t.Y, 0);
					_velocity = float3(0);
					ClearGoal();
					_translation.Vector = _position;
					World.Wake();
				}
			}
		}
	}

}