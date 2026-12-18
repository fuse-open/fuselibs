using Uno;
using Uno.Collections;

namespace Fuse.Controls.PlatformViewTests
{
	class FakeBackend : IPlatformView
	{
		public List<string> Calls = new List<string>();

		public string Source { set { Calls.Add("Source=" + value); } }
		public string Data { set { Calls.Add("Data=" + value); } }
		public string DataArray { set { Calls.Add("DataArray=" + value); } }
		public float DataFloat { set { Calls.Add("DataFloat=" + value); } }
		public double DataDouble { set { Calls.Add("DataDouble=" + value); } }
		public int DataInteger { set { Calls.Add("DataInteger=" + value); } }
		public bool DataBool { set { Calls.Add("DataBool=" + value); } }
		public string DataString { set { Calls.Add("DataString=" + value); } }
		public string Environment { set { Calls.Add("Environment=" + value); } }

		public void Invoke(string command, string arguments)
		{
			Calls.Add("Invoke=" + command + "(" + arguments + ")");
		}

		public int Count(string call)
		{
			var n = 0;
			for (int i = 0; i < Calls.Count; i++)
				if (Calls[i] == call)
					n++;
			return n;
		}
	}
}
