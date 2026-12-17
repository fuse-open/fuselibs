using Uno;
using Uno.IO;
using Fuse;

// Signal the test only after WPF has decoded media. Keep the clip open until
// both processes are ready, then exercise normal unrooting before closing.
public class Probe : Behavior
{
	public Fuse.Controls.Panel Holder { get; set; }
	public Fuse.Controls.Video Clip { get; set; }

	bool _ready;
	protected override void OnRooted()
	{
		base.OnRooted();
		UpdateManager.AddAction(Check);
	}

	protected override void OnUnrooted()
	{
		UpdateManager.RemoveAction(Check);
		base.OnUnrooted();
	}

	void Check()
	{
		if (!_ready && Clip.Position > 0)
		{
			File.WriteAllText(Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString() + ".ready"), "");
			_ready = true;
		}
		if (File.Exists(Path.Combine(Path.GetTempPath(), "stop")))
		{
			Holder.Children.Remove(Clip);
			Uno.Application.Current.Window.Close();
		}
	}
}
