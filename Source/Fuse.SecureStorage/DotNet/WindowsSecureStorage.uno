using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Uno.IO;
using Uno.Text;

namespace Fuse.SecureStorage
{
	[DotNetType("System.Security.Cryptography.DataProtectionScope")]
	extern(HOST_WINDOWS && DOTNET) internal enum DataProtectionScope
	{
		CurrentUser = 0,
		LocalMachine = 1
	}

	[DotNetType("System.Security.Cryptography.ProtectedData")]
	extern(HOST_WINDOWS && DOTNET) internal static class ProtectedData
	{
		public static extern byte[] Protect(byte[] userData, byte[] optionalEntropy, DataProtectionScope scope);
		public static extern byte[] Unprotect(byte[] encryptedData, byte[] optionalEntropy, DataProtectionScope scope);
	}

	/*
		Protects each value with the Windows Data Protection API for the
		current user, and keeps the protected values in a file in the local
		application data folder.

		The file has one line per entry, holding the Base64 encoded key and
		the Base64 encoded protected value, separated by a space.
	*/
	extern(HOST_WINDOWS && DOTNET) internal static class WindowsSecureStorage
	{
		const string FileName = "SecureStorage.dat";

		internal static string FilePath
		{
			get
			{
				string folder = @(project.name);
				return Path.Combine(Path.Combine(Directory.GetUserDirectory(UserDirectory.Data), folder), FileName);
			}
		}

		public static void Set(string key, string value)
		{
			var entries = Load();
			var data = ProtectedData.Protect(Utf8.GetBytes(value), GetEntropy(key), DataProtectionScope.CurrentUser);
			entries[key] = Base64.GetString(data);
			Save(entries);
		}

		public static string Get(string key)
		{
			return Read(Load(), key);
		}

		public static bool Remove(string key)
		{
			var entries = Load();
			if (!entries.Remove(key))
				return false;

			Save(entries);
			return true;
		}

		public static string[] GetKeys()
		{
			var entries = Load();
			var keys = new List<string>();
			foreach (var entry in entries)
				if (Read(entries, entry.Key) != null)
					keys.Add(entry.Key);

			return keys.ToArray();
		}

		public static void Clear()
		{
			var path = FilePath;
			if (File.Exists(path))
				File.Delete(path);
		}

		// Returns null for a missing entry, and for an entry that can not be
		// unprotected, such as one copied from another user or machine.
		static string Read(Dictionary<string, string> entries, string key)
		{
			string data;
			if (!entries.TryGetValue(key, out data))
				return null;

			try
			{
				var value = ProtectedData.Unprotect(Base64.GetBytes(data), GetEntropy(key), DataProtectionScope.CurrentUser);
				return Utf8.GetString(value);
			}
			catch (Exception e)
			{
				return null;
			}
		}

		// Ties a protected value to its key, so a value does not unprotect
		// if it is moved to another entry in the file.
		static byte[] GetEntropy(string key)
		{
			return Utf8.GetBytes("Fuse.SecureStorage:" + key);
		}

		static Dictionary<string, string> Load()
		{
			var entries = new Dictionary<string, string>();
			var path = FilePath;
			if (!File.Exists(path))
				return entries;

			foreach (var rawLine in File.ReadAllText(path).Split('\n'))
			{
				var line = rawLine.Trim();
				var separator = line.IndexOf(' ');
				if (separator <= 0)
					continue;

				try
				{
					var key = Utf8.GetString(Base64.GetBytes(line.Substring(0, separator)));
					entries[key] = line.Substring(separator + 1);
				}
				catch (Exception e)
				{
					// Skip lines that are not well-formed
				}
			}

			return entries;
		}

		static void Save(Dictionary<string, string> entries)
		{
			if (entries.Count == 0)
			{
				Clear();
				return;
			}

			var path = FilePath;
			var folder = Path.GetDirectoryName(path);
			if (!Directory.Exists(folder))
				Directory.CreateDirectory(folder);

			var text = new StringBuilder();
			foreach (var entry in entries)
			{
				text.Append(Base64.GetString(Utf8.GetBytes(entry.Key)));
				text.Append(" ");
				text.Append(entry.Value);
				text.Append("\n");
			}

			// Write to a temporary file first, so a failed write does not
			// leave a truncated file behind.
			var temp = path + ".tmp";
			File.WriteAllText(temp, text.ToString());
			if (File.Exists(path))
				File.Delete(path);
			File.Move(temp, path);
		}
	}
}
