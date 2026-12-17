using Uno;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;
using Fuse.Scripting;

[UXGlobalModule]
public sealed class Memory : NativeModule
{
	static readonly Memory _instance;

	public Memory()
	{
		if (_instance != null)
			return;
		_instance = this;
		Resource.SetGlobalKey(_instance, "Memory");
		AddMember(new NativeFunction("megabytes", GetMegabytes));
		AddMember(new NativeFunction("frames", GetFrames));
		Fuse.UpdateManager.AddAction(Tick);
	}

	static double _last = -1;
	static int _count;
	static double _worst;
	static double _windowStart = -1;

	static void Tick()
	{
		var now = Uno.Diagnostics.Clock.GetSeconds();
		if (_last >= 0)
		{
			var dt = now - _last;
			if (dt > _worst)
				_worst = dt;
		}
		if (_windowStart < 0)
			_windowStart = now;
		_last = now;
		_count++;
	}

	static object GetFrames(Context context, object[] args)
	{
		var now = Uno.Diagnostics.Clock.GetSeconds();
		var span = now - _windowStart;
		var fps = span > 0 ? _count / span : 0;
		var result = "" + Math.Round(fps * 10) / 10 + " " + Math.Round(_worst * 1000);
		_count = 0;
		_worst = 0;
		_windowStart = now;
		return result;
	}

	static object GetMegabytes(Context context, object[] args)
	{
		return Read();
	}

	[Foreign(Language.ObjC)]
	extern(iOS) static double Read()
	@{
		task_vm_info_data_t info;
		mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
		if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS)
			return 0;
		return (double)info.phys_footprint / 1048576.0;
	@}

	[Foreign(Language.Java)]
	extern(Android) static double Read()
	@{
		android.os.Debug.MemoryInfo info = new android.os.Debug.MemoryInfo();
		android.os.Debug.getMemoryInfo(info);
		return info.getTotalPss() / 1024.0;
	@}

	extern(!iOS && !Android) static double Read() { return 0; }
}
