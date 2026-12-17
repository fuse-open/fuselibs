using Uno;
using Uno.Collections;
using Fuse;

public class ModeSwitcher : Behavior
{
	public string Modes { get; set; }

	const double Warmup = 2.0;
	const double Measure = 8.0;

	readonly List<string> _modes = new List<string>();
	int _index = -1;
	Node _current;
	double _phaseStart;
	double _last;
	double _worst;
	int _frames;
	bool _measuring;

	protected override void OnRooted()
	{
		base.OnRooted();
		var name = "";
		foreach (var c in Modes)
		{
			if (c == ',')
			{
				if (name.Length > 0) _modes.Add(name);
				name = "";
			}
			else
				name += c;
		}
		if (name.Length > 0) _modes.Add(name);

		UpdateManager.AddAction(Tick);
		Next();
	}

	protected override void OnUnrooted()
	{
		UpdateManager.RemoveAction(Tick);
		base.OnUnrooted();
	}

	void Next()
	{
		var parent = Parent as Visual;
		if (_current != null)
		{
			parent.Children.Remove(_current);
			_current = null;
		}

		_index++;
		if (_index >= _modes.Count)
		{
			debug_log "PERF done";
			UpdateManager.RemoveAction(Tick);
			return;
		}

		var tmpl = parent.FindTemplate(_modes[_index]);
		if (tmpl == null)
		{
			debug_log "PERF " + _modes[_index] + " missing";
			Next();
			return;
		}

		_current = (Node)tmpl.New();
		parent.Children.Insert(0, _current);
		_phaseStart = Time.FrameTime;
		_last = _phaseStart;
		_measuring = false;
	}

	void Tick()
	{
		var now = Time.FrameTime;
		var elapsed = now - _phaseStart;

		if (!_measuring)
		{
			if (elapsed >= Warmup)
			{
				_measuring = true;
				_phaseStart = now;
				_frames = 0;
				_worst = 0;
			}
		}
		else
		{
			_frames++;
			var delta = now - _last;
			if (delta > _worst) _worst = delta;

			if (elapsed >= Measure)
			{
				var fps = _frames / elapsed;
				debug_log "PERF " + _modes[_index] + " fps=" + fps + " avgms=" + (1000.0 / fps) + " worstms=" + (_worst * 1000.0);
				Next();
			}
		}
		_last = now;
	}
}
