using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.SecureStorage
{
	[ForeignInclude(Language.Java, "com.fuse.Activity", "com.fuse.securestorage.SecureStore")]
	extern(Android) internal class AndroidSecureStorage
	{
		string _error;
		readonly List<string> _keys = new List<string>();

		AndroidSecureStorage()
		{
			if (!IsSupported)
				throw new SecureStorageException("SecureStorage requires Android 6.0 (API level 23) or newer");
		}

		public static bool IsSupported
		{
			get { return GetIsSupported(); }
		}

		public static void Set(string key, string value)
		{
			var self = new AndroidSecureStorage();
			Set(key, value, self.OnError);
			self.ThrowOnError();
		}

		public static string Get(string key)
		{
			var self = new AndroidSecureStorage();
			var value = Get(key, self.OnError);
			self.ThrowOnError();
			return value;
		}

		public static bool Remove(string key)
		{
			var self = new AndroidSecureStorage();
			var removed = Remove(key, self.OnError);
			self.ThrowOnError();
			return removed;
		}

		public static string[] GetKeys()
		{
			var self = new AndroidSecureStorage();
			GetKeys(self.OnKey, self.OnError);
			self.ThrowOnError();
			return self._keys.ToArray();
		}

		public static void Clear()
		{
			var self = new AndroidSecureStorage();
			Clear(self.OnError);
			self.ThrowOnError();
		}

		void OnKey(string key)
		{
			_keys.Add(key);
		}

		void OnError(string message)
		{
			_error = message;
		}

		void ThrowOnError()
		{
			if (_error != null)
				throw new SecureStorageException(_error);
		}

		[Foreign(Language.Java)]
		static bool GetIsSupported()
		@{
			return SecureStore.isSupported();
		@}

		[Foreign(Language.Java)]
		static void Set(string key, string value, Action<string> onError)
		@{
			try
			{
				SecureStore.set(Activity.getRootActivity(), key, value);
			}
			catch (Throwable e)
			{
				onError.run(SecureStore.describe(e));
			}
		@}

		[Foreign(Language.Java)]
		static string Get(string key, Action<string> onError)
		@{
			try
			{
				return SecureStore.get(Activity.getRootActivity(), key);
			}
			catch (Throwable e)
			{
				onError.run(SecureStore.describe(e));
				return null;
			}
		@}

		[Foreign(Language.Java)]
		static bool Remove(string key, Action<string> onError)
		@{
			try
			{
				return SecureStore.remove(Activity.getRootActivity(), key);
			}
			catch (Throwable e)
			{
				onError.run(SecureStore.describe(e));
				return false;
			}
		@}

		[Foreign(Language.Java)]
		static void GetKeys(Action<string> onKey, Action<string> onError)
		@{
			try
			{
				for (String key : SecureStore.keys(Activity.getRootActivity()))
					onKey.run(key);
			}
			catch (Throwable e)
			{
				onError.run(SecureStore.describe(e));
			}
		@}

		[Foreign(Language.Java)]
		static void Clear(Action<string> onError)
		@{
			try
			{
				SecureStore.clear(Activity.getRootActivity());
			}
			catch (Throwable e)
			{
				onError.run(SecureStore.describe(e));
			}
		@}
	}
}
