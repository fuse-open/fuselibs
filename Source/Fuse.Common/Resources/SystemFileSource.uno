using Uno.UX;
using Uno.IO;

namespace Fuse.Resources
{
	internal sealed class SystemFileSource : FileSource
	{
		readonly string _path;

		public SystemFileSource(string file)
			: base(file)
		{
			_path = file;
		}

		internal SystemFileSource(string name, string path)
			: base(name)
		{
			_path = path ?? name;
		}

		public override Stream OpenRead()
		{
			return File.OpenRead(_path);
		}

		public override byte[] ReadAllBytes()
		{
			using (var stream = OpenRead())
			{
				var result = new byte[(int)stream.Length];
				int read = 0;
				while (read < result.Length)
				{
					var n = stream.Read(result, read, result.Length - read);
					if (n <= 0)
						throw new IOException("Unexpected end of file: " + Name);
					read += n;
				}
				return result;
			}
		}

		public override string ReadAllText()
		{
			using (var stream = OpenRead())
				return new StreamReader(stream).ReadToEnd();
		}
	}
}
