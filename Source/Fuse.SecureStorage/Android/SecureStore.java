package com.fuse.securestorage;

import android.annotation.TargetApi;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyPermanentlyInvalidatedException;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.Key;
import java.security.KeyStore;
import java.util.ArrayList;

import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * Stores string values in a private SharedPreferences file, encrypted with
 * an AES-256-GCM key that is generated and held in the Android Keystore.
 *
 * Each stored value is the Base64 encoding of
 *
 *     version (1 byte) | IV length (1 byte) | IV | ciphertext and tag
 *
 * The name of the entry is authenticated together with the value, so a
 * value does not decrypt if it is moved to another entry.
 *
 * Keystore AES keys need API level 23. Callers must check isSupported()
 * before using any other method.
 */
public final class SecureStore
{
	static final String KEYSTORE = "AndroidKeyStore";
	static final String KEY_ALIAS = "com.fuse.securestorage.key";
	static final String PREFERENCES = "com.fuse.securestorage";
	static final String TRANSFORMATION = "AES/GCM/NoPadding";
	static final byte VERSION = 1;
	static final int HEADER_LENGTH = 2;
	static final int TAG_LENGTH = 16;

	private SecureStore() {}

	public static boolean isSupported()
	{
		return Build.VERSION.SDK_INT >= Build.VERSION_CODES.M;
	}

	public static synchronized void set(Context context, String name, String value) throws GeneralSecurityException, IOException
	{
		String data = Crypto.encrypt(name, value);
		if (!preferences(context).edit().putString(name, data).commit())
			throw new IOException("Unable to write to secure storage");
	}

	/** Returns null if there is no value, or if the value can not be decrypted. */
	public static synchronized String get(Context context, String name) throws GeneralSecurityException, IOException
	{
		SharedPreferences preferences = preferences(context);
		if (!preferences.contains(name))
			return null;

		return Crypto.decrypt(preferences, Crypto.loadKey(), name);
	}

	public static synchronized boolean remove(Context context, String name) throws IOException
	{
		SharedPreferences preferences = preferences(context);
		if (!preferences.contains(name))
			return false;

		if (!preferences.edit().remove(name).commit())
			throw new IOException("Unable to write to secure storage");

		return true;
	}

	/** Returns the names of the entries that have a readable value. */
	public static synchronized String[] keys(Context context) throws GeneralSecurityException, IOException
	{
		SharedPreferences preferences = preferences(context);
		ArrayList<String> names = new ArrayList<String>();
		SecretKey key = Crypto.loadKey();
		for (String name : preferences.getAll().keySet())
			if (Crypto.decrypt(preferences, key, name) != null)
				names.add(name);

		return names.toArray(new String[0]);
	}

	/** Removes all entries, and the key that encrypted them. */
	public static synchronized void clear(Context context) throws GeneralSecurityException, IOException
	{
		if (!preferences(context).edit().clear().commit())
			throw new IOException("Unable to write to secure storage");

		Crypto.deleteKey();
	}

	public static String describe(Throwable e)
	{
		String message = e.getMessage();
		String name = e.getClass().getSimpleName();
		return message != null && message.length() > 0
			? name + ": " + message
			: name;
	}

