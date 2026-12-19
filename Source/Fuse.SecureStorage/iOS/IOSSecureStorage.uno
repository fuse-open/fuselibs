using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.SecureStorage
{
	/*
		Stores each value as a generic password item in the Keychain. The
		service of the items is the bundle identifier followed by
		".securestorage", and the key is the account. The service is not
		the bare bundle identifier, so that listing and clearing only
		touch the items stored by this class.

		The items can be read after the device has been unlocked once since
		it was started, and they do not leave the device in backups or
		through iCloud Keychain.
	*/
	[Require("xcode.framework", "Security")]
	[ForeignInclude(Language.ObjC, "Security/Security.h")]
	extern(iOS) internal class IOSSecureStorage
	{
		const int StatusSuccess = 0;
		const int StatusItemNotFound = -25300;

		string _value;
		readonly List<string> _keys = new List<string>();

		public static void Set(string key, string value)
		{
			Check(WriteItem(NewQuery(key), value));
		}

		public static string Get(string key)
		{
			var self = new IOSSecureStorage();
			var status = ReadItem(NewQuery(key), self.OnValue);
			if (status == StatusItemNotFound)
				return null;

			Check(status);
			return self._value;
		}

		public static bool Contains(string key)
		{
			var status = FindItem(NewQuery(key));
			if (status == StatusItemNotFound)
				return false;

			Check(status);
			return true;
		}

		public static bool Remove(string key)
		{
			var status = DeleteItems(NewQuery(key));
			if (status == StatusItemNotFound)
				return false;

			Check(status);
			return true;
		}

		public static string[] GetKeys()
		{
			var self = new IOSSecureStorage();
			var status = ListItems(NewQuery(null), self.OnKey);
			if (status != StatusItemNotFound)
				Check(status);

			return self._keys.ToArray();
		}

		public static void Clear()
		{
			var status = DeleteItems(NewQuery(null));
			if (status != StatusItemNotFound)
				Check(status);
		}

		void OnValue(string value)
		{
			_value = value;
		}

		void OnKey(string key)
		{
			_keys.Add(key);
		}

		static void Check(int status)
		{
			if (status != StatusSuccess)
				throw new SecureStorageException("Keychain error " + status + ": " + Describe(status));
		}

		// Matches the item stored under 'key', or all items stored by this
		// class if 'key' is null.
		[Foreign(Language.ObjC)]
		static ObjC.Object NewQuery(string key)
		@{
			NSString* bundle = [[NSBundle mainBundle] bundleIdentifier];
			NSString* service = bundle != nil
				? [bundle stringByAppendingString:@".securestorage"]
				: @"com.fuse.securestorage";
			NSMutableDictionary* query = [NSMutableDictionary dictionary];
			query[(__bridge id)kSecClass] = (__bridge id)kSecClassGenericPassword;
			query[(__bridge id)kSecAttrService] = service;
			if (key != nil)
				query[(__bridge id)kSecAttrAccount] = key;
			return query;
		@}

		[Foreign(Language.ObjC)]
		static int WriteItem(ObjC.Object queryHandle, string value)
		@{
			NSDictionary* query = (NSDictionary*)queryHandle;
			NSMutableDictionary* attributes = [NSMutableDictionary dictionary];
			attributes[(__bridge id)kSecValueData] = [value dataUsingEncoding:NSUTF8StringEncoding];
			attributes[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;

			// Update the item if it exists, otherwise add it
			OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)attributes);
			if (status == errSecItemNotFound)
			{
				NSMutableDictionary* item = [query mutableCopy];
				[item addEntriesFromDictionary:attributes];
				status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);

				// The item was added by someone else in the meantime
				if (status == errSecDuplicateItem)
					status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)attributes);
			}
			return (int)status;
		@}

		[Foreign(Language.ObjC)]
		static int ReadItem(ObjC.Object queryHandle, Action<string> onValue)
		@{
			NSMutableDictionary* query = [(NSDictionary*)queryHandle mutableCopy];
			query[(__bridge id)kSecReturnData] = (__bridge id)kCFBooleanTrue;
			query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;

			CFTypeRef result = NULL;
			OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
			if (status != errSecSuccess)
				return (int)status;

			NSData* data = (__bridge_transfer NSData*)result;
			NSString* value = data != nil
				? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]
				: @"";
			if (value == nil)
				return (int)errSecDecode;

			onValue(value);
			return (int)errSecSuccess;
		@}

		[Foreign(Language.ObjC)]
		static int FindItem(ObjC.Object queryHandle)
		@{
			NSMutableDictionary* query = [(NSDictionary*)queryHandle mutableCopy];
			query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
			return (int)SecItemCopyMatching((__bridge CFDictionaryRef)query, NULL);
		@}

		[Foreign(Language.ObjC)]
		static int ListItems(ObjC.Object queryHandle, Action<string> onKey)
		@{
			NSMutableDictionary* query = [(NSDictionary*)queryHandle mutableCopy];
			query[(__bridge id)kSecReturnAttributes] = (__bridge id)kCFBooleanTrue;
			query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitAll;

			CFTypeRef result = NULL;
			OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
			if (status != errSecSuccess)
				return (int)status;

			NSArray* items = (__bridge_transfer NSArray*)result;
			for (NSDictionary* item in items)
			{
				id account = item[(__bridge id)kSecAttrAccount];
				if ([account isKindOfClass:[NSString class]])
					onKey((NSString*)account);
			}
			return (int)errSecSuccess;
		@}

		[Foreign(Language.ObjC)]
		static int DeleteItems(ObjC.Object queryHandle)
		@{
			NSDictionary* query = (NSDictionary*)queryHandle;
			return (int)SecItemDelete((__bridge CFDictionaryRef)query);
		@}

		[Foreign(Language.ObjC)]
		static string Describe(int status)
		@{
			NSString* message = nil;
			if (@available(iOS 11.3, *))
				message = (__bridge_transfer NSString*)SecCopyErrorMessageString((OSStatus)status, NULL);
			return message != nil ? message : @"Unknown error";
		@}
	}
}
