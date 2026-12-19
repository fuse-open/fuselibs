using Uno;

namespace Fuse.SecureStorage
{
	/**
		Thrown when a @SecureStorage operation fails, or when secure storage
		is not available on the current platform.
	*/
	public sealed class SecureStorageException : Exception
	{
		public SecureStorageException(string message) : base(message) {}
	}

	/**
		Stores small secrets, such as access tokens, in the secure storage
		provided by the platform.

		Values are strings identified by a string key. The names of the keys
		are not treated as secret.

		* On iOS, values are stored as generic password items in the Keychain.
		* On Android, values are encrypted with an AES-256-GCM key held in the
		  Android Keystore. Android 6.0 (API level 23) or newer is required.
		* On Windows, .NET builds protect values with the Data Protection API
		  for the current user.
		* Other platforms have no backend. @IsSupported is `false` there and
		  all other members throw a @SecureStorageException.

		The methods are synchronous and thread-safe. They may block while the
		platform accesses its key store, so avoid calling them from code that
		must not stall, such as drawing or layout.

		JavaScript code can use the `FuseJS/SecureStorage` module instead.

		## Example

			if (SecureStorage.IsSupported)
			{
				SecureStorage.Set("token", "s3cr3t");
				var token = SecureStorage.Get("token");
			}
	*/
	public static class SecureStorage
	{
		static readonly object _mutex = new object();

		/**
			Whether secure storage is available on the current platform
			and device.
		*/
		public static bool IsSupported
		{
			get
			{
				if defined(Android)
					return AndroidSecureStorage.IsSupported;
				else if defined(iOS)
					return true;
				else if defined(HOST_WINDOWS && DOTNET)
					return true;
				else
					return false;
			}
		}

		/**
			Stores `value` under `key`, replacing any existing value.
		*/
		public static void Set(string key, string value)
		{
			ValidateKey(key);
			if (value == null)
				throw new ArgumentNullException(nameof(value));

			lock (_mutex)
			{
				if defined(Android)
					AndroidSecureStorage.Set(key, value);
				else if defined(iOS)
					IOSSecureStorage.Set(key, value);
				else if defined(HOST_WINDOWS && DOTNET)
					WindowsSecureStorage.Set(key, value);
				else
					throw NotSupported();
			}
		}

		/**
			Returns the value stored under `key`, or `null` if there is none.

			A value that can no longer be decrypted, for example because the
			app data was restored on another device, is reported as missing.
		*/
		public static string Get(string key)
		{
			ValidateKey(key);

			lock (_mutex)
			{
				if defined(Android)
					return AndroidSecureStorage.Get(key);
				else if defined(iOS)
					return IOSSecureStorage.Get(key);
				else if defined(HOST_WINDOWS && DOTNET)
					return WindowsSecureStorage.Get(key);
				else
					throw NotSupported();
			}
		}

		/**
			Returns whether a readable value is stored under `key`.
		*/
		public static bool Contains(string key)
		{
			ValidateKey(key);

			lock (_mutex)
			{
				if defined(Android)
					return AndroidSecureStorage.Get(key) != null;
				else if defined(iOS)
					return IOSSecureStorage.Contains(key);
				else if defined(HOST_WINDOWS && DOTNET)
					return WindowsSecureStorage.Get(key) != null;
				else
					throw NotSupported();
			}
		}

		/**
			Removes the value stored under `key`.

			Returns `true` if an entry was removed, or `false` if there was
			nothing stored under `key`.
		*/
		public static bool Remove(string key)
		{
			ValidateKey(key);

			lock (_mutex)
			{
				if defined(Android)
					return AndroidSecureStorage.Remove(key);
				else if defined(iOS)
					return IOSSecureStorage.Remove(key);
				else if defined(HOST_WINDOWS && DOTNET)
					return WindowsSecureStorage.Remove(key);
				else
					throw NotSupported();
			}
		}

		/**
			Returns the keys that have a readable value, in no particular
			order.
		*/
		public static string[] GetKeys()
		{
			lock (_mutex)
			{
				if defined(Android)
					return AndroidSecureStorage.GetKeys();
				else if defined(iOS)
					return IOSSecureStorage.GetKeys();
				else if defined(HOST_WINDOWS && DOTNET)
					return WindowsSecureStorage.GetKeys();
				else
					throw NotSupported();
			}
		}

		/**
			Removes all values stored by the app through this class.
		*/
		public static void Clear()
		{
			lock (_mutex)
			{
				if defined(Android)
					AndroidSecureStorage.Clear();
				else if defined(iOS)
					IOSSecureStorage.Clear();
				else if defined(HOST_WINDOWS && DOTNET)
					WindowsSecureStorage.Clear();
				else
					throw NotSupported();
			}
		}

		static void ValidateKey(string key)
		{
			if (key == null)
				throw new ArgumentNullException(nameof(key));
			if (key.Length == 0)
				throw new ArgumentException("The key must not be empty", nameof(key));
		}

		static Exception NotSupported()
		{
			return new SecureStorageException("SecureStorage is not supported on this platform");
		}
	}
}
