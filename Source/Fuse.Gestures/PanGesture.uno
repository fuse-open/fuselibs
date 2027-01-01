using Uno;
using Uno.UX;

using Fuse.Elements;
using Fuse.Gestures.Internal;
using Fuse.Input;
using Fuse.Motion.Simulation;
using Fuse.Scripting;
using Fuse.Triggers;

namespace Fuse.Gestures
{
	/**
		A @TransformGesture that provides panning (2D translation).

		This is triggered by one or two pointers (fingers) moving on the device. Set `SingleTouch="false"` to require two.

		With a @ZoomGesture or @RotateGesture on the same `Target`, the content stays under the fingers while it zooms and rotates.

		With `Constraint` or `ConstrainElement` the content keeps gliding when released while moving. A one-finger drag in a direction the content can't pan, because it isn't zoomed in, is left to other gestures, such as a surrounding @ScrollView.

		For testing on desktop this can be triggered by holding down Shift, pressing the mouse button and moving. (This desktop feature is intended only for testing, so the specifics of how this works should not be relied upon.)
	*/
	public sealed class PanGesture : TransformGesture
	{
		[UXConstructor]
		public PanGesture([UXParameter("Target")] InteractiveTransform target)
			: base(target)
		{ }

		bool _allowSingleTouch = true;
		public bool SingleTouch
		{
			get
			{
				return _allowSingleTouch;
			}
			set
			{
				if (value != _allowSingleTouch)
				{
					_allowSingleTouch = value;
					if (Impl != null)
						Impl.SingleTouch = _allowSingleTouch;
				}
			}
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			Impl.SingleTouch = _allowSingleTouch;
			Impl.SingleTouchFilter = FilterSingleTouch;
			Impl.Translated += OnTranslated;
			Impl.Transformed += OnTransformed;
		}

		protected override void OnUnrooted()
		{
			Impl.Transformed -= OnTransformed;
			Impl.Translated -= OnTranslated;
			Impl.SingleTouchFilter = null;
			Impl.SingleTouch = false;
			base.OnUnrooted();
		}

		const float _velocityPeriod = 0.05f;
		const double _restTime = 0.1;

		bool _hasStarted;
		float2 _focus;
		float _zoom = 1, _rotation;

		float2 _velocity, _pendingMove;
		double _sampleTime, _moveTime;

		protected override void OnStarted()
		{
			if (!Region.IsUser)
			{
				_velocity = _pendingMove = float2(0);
				_sampleTime = _moveTime = Impl.Timestamp;
			}

			_hasStarted = true;
			_focus = WindowToTarget(Impl.WindowCenter);
			_zoom = Target.ZoomFactor;
			_rotation = Target.Rotation;

			Region.Position = Rotate(Target.Translation, _rotation) * _zoom;
			UpdateConstraint();
			Region.StartUser();
			CheckNeedUpdate();
		}

		protected override void OnEnded()
		{
			SampleVelocity();
			var glide = HasConstraint && !Impl.IsForcedEnd && Impl.Timestamp - _moveTime < _restTime;
			Region.EndUser(glide ? _velocity : float2(0));
			CheckNeedUpdate();
		}

		void UpdateConstraint()
		{
			var c = TranslationConstraint;
			Region.MinPosition = c.XY;
			Region.MaxPosition = c.ZW;
		}

		void OnTranslated()
		{
			var focus = WindowToTarget(Impl.WindowCenter);
			if (Impl.Timestamp != _moveTime)
				SampleVelocity();
			_pendingMove += focus - _focus;
			_moveTime = Impl.Timestamp;

			var step = FollowTransform(focus);
			UpdateConstraint();
			Region.StepUser(step);
			ApplyPosition();
		}

		void OnTransformed(InteractiveTransform target)
		{
			if (!_hasStarted || target != Target)
				return;

			var step = FollowTransform(_focus);
			UpdateConstraint();
			if (Region.IsUser)
			{
				Region.StepUser(step);
			}
			else
			{
				Region.Adjust(step);
				if (Region.IsStatic)
					Region.Velocity = float2(0);
				CheckNeedUpdate();
			}
			ApplyPosition();
		}

		protected override void OnUpdate()
		{
			UpdateConstraint();
			ApplyPosition();
		}

		float2 FollowTransform(float2 focus)
		{
			var zoom = Target.ZoomFactor;
			var rotation = Target.Rotation;
			var scale = _zoom != 0 ? zoom / _zoom : 1;
			var position = focus - Rotate(_focus - Region.Position, rotation - _rotation) * scale;

			_focus = focus;
			_zoom = zoom;
			_rotation = rotation;
			return position - Region.Position;
		}

