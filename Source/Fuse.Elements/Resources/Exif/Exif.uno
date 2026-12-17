using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Resources.Exif
{
	/** ImageOrientation is used to indicate the orientation of an image.
		The enum describes a transformation containing a vertical flip (if the FlipVertical flag is active), and then a rotation (if one of the rotation flags is active).
		Note that the flip should be applied before the rotation.
	 */
	[Flags]
	public enum ImageOrientation
	{
		Identity = 0,
		Rotate90 = 1 << 0,
		Rotate180 = 1 << 1,
		Rotate270 = Rotate90 | Rotate180,
		FlipVertical = 1 << 2,
	}

	public struct ExifData
	{
		public readonly ImageOrientation Orientation;

		public static ExifData FromByteArray(byte[] buffer)
		{
			if defined(Android)
				return ExifAndroidImpl.FromByteArray(buffer);
			if defined(iOS)
				return ExifIOSImpl.FromByteArray(buffer);
			if defined(DotNet)
				return ExifDotNetImpl.FromByteArray(buffer);
			else
				return default(ExifData);
		}

		internal static extern(Android) ExifData FromAndroidInputStream(Java.Object stream)
		{
			return ExifAndroidImpl.FromInputStream(stream);
		}

		internal ExifData(int orientation)
		{
			if (orientation < 0)
			{
				// No Exif orientation chunk
				Orientation = ImageOrientation.Identity;
				return;
			}

			switch (orientation)
			{
				case 1: Orientation = ImageOrientation.Identity; break;
				case 2: Orientation = ImageOrientation.FlipVertical | ImageOrientation.Rotate180; break;
				case 3: Orientation = ImageOrientation.Rotate180; break;
				case 4: Orientation = ImageOrientation.FlipVertical; break;
				case 5: Orientation = ImageOrientation.FlipVertical | ImageOrientation.Rotate270; break;
				case 6: Orientation = ImageOrientation.Rotate90; break;
				case 7: Orientation = ImageOrientation.FlipVertical | ImageOrientation.Rotate90; break;
				case 8: Orientation = ImageOrientation.Rotate270; break;

				default:
					Fuse.Diagnostics.InternalError(string.Format("Reserved Exif orientation {0}, assuming identity", orientation));
					Orientation = ImageOrientation.Identity;
					break;
			}
		}
	}

	extern(DOTNET) static class ExifDotNetImpl
	{
		const int OrientationTagId = 0x0112; // 274, as defined by the EXIF 2.2 spec (page 16)
		const int TiffTypeShort = 3;

		internal static ExifData FromByteArray(byte[] bytes)
		{
			return new ExifData(GetOrientation(bytes));
		}

		static int GetOrientation(byte[] bytes)
		{
			if (bytes == null || bytes.Length < 4)
				return -1;

			// JPEG SOI marker (0xFF 0xD8)
			if (bytes[0] != 0xFF || bytes[1] != 0xD8)
				return -1;

			int pos = 2;
			while (pos < bytes.Length)
			{
				// Every JPEG marker begins with 0xFF (optionally preceded by 0xFF fill bytes)
				if (bytes[pos] != 0xFF)
					return -1;

				while (pos < bytes.Length && bytes[pos] == 0xFF)
					pos++;

				if (pos >= bytes.Length)
					return -1;

				byte marker = bytes[pos++];

				// Stop at EOI (0xD9) or Start of Scan (0xDA)
				if (marker == 0xD9 || marker == 0xDA)
					return -1;

				// Standalone zero-length markers: TEM (0x01) and RST0..RST7 / SOI (0xD0..0xD8)
				if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8))
					continue;

				// 0xFF 0x00 is byte-stuffing inside entropy-coded data, invalid as a header marker
				if (marker == 0x00)
					return -1;

				// Variable-length segment: 2-byte big-endian length (inclusive of the 2 length bytes)
				if (pos > bytes.Length - 2)
					return -1;

				int segmentLength = ((int)bytes[pos] << 8) | (int)bytes[pos + 1];
				if (segmentLength < 2)
					return -1;

				int payloadStart = pos + 2;
				int payloadLength = segmentLength - 2;
				if (payloadLength > bytes.Length - payloadStart)
					return -1;

				// APP1 (0xE1) with "Exif\0\0" identifier (skips non-Exif APP1 such as XMP)
				if (marker == 0xE1 && HasExifPrefix(bytes, payloadStart, payloadLength))
				{
					int orientation = ParseTiffOrientation(bytes, payloadStart + 6, payloadLength - 6);
					if (orientation >= 0)
						return orientation;
				}

				pos = payloadStart + payloadLength;
			}

			return -1;
		}

		static bool HasExifPrefix(byte[] bytes, int offset, int length)
		{
			return length >= 6
				&& bytes[offset] == 0x45     // 'E'
				&& bytes[offset + 1] == 0x78 // 'x'
				&& bytes[offset + 2] == 0x69 // 'i'
				&& bytes[offset + 3] == 0x66 // 'f'
				&& bytes[offset + 4] == 0x00
				&& bytes[offset + 5] == 0x00;
		}

		static int ParseTiffOrientation(byte[] bytes, int tiffStart, int tiffLength)
		{
			// TIFF header is 8 bytes: 2-byte byte order ("II" / "MM"), 2-byte magic (42), 4-byte IFD0 offset
			if (tiffLength < 8)
				return -1;

			bool littleEndian;
			byte b0 = bytes[tiffStart];
			byte b1 = bytes[tiffStart + 1];
			if (b0 == 0x49 && b1 == 0x49) // "II"
				littleEndian = true;
			else if (b0 == 0x4D && b1 == 0x4D) // "MM"
				littleEndian = false;
			else
				return -1;

			if (ReadUInt16(bytes, tiffStart + 2, littleEndian) != 42)
				return -1;

			uint ifdOffsetU = ReadUInt32(bytes, tiffStart + 4, littleEndian);
			if (ifdOffsetU < 8 || ifdOffsetU > (uint)(tiffLength - 2))
				return -1;

			int ifdOffset = (int)ifdOffsetU;
			int entryCount = ReadUInt16(bytes, tiffStart + ifdOffset, littleEndian);
			int entryOffset = ifdOffset + 2;

			for (int i = 0; i < entryCount; i++)
			{
				if (tiffLength - entryOffset < 12)
					break;

				int pos = tiffStart + entryOffset;
				int tag = ReadUInt16(bytes, pos, littleEndian);
				if (tag == OrientationTagId)
				{
					int type = ReadUInt16(bytes, pos + 2, littleEndian);
					uint count = ReadUInt32(bytes, pos + 4, littleEndian);
					if (type == TiffTypeShort && count >= 1)
					{
						int value;
						if (count <= 2)
						{
							value = ReadUInt16(bytes, pos + 8, littleEndian);
						}
						else
						{
							uint valueOffset = ReadUInt32(bytes, pos + 8, littleEndian);
							if (valueOffset < 8 || valueOffset > (uint)(tiffLength - 2))
								return -1;

							int remaining = tiffLength - (int)valueOffset;
							if (count > (uint)(remaining / 2))
								return -1;

							value = ReadUInt16(bytes, tiffStart + (int)valueOffset, littleEndian);
						}

						return (value >= 1 && value <= 8) ? value : -1;
					}
				}

				entryOffset += 12;
			}

			return -1;
		}

		static int ReadUInt16(byte[] bytes, int offset, bool littleEndian)
		{
			if (littleEndian)
				return (int)bytes[offset] | ((int)bytes[offset + 1] << 8);
			return ((int)bytes[offset] << 8) | (int)bytes[offset + 1];
		}

		static uint ReadUInt32(byte[] bytes, int offset, bool littleEndian)
		{
			if (littleEndian)
				return (uint)bytes[offset]
					| ((uint)bytes[offset + 1] << 8)
					| ((uint)bytes[offset + 2] << 16)
					| ((uint)bytes[offset + 3] << 24);
			return ((uint)bytes[offset] << 24)
				| ((uint)bytes[offset + 1] << 16)
				| ((uint)bytes[offset + 2] << 8)
				| (uint)bytes[offset + 3];
		}
	}

	[Require("source.include", "ImageIO/ImageIO.h")]
	[Require("source.include", "CoreFoundation/CoreFoundation.h")]
	[Require("xcode.framework", "ImageIO.framework")]
	[Require("xcode.framework", "CoreFoundation.framework")]
	extern(iOS) static class ExifIOSImpl
	{
		internal static ExifData FromByteArray(byte[] bytes)
		{
			var orientation = GetOrientation(bytes);
			return new ExifData(orientation);
		}

		[Foreign(Language.ObjC)]
		static int GetOrientation(byte[] bytes)
		@{
			CFDataRef data = CFDataCreateWithBytesNoCopy(NULL, (const UInt8 *)bytes.unoArray->Ptr(), bytes.unoArray->Length(), kCFAllocatorNull);
			CGImageSourceRef imageSource = CGImageSourceCreateWithData(data, NULL);

			NSArray *metadataArray = nil;

			if (imageSource) {
				CGImageMetadataRef metadata = CGImageSourceCopyMetadataAtIndex(imageSource, 0, NULL);
				if (metadata) {
					metadataArray = CFBridgingRelease(CGImageMetadataCopyTags(metadata));
					CFRelease(metadata);
				}
				CFRelease(imageSource);
			}
			CFRelease(data);

			int rotation = -1;
			NSString* tagTarget = @"Orientation";
			if (metadataArray != nil)
			{
				for (id tag in metadataArray) {
					CFStringRef tagName = CGImageMetadataTagCopyName((CGImageMetadataTagRef)tag);
					if ([tagTarget isEqualToString: (__bridge NSString*)tagName]) {
						CFTypeRef rot = CGImageMetadataTagCopyValue((CGImageMetadataTagRef)tag);
						rotation = [((__bridge NSNumber*)rot) intValue];
						break;
					}
				}
			}

			return rotation;

		@}
	}

	[Require("gradle.dependency.implementation", "com.drewnoakes:metadata-extractor:2.10.1")]
	[ForeignInclude(Language.Java,
		"java.io.ByteArrayInputStream",
		"java.io.InputStream",
		"java.io.IOException",
		"com.drew.imaging.ImageMetadataReader",
		"com.drew.imaging.ImageProcessingException",
		"com.drew.metadata.Metadata",
		"com.drew.metadata.MetadataException",
		"com.drew.metadata.exif.ExifIFD0Directory")]
	//Uses https://drewnoakes.com/code/exif/
	extern(Android) class ExifAndroidImpl
	{
		internal static ExifData FromByteArray(byte[] bytes)
		{
			var buf = ForeignDataView.Create(bytes);
			var stream = InputStreamFromByteArray(buf);
			return new ExifData(GetOrientation(stream));
		}

		internal static ExifData FromInputStream(Java.Object stream)
		{
			return new ExifData(GetOrientation(stream));
		}

		[Foreign(Language.Java)]
		static Java.Object InputStreamFromByteArray(Java.Object buf)
		@{
			return new com.fuse.android.ByteBufferInputStream((com.uno.UnoBackedByteBuffer)buf);
		@}

		[Foreign(Language.Java)]
		static int GetOrientation(Java.Object stream)
		@{
			InputStream s = (InputStream)stream;
			try {
				Metadata metadata = ImageMetadataReader.readMetadata(s);
				ExifIFD0Directory directory = metadata.getFirstDirectoryOfType(ExifIFD0Directory.class);

				if (directory != null && directory.containsTag(ExifIFD0Directory.TAG_ORIENTATION)) {
					return directory.getInt(ExifIFD0Directory.TAG_ORIENTATION);
				}
			}
			catch (Exception e) {
				e.printStackTrace();
			}
			return -1;
		@}
	}
}
