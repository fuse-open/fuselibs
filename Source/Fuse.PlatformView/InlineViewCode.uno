using Uno;
using Uno.UX;
using Fuse.Controls;

namespace Fuse.Controls
{
	public abstract class InlineViewCode : Node
	{
		string _name;

		[UXContent, UXVerbatim]
		public string Code
		{
			get { return null; }
			set
			{
				if (value != null && value.StartsWith("\u0001"))
					_name = value.Substring(1);
				else if (Normalize(value).Length == 0)
					_name = null;
				else
					_name = NameOf(value);
			}
		}

		protected abstract bool AppliesToThisPlatform { get; }

		internal static string Normalize(string code)
		{
			if (code == null)
				return "";
			return code.Replace("\r\n", "\n").Trim();
		}

		internal static string NameOf(string code)
		{
			var text = Normalize(code);
			uint hash = 2166136261u;
			for (int i = 0; i < text.Length; i++)
				hash = (hash ^ (uint)text[i]) * 16777619u;

			var digits = "0123456789abcdef";
			var result = "";
			for (int shift = 28; shift >= 0; shift -= 4)
				result += digits[(int)((hash >> shift) & 15u)];
			return "fuse-inline-" + result;
		}

		protected override void OnRooted()
		{
			base.OnRooted();
			if (!AppliesToThisPlatform)
				return;

			var host = Parent as PlatformViewBase;
			if (host == null || !string.IsNullOrEmpty(host.ViewName))
				return;

			if (_name == null)
				return;

			host.ViewName = _name;
		}
	}

	/**
		Inline SwiftUI code for a `PlatformView`. The body is compiled into the iOS app
		and registered automatically. Ignored on other platforms.
	*/
	public sealed class SwiftUI : InlineViewCode
	{
		protected override bool AppliesToThisPlatform
		{
			get { return defined(iOS); }
		}
	}

	/**
		Inline Jetpack Compose code for a `PlatformView`. The body is compiled into the Android app
		and registered automatically. Ignored on other platforms.
	*/
	public sealed class Compose : InlineViewCode
	{
		protected override bool AppliesToThisPlatform
		{
			get { return defined(Android); }
		}
	}
}