	static SharedPreferences preferences(Context context)
	{
		return context.getApplicationContext().getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE);
	}

	// Kept in a class of its own, so the Keystore classes that were added
	// in API level 23 are not loaded on older versions of Android.
	@TargetApi(Build.VERSION_CODES.M)
	static final class Crypto
	{
		static KeyStore keyStore() throws GeneralSecurityException, IOException
		{
			KeyStore keyStore = KeyStore.getInstance(KEYSTORE);
			keyStore.load(null);
			return keyStore;
		}

		/** Returns null if the key does not exist. */
		static SecretKey loadKey() throws GeneralSecurityException, IOException
		{
			Key key = keyStore().getKey(KEY_ALIAS, null);
			return key instanceof SecretKey ? (SecretKey) key : null;
		}

		static SecretKey createKey() throws GeneralSecurityException
		{
			KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE);
			generator.init(new KeyGenParameterSpec.Builder(KEY_ALIAS,
					KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
				.setBlockModes(KeyProperties.BLOCK_MODE_GCM)
				.setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
				.setKeySize(256)
				.build());
			return generator.generateKey();
		}

		static void deleteKey() throws GeneralSecurityException, IOException
		{
			KeyStore keyStore = keyStore();
			if (keyStore.containsAlias(KEY_ALIAS))
				keyStore.deleteEntry(KEY_ALIAS);
		}

		static String encrypt(String name, String value) throws GeneralSecurityException, IOException
		{
			SecretKey key = loadKey();
			if (key != null)
			{
				try
				{
					return encrypt(key, name, value);
				}
				catch (KeyPermanentlyInvalidatedException e)
				{
					// The key can never be used again, so replace it. Values
					// encrypted with the old key are lost.
					deleteKey();
				}
			}

			return encrypt(createKey(), name, value);
		}

		static String encrypt(SecretKey key, String name, String value) throws GeneralSecurityException
		{
			// The Keystore generates a random IV for each encryption
			Cipher cipher = Cipher.getInstance(TRANSFORMATION);
			cipher.init(Cipher.ENCRYPT_MODE, key);
			byte[] iv = cipher.getIV();
			if (iv == null || iv.length == 0 || iv.length > 255)
				throw new GeneralSecurityException("The Keystore did not provide a usable IV");

			cipher.updateAAD(name.getBytes(StandardCharsets.UTF_8));
			byte[] encrypted = cipher.doFinal(value.getBytes(StandardCharsets.UTF_8));

			byte[] data = new byte[HEADER_LENGTH + iv.length + encrypted.length];
			data[0] = VERSION;
			data[1] = (byte) iv.length;
			System.arraycopy(iv, 0, data, HEADER_LENGTH, iv.length);
			System.arraycopy(encrypted, 0, data, HEADER_LENGTH + iv.length, encrypted.length);
			return Base64.encodeToString(data, Base64.NO_WRAP);
		}

		/**
		 * Returns null if the entry does not exist or can not be decrypted.
		 *
		 * The key is missing after the app data is restored from a backup
		 * on another device, because Keystore keys never leave the device.
		 */
		static String decrypt(SharedPreferences preferences, SecretKey key, String name) throws GeneralSecurityException
		{
			byte[] data = decode(preferences, name);
			if (data == null || key == null)
				return null;

			int ivLength = data[1] & 0xff;
			int offset = HEADER_LENGTH + ivLength;
			if (data[0] != VERSION || ivLength == 0 || data.length < offset + TAG_LENGTH)
				return null;

			try
			{
				Cipher cipher = Cipher.getInstance(TRANSFORMATION);
				cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(TAG_LENGTH * 8, data, HEADER_LENGTH, ivLength));
				cipher.updateAAD(name.getBytes(StandardCharsets.UTF_8));
				byte[] value = cipher.doFinal(data, offset, data.length - offset);
				return new String(value, StandardCharsets.UTF_8);
			}
			catch (AEADBadTagException e)
			{
				// Encrypted with a key that no longer exists, or modified.
				// The value is lost, so drop the entry.
				preferences.edit().remove(name).commit();
				return null;
			}
			catch (KeyPermanentlyInvalidatedException e)
			{
				return null;
			}
		}

		static byte[] decode(SharedPreferences preferences, String name)
		{
			try
			{
				String data = preferences.getString(name, null);
				if (data == null)
					return null;

				byte[] decoded = Base64.decode(data, Base64.NO_WRAP);
				return decoded.length >= HEADER_LENGTH ? decoded : null;
			}
			catch (ClassCastException e)
			{
				return null;
			}
			catch (IllegalArgumentException e)
			{
				return null;
			}
		}
	}
}
