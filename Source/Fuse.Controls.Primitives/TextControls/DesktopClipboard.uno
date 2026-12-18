using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls
{
	[DotNetType("System.Windows.Forms.Clipboard")]
	extern(DOTNET && HOST_WINDOWS) static class WinFormsClipboard
	{
		public static extern bool ContainsText();
		public static extern string GetText();
		public static extern void SetText(string text);
	}

	extern(!Mobile) static class DesktopClipboard
	{
		internal static Func<string> GetTextOverride;
		internal static Action<string> SetTextOverride;

		public static string GetText()
		{
			if (GetTextOverride != null)
				return GetTextOverride() ?? "";

			if defined(DOTNET && HOST_WINDOWS)
			{
				try
				{
					if (WinFormsClipboard.ContainsText())
						return WinFormsClipboard.GetText() ?? "";
				}
				catch (Exception)
				{
					// Clipboard can be temporarily locked by another process.
				}
			}

			return "";
		}

		public static void SetText(string text)
		{
			if (string.IsNullOrEmpty(text))
				return;

			if (SetTextOverride != null)
			{
				SetTextOverride(text);
				return;
			}

			if defined(DOTNET && HOST_WINDOWS)
			{
				try
				{
					WinFormsClipboard.SetText(text);
				}
				catch (Exception)
				{
					// Clipboard can be temporarily locked by another process.
				}
			}
		}
	}
}
