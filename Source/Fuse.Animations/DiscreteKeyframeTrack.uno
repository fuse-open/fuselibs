using Uno;
using Uno.Collections;
using Uno.UX;

namespace Fuse.Animations
{
	class DiscreteKeyframeTrack : DiscreteTrackProvider, ITrackProvider, KeyframeTrack
	{
		List<Keyframe> _frames = new List<Keyframe>();
		[UXContent]
		public IList<Keyframe> Keyframes
		{
			get { return _frames; }
		}
		
		public KeyframeInterpolation Interpolation { get; set; }
		
		const float _zeroTolerance = 1e-05f;
		double _duration;
		bool _init;
		void Init()
		{
			if (_init)
				return;
			
			_duration = Keyframe.CompleteFrames(_frames, 0,0,0);
			_init = true;
		}
		
		double TrackProvider.GetDuration(TrackAnimator ta, AnimationVariant variant)
		{
			Init();
			return _duration;
		}
		
		AnimatorVariant TrackProvider.GetAnimatorVariant(TrackAnimator ta)
		{
			return AnimatorVariant.Allow;
		}
		
		SeekResult DiscreteTrackProvider.GetSeekProgress(TrackAnimatorState tas, double progress, 
			double interval, SeekDirection dir,
			out object value, out double strength)
		{
			Init();
			if (_frames.Count > 0 && _duration < _zeroTolerance)
			{
				value = _frames[_frames.Count-1].ObjectValue;
				strength = progress > 0 ? 1 : 0;
				return ((dir == SeekDirection.Forward ? progress >= 1 : progress <= 0) ?
					SeekResult.Complete : SeekResult.None) | SeekResult.Stable;
			}

			return (this as DiscreteTrackProvider).GetSeekTime(tas, progress * _duration, interval, dir,
				out value, out strength );
		}
		
		SeekResult DiscreteTrackProvider.GetSeekTime(TrackAnimatorState tas,double elapsed, 
			double interval, SeekDirection dir,
			out object value, out double strength)
		{
			Init();
			if (_frames.Count == 0)
			{
				value = null;
				strength = 0;
				return SeekResult.Complete | SeekResult.Stable;
			}
			
			int segment = -1;
			while (segment < (_frames.Count-1) && _frames[segment+1].Time <= elapsed + _zeroTolerance)
				++segment;

			var atRest = _duration < _zeroTolerance && dir == SeekDirection.Backward && elapsed <= _zeroTolerance;
			if (segment == -1 || atRest)
			{
				value = _frames[0].ObjectValue;
				strength = 0;
			}
			else
			{
				value = _frames[segment].ObjectValue;
				strength = 1;
			}
			
			return ((dir == SeekDirection.Forward ? elapsed >= 0 : elapsed <= 0) ? 
				SeekResult.Complete : SeekResult.None) | SeekResult.Stable;
		}
	}
}
