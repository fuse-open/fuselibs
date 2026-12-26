using Uno;
using Uno.Compiler.ExportTargetInterop;
using Fuse.Platform;

namespace Fuse
{
	extern (MOBILE) internal class MobileBootstrapping
	{
		static bool _isInited;
		public static void Init()
		{
			if (_isInited) return;
			_isInited = true;

			Fuse.Platform.Lifecycle.Started += OnStarted;
			Fuse.Platform.Lifecycle.EnteringForeground += OnEnterForeground;
			Fuse.Platform.Lifecycle.EnteringInteractive += OnEnterInteractive;
			Fuse.Platform.Lifecycle.ExitedInteractive += OnExitInteractive;
			Fuse.Platform.Lifecycle.Terminating += OnTerminating;

			if defined(Mobile && !Library)
			{
				Uno.Platform.EventSources.HardwareKeys.KeyDown += KeyboardBootstrapper.OnKeyPressed;
				Uno.Platform.EventSources.HardwareKeys.KeyUp += KeyboardBootstrapper.OnKeyReleased;
			}
		}

		static void OnTerminating(Fuse.Platform.ApplicationState state)
		{
			Fuse.Platform.Lifecycle.Started -= OnStarted;
			Fuse.Platform.Lifecycle.EnteringForeground -= OnEnterForeground;
			Fuse.Platform.Lifecycle.EnteringInteractive -= OnEnterInteractive;
			Fuse.Platform.Lifecycle.ExitedInteractive -= OnExitInteractive;
			Fuse.Platform.Lifecycle.Terminating -= OnTerminating;
		}

		static void OnStarted(Fuse.Platform.ApplicationState state)
		{
			Uno.Platform.CoreApp.Current.Load();
		}

		static void OnEnterForeground(Fuse.Platform.ApplicationState state)
		{
			Uno.Platform.Displays.MainDisplay.TicksPerSecond = 20;
		}

		static void OnEnterInteractive(Fuse.Platform.ApplicationState state)
		{
			Uno.Platform.Displays.MainDisplay.TicksPerSecond = 60;
			_isInteractive = true;
			_isHighFrameRate = false;
		}

		static void OnExitInteractive(Fuse.Platform.ApplicationState state)
		{
			_isInteractive = false;
			Uno.Platform.Displays.MainDisplay.TicksPerSecond = 20;
		}

		static bool _isInteractive;
		static bool _isHighFrameRate;
		extern(iOS) static bool _allowHighFrameRate = AllowHighFrameRate();
		extern(iOS) static double _lastWork;
		const double _highFrameRateLinger = 0.5;

		extern(iOS) internal static void UpdateFrameRate()
		{
			if (!_allowHighFrameRate || !_isInteractive)
				return;

			if (UpdateManager.HadWork)
				_lastWork = Time.FrameTime;

			var high = Time.FrameTime - _lastWork < _highFrameRateLinger;
			if (high == _isHighFrameRate)
				return;

			_isHighFrameRate = high;
			Uno.Platform.Displays.MainDisplay.TicksPerSecond = high ? 120u : 60u;
		}

		[Foreign(Language.ObjC)]
		extern(iOS) static bool AllowHighFrameRate()
		@{
			return [[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CADisableMinimumFrameDurationOnPhone"] boolValue];
		@}
	}
}
