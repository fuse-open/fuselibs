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
		internal static Func<string, bool> SetTextOverride;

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

		// Returns whether the text is on the clipboard now.
		public static bool SetText(string text)
		{
			if (string.IsNullOrEmpty(text))
				return false;

			if (SetTextOverride != null)
				return SetTextOverride(text);

			if defined(DOTNET && HOST_WINDOWS)
			{
				try
				{
					WinFormsClipboard.SetText(text);
					return true;
				}
				catch (Exception)
				{
					// Clipboard can be temporarily locked by another process.
				}
			}

			return false;
		}
	}
}
