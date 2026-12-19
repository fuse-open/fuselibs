using Uno;
using Uno.Threading;
using Uno.UX;
using Fuse.Scripting;

namespace Fuse.SecureStorage
{
	[UXGlobalModule]
	/**
		@scriptmodule FuseJS/SecureStorage

		Stores small secrets, such as access tokens and passwords, in the secure storage provided by the platform.

		Values are strings, identified by a string key. All functions return a promise, which is rejected with an error message if the operation fails.

		* On iOS, values are stored as generic password items in the Keychain. They can be read after the device has been unlocked once since it was started, and they are not included in backups that are restored on another device.
		* On Android, values are encrypted with an AES-256-GCM key that is held in the Android Keystore, and saved in a private preferences file. Android 6.0 (API level 23) or newer is required.
		* On Windows, apps built for .NET protect the values with the Data Protection API for the current user.
		* Other platforms have no secure storage. There, `isSupported` is `false` and all functions return a rejected promise.

		The names of the keys are not treated as secret, and may be stored as plain text.

		Values are tied to the device, and are not carried over when the app data is restored on another device. A value that can no longer be decrypted is reported as missing, so be prepared to ask the user to sign in again.

		You need to add a reference to `"Fuse.SecureStorage"` in your project file to use this feature.

		## Example

		```js
			var SecureStorage = require("FuseJS/SecureStorage");

			SecureStorage.set("token", "s3cr3t")
				.then(function() {
					return SecureStorage.get("token");
				})
				.then(function(token) {
					console.log("The stored token is " + token);
				})
				.catch(function(error) {
					console.log("Secure storage failed: " + error);
				});
		```
	*/
	public sealed class SecureStorageModule : NativeModule
	{
		static readonly SecureStorageModule _instance;

		public SecureStorageModule()
		{
			if (_instance != null) return;
			Resource.SetGlobalKey(_instance = this, "FuseJS/SecureStorage");

			AddMember(new NativeProperty<bool, bool>("isSupported", GetIsSupported));
			AddMember(new NativePromise<object, object>("set", (FutureFactory2<object>)Set));
			AddMember(new NativePromise<string, string>("get", Get));
			AddMember(new NativePromise<bool, bool>("has", Has));
			AddMember(new NativePromise<bool, bool>("remove", Remove));
			AddMember(new NativePromise<string[], Scripting.Array>("keys", Keys, ToScriptingArray));
			AddMember(new NativePromise<object, object>("clear", (FutureFactory2<object>)Clear));
		}

		/**
			@scriptproperty isSupported

			`true` if secure storage is available on the current platform and device, otherwise `false`.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				if (!SecureStorage.isSupported) {
					console.log("Secure storage is not available");
				}
			```
		*/
		static bool GetIsSupported()
		{
			return SecureStorage.IsSupported;
		}

		/**
			@scriptmethod set(key, value)
			@param key (String) The name to store the value under
			@param value (String) The value to store
			@return (Promise) A promise that resolves when the value has been stored.

			Stores a value, replacing any value that is already stored under the same key.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.set("token", "s3cr3t")
					.then(function() {
						console.log("Stored the token");
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<object> Set(Context context, object[] args)
		{
			return Promise<object>.Run(new Operation(args).Set);
		}

		/**
			@scriptmethod get(key)
			@param key (String) The name of the value to read
			@return (Promise) A promise of the stored value, or of `null` if there is no value stored under the key.

			Reads a stored value.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.get("token")
					.then(function(token) {
						if (token === null) {
							console.log("No token is stored");
						}
						else {
							console.log("The stored token is " + token);
						}
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<string> Get(Context context, object[] args)
		{
			return Promise<string>.Run(new Operation(args).Get);
		}

		/**
			@scriptmethod has(key)
			@param key (String) The name of the value to look for
			@return (Promise) A promise of a boolean, which is `true` if a value is stored under the key.

			Checks whether a value is stored under a key.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.has("token")
					.then(function(exists) {
						console.log(exists ? "Signed in" : "Signed out");
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<bool> Has(Context context, object[] args)
		{
			return Promise<bool>.Run(new Operation(args).Has);
		}

		/**
			@scriptmethod remove(key)
			@param key (String) The name of the value to remove
			@return (Promise) A promise of a boolean, which is `true` if a value was removed, or `false` if nothing was stored under the key.

			Removes a stored value.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.remove("token")
					.then(function(removed) {
						console.log(removed ? "Removed the token" : "There was no token");
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<bool> Remove(Context context, object[] args)
		{
			return Promise<bool>.Run(new Operation(args).Remove);
		}

		/**
			@scriptmethod keys()
			@return (Promise) A promise of an array with the keys that have a stored value, in no particular order.

			Lists the keys of the stored values.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.keys()
					.then(function(keys) {
						keys.forEach(function(key) {
							console.log(key);
						});
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<string[]> Keys(Context context, object[] args)
		{
			return Promise<string[]>.Run(new Operation(args).Keys);
		}

		/**
			@scriptmethod clear()
			@return (Promise) A promise that resolves when the values have been removed.

			Removes all values stored by the app through this module.

			```js
				var SecureStorage = require("FuseJS/SecureStorage");

				SecureStorage.clear()
					.then(function() {
						console.log("Removed all stored values");
					}, function(error) {
						console.log(error);
					});
			```
		*/
		static Future<object> Clear(Context context, object[] args)
		{
			return Promise<object>.Run(new Operation(args).Clear);
		}

		static Scripting.Array ToScriptingArray(Context context, string[] keys)
		{
			var values = new object[keys.Length];
			for (var i = 0; i < keys.Length; i++)
				values[i] = keys[i];

			return context.NewArray(values);
		}

		// Holds the arguments of a call, and runs it on a worker thread, so
		// the platform key store does not block the JavaScript thread.
		class Operation
		{
			readonly string _key;
			readonly string _value;

			public Operation(object[] args)
			{
				_key = args.Length > 0 ? args[0] as string : null;
				_value = args.Length > 1 ? args[1] as string : null;
			}

			string Key
			{
				get
				{
					if (string.IsNullOrEmpty(_key))
						throw new SecureStorageException("The key must be a non-empty string");

					return _key;
				}
			}

			public object Set()
			{
				if (_value == null)
					throw new SecureStorageException("The value must be a string");

				SecureStorage.Set(Key, _value);
				return null;
			}

			public string Get()
			{
				return SecureStorage.Get(Key);
			}

			public bool Has()
			{
				return SecureStorage.Contains(Key);
			}

			public bool Remove()
			{
				return SecureStorage.Remove(Key);
			}

			public string[] Keys()
			{
				return SecureStorage.GetKeys();
			}

			public object Clear()
			{
				SecureStorage.Clear();
				return null;
			}
		}
	}
}
