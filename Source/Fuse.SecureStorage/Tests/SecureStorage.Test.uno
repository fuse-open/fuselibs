using Uno;
using Uno.Collections;
using Uno.IO;
using Uno.Testing;
using FuseTest;

namespace Fuse.SecureStorage.Test
{
	public class SecureStorageTest : TestBase
	{
		const string Prefix = "Fuse.SecureStorage.Test.";

		[Test]
		public void SetThenGetReturnsValue()
		{
			if (!IsSupported())
				return;

			var key = Prefix + "roundtrip";
			try
			{
				SecureStorage.Set(key, "s3cr3t");
				Assert.AreEqual("s3cr3t", SecureStorage.Get(key));
			}
			finally
			{
				SecureStorage.Remove(key);
			}
		}

		[Test]
		public void SetReplacesExistingValue()
		{
			if (!IsSupported())
				return;

			var key = Prefix + "replace";
			try
			{
				SecureStorage.Set(key, "first");
				SecureStorage.Set(key, "second");
				Assert.AreEqual("second", SecureStorage.Get(key));
			}
			finally
			{
				SecureStorage.Remove(key);
			}
		}

		[Test]
		public void GetReturnsNullWhenMissing()
		{
			if (!IsSupported())
				return;

			var key = Prefix + "missing";
			SecureStorage.Remove(key);
			Assert.AreEqual(null, SecureStorage.Get(key));
			Assert.IsFalse(SecureStorage.Contains(key));
		}

		[Test]
		public void RemoveReturnsWhetherAValueWasRemoved()
		{
			if (!IsSupported())
				return;

			var key = Prefix + "remove";
			SecureStorage.Set(key, "value");
			Assert.IsTrue(SecureStorage.Contains(key));
			Assert.IsTrue(SecureStorage.Remove(key));
			Assert.IsFalse(SecureStorage.Contains(key));
			Assert.IsFalse(SecureStorage.Remove(key));
			Assert.AreEqual(null, SecureStorage.Get(key));
		}

		[Test]
		public void GetKeysListsStoredKeys()
		{
			if (!IsSupported())
				return;

			var first = Prefix + "keys.first";
			var second = Prefix + "keys.second";
			try
			{
				SecureStorage.Set(first, "1");
				SecureStorage.Set(second, "2");

				var keys = SecureStorage.GetKeys();
				Assert.Contains(first, keys);
				Assert.Contains(second, keys);

				SecureStorage.Remove(first);
				Assert.IsFalse(IndexOf(SecureStorage.GetKeys(), first) != -1);
				Assert.Contains(second, SecureStorage.GetKeys());
			}
			finally
			{
				SecureStorage.Remove(first);
				SecureStorage.Remove(second);
			}
		}

		[Test]
		public void KeysAndValuesMayHoldAnyText()
		{
			if (!IsSupported())
				return;

			var keys = new string[]
			{
				Prefix + "with space",
				Prefix + "with\nline break",
				Prefix + "bl\u00e5b\u00e6rsyltet\u00f8y \u65e5\u672c\u8a9e",
				Prefix + "padding=="
			};
			var values = new string[]
			{
				"",
				" leading and trailing space ",
				"line one\nline two\r\nline three",
				"bl\u00e5b\u00e6rsyltet\u00f8y \u65e5\u672c\u8a9e \ud83d\ude00"
			};

			try
			{
				for (var i = 0; i < keys.Length; i++)
					SecureStorage.Set(keys[i], values[i]);

				for (var i = 0; i < keys.Length; i++)
				{
					Assert.AreEqual(values[i], SecureStorage.Get(keys[i]));
					Assert.IsTrue(SecureStorage.Contains(keys[i]));
					Assert.Contains(keys[i], SecureStorage.GetKeys());
				}
			}
			finally
			{
				for (var i = 0; i < keys.Length; i++)
					SecureStorage.Remove(keys[i]);
			}
		}

		[Test]
		public void LongValuesAreStored()
		{
			if (!IsSupported())
				return;

			var key = Prefix + "long";
			var chars = new char[16 * 1024];
			for (var i = 0; i < chars.Length; i++)
				chars[i] = (char) ('a' + i % 26);
			var value = new string(chars);
			try
			{
				SecureStorage.Set(key, value);
				Assert.AreEqual(value, SecureStorage.Get(key));
			}
			finally
			{
				SecureStorage.Remove(key);
			}
		}

		[Test]
		public void ClearRemovesAllValues()
		{
			if (!IsSupported())
				return;

			SecureStorage.Set(Prefix + "clear.first", "1");
			SecureStorage.Set(Prefix + "clear.second", "2");
			SecureStorage.Clear();

			Assert.AreEqual(0, SecureStorage.GetKeys().Length);
			Assert.AreEqual(null, SecureStorage.Get(Prefix + "clear.first"));
			Assert.AreEqual(null, SecureStorage.Get(Prefix + "clear.second"));

			// The storage is still usable after it was cleared
			SecureStorage.Set(Prefix + "clear.first", "3");
			Assert.AreEqual("3", SecureStorage.Get(Prefix + "clear.first"));
			SecureStorage.Clear();
		}