		void ApplyPosition()
		{
			var zoom = Target.ZoomFactor;
			if (zoom != 0)
				Target.Translation = Rotate(Region.Position, -Target.Rotation) / zoom;
		}

		void SampleVelocity()
		{
			var elapsed = _moveTime - _sampleTime;
			if (elapsed <= 0)
				return;

			var alpha = 1 - Math.Exp((float)-elapsed / _velocityPeriod);
			_velocity = Math.Lerp(_velocity, _pendingMove / (float)elapsed, alpha);
			_pendingMove = float2(0);
			_sampleTime = _moveTime;
		}

		static float2 Rotate(float2 v, float angle)
		{
			var s = Math.Sin(angle);
			var c = Math.Cos(angle);
			return float2(v.X * c - v.Y * s, v.X * s + v.Y * c);
		}

		float2 WindowToTarget(float2 point)
		{
			var visual = Target.Parent;
			if (visual == null)
				return point;

			if (visual.Parent != null)
				point = visual.Parent.WindowToLocal(point);
			var element = visual as Element;
			if (element != null)
				point -= element.ActualPosition + element.TransformOrigin.GetOffset(element).XY;
			return point;
		}

		float2 FilterSingleTouch(float2 move)
		{
			if (!HasConstraint)
				return move;
			var room = TranslationConstraint.ZW;
			return float2(room.X > 0.5f ? move.X : 0, room.Y > 0.5f ? move.Y : 0);
		}

		bool HasConstraint
		{
			get { return _constrainElement != null || _sizeConstraint != null; }
		}

		internal float4 TranslationConstraint
		{
			get
			{
				if (!HasConstraint)
					return float4(float.NegativeInfinity,float.NegativeInfinity, float.PositiveInfinity, float.PositiveInfinity);

				var size = float2(0);
				var trimSize = float2(0);
				if (_constrainElement != null)
					size = _constrainElement.ActualSize;
				if (_sizeConstraint != null)
				{
					size = _sizeConstraint.ContentSize;
					trimSize = _sizeConstraint.TrimSize;
				}

				var s = Math.Abs(Math.Sin(Target.Rotation));
				var c = Math.Abs(Math.Cos(Target.Rotation));
				var extent = float2(size.X * c + size.Y * s, size.X * s + size.Y * c) * Math.Abs(Target.ZoomFactor);
				var over = Math.Max(float2(0), (extent - size - trimSize) / 2);
				return float4(-over, over);
			}
		}

		[WeakReference]
		Element _constrainElement;
		/**
			Constrains the gesture so the resulting scaled and translated @Visual will remain visible within the @ConstrainElement. That is, you can't pan it outside of the visible area.

			This assumes the visual content is the same size (when not transformed) as the element given here. For @Image use `Constraint` instead.

			## Example

			The circle in this example will always be visible in the light grey area when zoomed in and panned.
			```xml
				<Panel HitTestMode="LocalBounds" Width="400" Height="400" ux:Name="TheWrapper" Color="#aaa" ClipToBounds="true">
					<Circle Color="#afa">
						<InteractiveTransform ux:Name="ImageTrans"/>
					</Circle>
					<ZoomGesture Target="ImageTrans"/>
					<PanGesture Target="ImageTrans" ConstrainElement="TheWrapper"/>
				</Panel>
			```
		*/
		public Element ConstrainElement
		{
			get { return _constrainElement; }
			set
			{
				_constrainElement = value;
			}
		}

		[WeakReference]
		ISizeConstraint _sizeConstraint;
		/**
			Constrains the gesture so the resulting scaled and translated item will remain visible. Unlike @ConstrainElement this works only with items exposing an @ISizeConstraint, such as @Image, but provides stricter bounds calculations (based on the actual visual content, not just the element bounds).

			## Example

			The zoomed image cannot be panned outside the extents of the control.
			```xml
				<Panel HitTestMode="LocalBounds" Width="400" Height="400" Color="#aaa" ClipToBounds="true">
					<Image File="../../Assets/large_troll.jpg" ux:Name="TheImage">
						<InteractiveTransform ux:Name="ImageTrans"/>
					</Image>
					<ZoomGesture Target="ImageTrans"/>
					<PanGesture Target="ImageTrans" Constraint="TheImage"/>
				</Panel>
			```
		*/
		public ISizeConstraint Constraint
		{
			get { return _sizeConstraint; }
			set
			{
				_sizeConstraint = value;
			}
		}
	}
}