		[Test]
		public void InvalidArgumentsThrow()
		{
			Assert.Throws<ArgumentNullException>(SetNullKey);
			Assert.Throws<ArgumentException>(SetEmptyKey);
			Assert.Throws<ArgumentNullException>(SetNullValue);
			Assert.Throws<ArgumentNullException>(GetNullKey);
			Assert.Throws<ArgumentException>(GetEmptyKey);
			Assert.Throws<ArgumentNullException>(ContainsNullKey);
			Assert.Throws<ArgumentNullException>(RemoveNullKey);
		}

		[Test]
		public void UnsupportedPlatformsThrow()
		{
			if (SecureStorage.IsSupported)
				return;

			Assert.Throws<SecureStorageException>(SetValue);
			Assert.Throws<SecureStorageException>(GetValue);
			Assert.Throws<SecureStorageException>(ContainsValue);
			Assert.Throws<SecureStorageException>(RemoveValue);
			Assert.Throws<SecureStorageException>(GetKeys);
			Assert.Throws<SecureStorageException>(SecureStorage.Clear);
		}

		[Test]
		public void IsSupportedMatchesPlatform()
		{
			if defined(Android || iOS || (HOST_WINDOWS && DOTNET))
				Assert.IsTrue(SecureStorage.IsSupported);
			else
				Assert.IsFalse(SecureStorage.IsSupported);
		}

		[Test]
		extern(HOST_WINDOWS && DOTNET)
		public void ValuesAreNotWrittenAsPlainText()
		{
			var key = Prefix + "plaintext";
			var value = "correct horse battery staple";
			try
			{
				SecureStorage.Set(key, value);

				var contents = File.ReadAllText(WindowsSecureStorage.FilePath);
				Assert.IsFalse(contents.Contains(value));
				Assert.IsFalse(contents.Contains(Uno.Text.Base64.GetString(Uno.Text.Utf8.GetBytes(value))));
				Assert.AreEqual(value, SecureStorage.Get(key));
			}
			finally
			{
				SecureStorage.Remove(key);
			}
		}

		[Test]
		extern(HOST_WINDOWS && DOTNET)
		public void ValueMovedToAnotherKeyIsMissing()
		{
			var first = Prefix + "moved.first";
			var second = Prefix + "moved.second";
			var path = WindowsSecureStorage.FilePath;
			try
			{
				SecureStorage.Clear();
				SecureStorage.Set(first, "1");
				var firstLine = File.ReadAllText(path).Trim();
				SecureStorage.Clear();
				SecureStorage.Set(second, "2");
				var secondLine = File.ReadAllText(path).Trim();

				// Swap the protected values of the two entries
				var firstParts = firstLine.Split(' ');
				var secondParts = secondLine.Split(' ');
				Assert.AreEqual(2, firstParts.Length);
				Assert.AreEqual(2, secondParts.Length);
				File.WriteAllText(path,
					firstParts[0] + " " + secondParts[1] + "\n" +
					secondParts[0] + " " + firstParts[1] + "\n");

				Assert.AreEqual(null, SecureStorage.Get(first));
				Assert.AreEqual(null, SecureStorage.Get(second));
				Assert.IsFalse(SecureStorage.Contains(first));
				Assert.AreEqual(0, SecureStorage.GetKeys().Length);
			}
			finally
			{
				SecureStorage.Clear();
			}
		}

		[Test]
		extern(HOST_WINDOWS && DOTNET)
		public void DamagedFileIsRead()
		{
			var key = Prefix + "damaged";
			var path = WindowsSecureStorage.FilePath;
			try
			{
				SecureStorage.Clear();
				SecureStorage.Set(key, "value");
				File.WriteAllText(path, "not base64 at all\n\n" + File.ReadAllText(path) + "trailing-garbage");

				Assert.AreEqual("value", SecureStorage.Get(key));
				Assert.AreEqual(1, SecureStorage.GetKeys().Length);
			}
			finally
			{
				SecureStorage.Clear();
			}
		}

		[Test]
		public void ScriptModule()
		{
			new SecureStorageModule();
			var e = new UX.SecureStorageScript();
			using (var root = TestRootPanel.CreateWithChild(e))
			{
				root.StepFrameJS();
				e.CallTest.Perform();

				while (string.IsNullOrEmpty(e.output.Value))
					root.StepFrameJS();

				Assert.AreEqual("OK", e.output.Value);
			}
		}

		// The round-trip tests need a real backend. The behaviour without
		// one is covered by UnsupportedPlatformsThrow.
		static bool IsSupported()
		{
			return SecureStorage.IsSupported;
		}

		static int IndexOf(string[] keys, string key)
		{
			for (var i = 0; i < keys.Length; i++)
				if (keys[i] == key)
					return i;

			return -1;
		}

		void SetNullKey() { SecureStorage.Set(null, "value"); }
		void SetEmptyKey() { SecureStorage.Set("", "value"); }
		void SetNullValue() { SecureStorage.Set(Prefix + "null", null); }
		void GetNullKey() { SecureStorage.Get(null); }
		void GetEmptyKey() { SecureStorage.Get(""); }
		void ContainsNullKey() { SecureStorage.Contains(null); }
		void RemoveNullKey() { SecureStorage.Remove(null); }

		void SetValue() { SecureStorage.Set(Prefix + "unsupported", "value"); }
		void GetValue() { SecureStorage.Get(Prefix + "unsupported"); }
		void ContainsValue() { SecureStorage.Contains(Prefix + "unsupported"); }
		void RemoveValue() { SecureStorage.Remove(Prefix + "unsupported"); }
		void GetKeys() { SecureStorage.GetKeys(); }
	}
}
