using Uno;
using Uno.Collections;
using Uno.Testing;
using Fuse.Resources.Exif;

public class ExifParserTest
{
	static readonly ImageOrientation[] ExpectedOrientations = new ImageOrientation[]
	{
		ImageOrientation.Identity,
		ImageOrientation.FlipVertical | ImageOrientation.Rotate180,
		ImageOrientation.Rotate180,
		ImageOrientation.FlipVertical,
		ImageOrientation.FlipVertical | ImageOrientation.Rotate270,
		ImageOrientation.Rotate90,
		ImageOrientation.FlipVertical | ImageOrientation.Rotate90,
		ImageOrientation.Rotate270,
	};

	static void AppendBytes(List<byte> buf, byte[] data)
	{
		for (int i = 0; i < data.Length; i++)
			buf.Add(data[i]);
	}

	static void AppendUInt16(List<byte> buf, int value, bool littleEndian)
	{
		if (littleEndian)
		{
			buf.Add((byte)(value & 0xFF));
			buf.Add((byte)((value >> 8) & 0xFF));
		}
		else
		{
			buf.Add((byte)((value >> 8) & 0xFF));
			buf.Add((byte)(value & 0xFF));
		}
	}

	static void AppendUInt32(List<byte> buf, uint value, bool littleEndian)
	{
		if (littleEndian)
		{
			buf.Add((byte)(value & 0xFF));
			buf.Add((byte)((value >> 8) & 0xFF));
			buf.Add((byte)((value >> 16) & 0xFF));
			buf.Add((byte)((value >> 24) & 0xFF));
		}
		else
		{
			buf.Add((byte)((value >> 24) & 0xFF));
			buf.Add((byte)((value >> 16) & 0xFF));
			buf.Add((byte)((value >> 8) & 0xFF));
			buf.Add((byte)(value & 0xFF));
		}
	}

	static void AppendSegment(List<byte> buf, byte marker, byte[] payload)
	{
		buf.Add(0xFF);
		buf.Add(marker);
		int length = payload.Length + 2;
		buf.Add((byte)((length >> 8) & 0xFF));
		buf.Add((byte)(length & 0xFF));
		AppendBytes(buf, payload);
	}

	static byte[] BuildTiffWithOrientation(int orientationValue, bool littleEndian, int tiffType = 3, uint count = 1, int extraLeadingEntries = 0, uint ifdOffset = 8)
	{
		var tiff = new List<byte>();
		// Byte order mark
		if (littleEndian)
		{
			tiff.Add(0x49); // 'I'
			tiff.Add(0x49); // 'I'
		}
		else
		{
			tiff.Add(0x4D); // 'M'
			tiff.Add(0x4D); // 'M'
		}
		// Magic 42
		AppendUInt16(tiff, 42, littleEndian);
		// IFD0 offset
		AppendUInt32(tiff, ifdOffset, littleEndian);

		// Optional padding between TIFF header and IFD0
		while ((uint)tiff.Count < ifdOffset)
			tiff.Add(0x00);

		int entryCount = extraLeadingEntries + 1;
		AppendUInt16(tiff, entryCount, littleEndian);

		// Optional dummy tags preceding Orientation
		for (int i = 0; i < extraLeadingEntries; i++)
		{
			AppendUInt16(tiff, 0x010F + i, littleEndian);
			AppendUInt16(tiff, 3, littleEndian);
			AppendUInt32(tiff, 1, littleEndian);
			AppendUInt16(tiff, 0, littleEndian);
			AppendUInt16(tiff, 0, littleEndian);
		}

		// Orientation entry (tag 0x0112)
		AppendUInt16(tiff, 0x0112, littleEndian);
		AppendUInt16(tiff, tiffType, littleEndian);
		AppendUInt32(tiff, count, littleEndian);
		if (count <= 2)
		{
			AppendUInt16(tiff, orientationValue, littleEndian);
			AppendUInt16(tiff, 0, littleEndian);
		}
		else
		{
			// Value offset points right after IFD entries + 4-byte next-IFD pointer
			uint valueOffset = ifdOffset + 2 + (uint)(entryCount * 12) + 4;
			AppendUInt32(tiff, valueOffset, littleEndian);
		}

		// Next IFD offset = 0
		AppendUInt32(tiff, 0, littleEndian);

		if (count > 2)
		{
			AppendUInt16(tiff, orientationValue, littleEndian);
			for (uint i = 1; i < count; i++)
				AppendUInt16(tiff, 1, littleEndian);
		}

		return tiff.ToArray();
	}

	static byte[] BuildExifApp1Payload(byte[] tiff)
	{
		var payload = new List<byte>();
		AppendBytes(payload, new byte[] { 0x45, 0x78, 0x69, 0x66, 0x00, 0x00 }); // "Exif\0\0"
		AppendBytes(payload, tiff);
		return payload.ToArray();
	}

	static byte[] BuildSimpleExifJpeg(int orientationValue, bool littleEndian, int tiffType = 3, uint count = 1)
	{
		var jpeg = new List<byte>();
		jpeg.Add(0xFF);
		jpeg.Add(0xD8); // SOI
		AppendSegment(jpeg, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(orientationValue, littleEndian, tiffType, count)));
		jpeg.Add(0xFF);
		jpeg.Add(0xD9); // EOI
		return jpeg.ToArray();
	}

	static byte[] BuildJfifApp0Payload()
	{
		return new byte[]
		{
			0x4A, 0x46, 0x49, 0x46, 0x00, // "JFIF\0"
			0x01, 0x01, 0x01, 0x00, 0x48, 0x00, 0x48, 0x00, 0x00
		};
	}

	static byte[] BuildXmpApp1Payload()
	{
		// "http://ns.adobe.com/xap/1.0/\0<x:xmpmeta/>"
		var str = "http://ns.adobe.com/xap/1.0/\0<x:xmpmeta/>";
		var res = new byte[str.Length];
		for (int i = 0; i < str.Length; i++)
			res[i] = (byte)str[i];
		return res;
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void AllOrientationsLittleEndian()
	{
		for (int i = 1; i <= 8; i++)
		{
			var jpeg = BuildSimpleExifJpeg(i, true);
			Assert.AreEqual(ExpectedOrientations[i - 1], ExifData.FromByteArray(jpeg).Orientation);
		}
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void AllOrientationsBigEndian()
	{
		for (int i = 1; i <= 8; i++)
		{
			var jpeg = BuildSimpleExifJpeg(i, false);
			Assert.AreEqual(ExpectedOrientations[i - 1], ExifData.FromByteArray(jpeg).Orientation);
		}
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void PrecedingApp0AndXmpApp1Segments()
	{
		// Little-endian Exif APP1 after JFIF APP0, XMP APP1, and COM segment, with non-8 IFD0 offset and preceding tags
		var jpegLE = new List<byte>();
		jpegLE.Add(0xFF);
		jpegLE.Add(0xD8);
		AppendSegment(jpegLE, 0xE0, BuildJfifApp0Payload());
		AppendSegment(jpegLE, 0xE1, BuildXmpApp1Payload());
		AppendSegment(jpegLE, 0xFE, new byte[] { 0x48, 0x69 });
		AppendSegment(jpegLE, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(6, true, 3, 1, 3, 16)));
		jpegLE.Add(0xFF);
		jpegLE.Add(0xD9);
		Assert.AreEqual(ImageOrientation.Rotate90, ExifData.FromByteArray(jpegLE.ToArray()).Orientation);

		// Big-endian Exif APP1 after JFIF APP0 and XMP APP1
		var jpegBE = new List<byte>();
		jpegBE.Add(0xFF);
		jpegBE.Add(0xD8);
		AppendSegment(jpegBE, 0xE0, BuildJfifApp0Payload());
		AppendSegment(jpegBE, 0xE1, BuildXmpApp1Payload());
		AppendSegment(jpegBE, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(8, false, 3, 1, 2, 12)));
		jpegBE.Add(0xFF);
		jpegBE.Add(0xD9);
		Assert.AreEqual(ImageOrientation.Rotate270, ExifData.FromByteArray(jpegBE.ToArray()).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void PaddingFillBytesAndStandaloneMarkers()
	{
		var jpeg = new List<byte>();
		jpeg.Add(0xFF);
		jpeg.Add(0xD8); // SOI
		// Padding 0xFF fill bytes before TEM (0x01) and RST0..RST7 (0xD0..0xD7)
		jpeg.Add(0xFF);
		jpeg.Add(0xFF);
		jpeg.Add(0x01); // TEM
		for (byte rst = 0xD0; rst <= 0xD7; rst++)
		{
			jpeg.Add(0xFF);
			jpeg.Add(rst);
		}
		// Extra 0xFF fill bytes before APP1
		jpeg.Add(0xFF);
		jpeg.Add(0xFF);
		AppendSegment(jpeg, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(3, true)));
		jpeg.Add(0xFF);
		jpeg.Add(0xD9);

		Assert.AreEqual(ImageOrientation.Rotate180, ExifData.FromByteArray(jpeg.ToArray()).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void StopsAtSosAndEoi()
	{
		// APP1 placed after SOS (0xDA) must not be parsed
		var afterSos = new List<byte>();
		afterSos.Add(0xFF);
		afterSos.Add(0xD8);
		AppendSegment(afterSos, 0xDA, new byte[] { 0x01, 0x01, 0x00, 0x00, 0x3F, 0x00 });
		AppendSegment(afterSos, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(6, true)));
		afterSos.Add(0xFF);
		afterSos.Add(0xD9);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(afterSos.ToArray()).Orientation);

		// APP1 placed after EOI (0xD9) must not be parsed
		var afterEoi = new List<byte>();
		afterEoi.Add(0xFF);
		afterEoi.Add(0xD8);
		afterEoi.Add(0xFF);
		afterEoi.Add(0xD9);
		AppendSegment(afterEoi, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(6, false)));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(afterEoi.ToArray()).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void MultiCountShortValues()
	{
		// count == 2 (inline)
		Assert.AreEqual(ImageOrientation.Rotate90, ExifData.FromByteArray(BuildSimpleExifJpeg(6, true, 3, 2)).Orientation);
		Assert.AreEqual(ImageOrientation.Rotate270, ExifData.FromByteArray(BuildSimpleExifJpeg(8, false, 3, 2)).Orientation);

		// count == 3 (out-of-line offset within TIFF payload)
		Assert.AreEqual(ImageOrientation.Rotate90, ExifData.FromByteArray(BuildSimpleExifJpeg(6, true, 3, 3)).Orientation);
		Assert.AreEqual(ImageOrientation.Rotate270, ExifData.FromByteArray(BuildSimpleExifJpeg(8, false, 3, 3)).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void NullEmptyAndNonJpegInputs()
	{
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(null).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[0]).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF }).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8 }).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF }).Orientation);

		// PNG signature
		var png = new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D };
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(png).Orientation);

		// GIF89a signature
		var gif = new byte[] { 0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00 };
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(gif).Orientation);

		// Raw TIFF without JPEG SOI
		var rawTiff = BuildTiffWithOrientation(6, true);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(rawTiff).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void TruncatedPrefixesNeverThrow()
	{
		var validLE = BuildSimpleExifJpeg(6, true);
		for (int len = 0; len < validLE.Length; len++)
		{
			var slice = new byte[len];
			for (int i = 0; i < len; i++)
				slice[i] = validLE[i];
			var orientation = ExifData.FromByteArray(slice).Orientation;
			if (len < validLE.Length - 2)
				Assert.AreEqual(ImageOrientation.Identity, orientation);
			else
				Assert.AreEqual(ImageOrientation.Rotate90, orientation);
		}

		var validBE = BuildSimpleExifJpeg(8, false);
		for (int len = 0; len < validBE.Length; len++)
		{
			var slice = new byte[len];
			for (int i = 0; i < len; i++)
				slice[i] = validBE[i];
			var orientation = ExifData.FromByteArray(slice).Orientation;
			if (len < validBE.Length - 2)
				Assert.AreEqual(ImageOrientation.Identity, orientation);
			else
				Assert.AreEqual(ImageOrientation.Rotate270, orientation);
		}
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void MalformedSegmentsAndOutOfBoundsOffsets()
	{
		// Non-0xFF marker byte after SOI
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0x00, 0x01, 0x02 }).Orientation);

		// Stuffed 0xFF 0x00 in header
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF, 0x00, 0xFF, 0xD9 }).Orientation);

		// Trailing 0xFF fill bytes with no marker
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF, 0xFF, 0xFF }).Orientation);

		// Segment length < 2 (0 and 1)
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x00 }).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x01 }).Orientation);

		// Segment length exceeds remaining bytes
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(new byte[] { 0xFF, 0xD8, 0xFF, 0xE1, 0xFF, 0xFF, 0x45, 0x78, 0x69, 0x66, 0x00, 0x00 }).Orientation);

		// Bad TIFF byte order ("XX")
		var badOrder = new List<byte>();
		badOrder.Add(0xFF); badOrder.Add(0xD8);
		AppendSegment(badOrder, 0xE1, BuildExifApp1Payload(new byte[] { 0x58, 0x58, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badOrder.ToArray()).Orientation);

		// Bad TIFF magic (43 instead of 42)
		var badMagic = new List<byte>();
		badMagic.Add(0xFF); badMagic.Add(0xD8);
		AppendSegment(badMagic, 0xE1, BuildExifApp1Payload(new byte[] { 0x49, 0x49, 0x2B, 0x00, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badMagic.ToArray()).Orientation);

		// IFD0 offset < 8 (0 and 4)
		var badIfdSmall = new List<byte>();
		badIfdSmall.Add(0xFF); badIfdSmall.Add(0xD8);
		AppendSegment(badIfdSmall, 0xE1, BuildExifApp1Payload(new byte[] { 0x49, 0x49, 0x2A, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badIfdSmall.ToArray()).Orientation);

		// IFD0 offset past end (0xFFFFFFFF and 0x7FFFFFFF)
		var badIfdHuge = new List<byte>();
		badIfdHuge.Add(0xFF); badIfdHuge.Add(0xD8);
		AppendSegment(badIfdHuge, 0xE1, BuildExifApp1Payload(new byte[] { 0x49, 0x49, 0x2A, 0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0x00, 0x00 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badIfdHuge.ToArray()).Orientation);

		var badIfdMaxInt = new List<byte>();
		badIfdMaxInt.Add(0xFF); badIfdMaxInt.Add(0xD8);
		AppendSegment(badIfdMaxInt, 0xE1, BuildExifApp1Payload(new byte[] { 0x4D, 0x4D, 0x00, 0x2A, 0x7F, 0xFF, 0xFF, 0xFF, 0x00, 0x00 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badIfdMaxInt.ToArray()).Orientation);

		// Huge entryCount (0xFFFF) with truncated entries
		var hugeEntryCount = new List<byte>();
		hugeEntryCount.Add(0xFF); hugeEntryCount.Add(0xD8);
		AppendSegment(hugeEntryCount, 0xE1, BuildExifApp1Payload(new byte[] { 0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0x12, 0x01 }));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(hugeEntryCount.ToArray()).Orientation);

		// Out-of-line SHORT array (count == 3) whose valueOffset points out of bounds
		var badOutOfLine = new List<byte>();
		badOutOfLine.Add(0xFF); badOutOfLine.Add(0xD8);
		var oobTiff = new List<byte>();
		oobTiff.Add(0x49); oobTiff.Add(0x49);
		AppendUInt16(oobTiff, 42, true);
		AppendUInt32(oobTiff, 8, true);
		AppendUInt16(oobTiff, 1, true);
		AppendUInt16(oobTiff, 0x0112, true);
		AppendUInt16(oobTiff, 3, true);
		AppendUInt32(oobTiff, 3, true);
		AppendUInt32(oobTiff, 0x0000FFFF, true);
		AppendSegment(badOutOfLine, 0xE1, BuildExifApp1Payload(oobTiff.ToArray()));
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(badOutOfLine.ToArray()).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void ExifApp1WithoutOrientationTag()
	{
		// Build a valid TIFF with 1 non-orientation tag (0x010F Make)
		var tiffNoOrientation = new List<byte>();
		tiffNoOrientation.Add(0x49); tiffNoOrientation.Add(0x49);
		AppendUInt16(tiffNoOrientation, 42, true);
		AppendUInt32(tiffNoOrientation, 8, true);
		AppendUInt16(tiffNoOrientation, 1, true);
		AppendUInt16(tiffNoOrientation, 0x010F, true);
		AppendUInt16(tiffNoOrientation, 3, true);
		AppendUInt32(tiffNoOrientation, 1, true);
		AppendUInt16(tiffNoOrientation, 1, true);
		AppendUInt16(tiffNoOrientation, 0, true);
		AppendUInt32(tiffNoOrientation, 0, true);

		// Exif APP1 without orientation tag returns Identity
		var jpegMissing = new List<byte>();
		jpegMissing.Add(0xFF); jpegMissing.Add(0xD8);
		AppendSegment(jpegMissing, 0xE1, BuildExifApp1Payload(tiffNoOrientation.ToArray()));
		jpegMissing.Add(0xFF); jpegMissing.Add(0xD9);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(jpegMissing.ToArray()).Orientation);

		// Exif APP1 without orientation tag followed by a second Exif APP1 with orientation 8
		var jpegSecond = new List<byte>();
		jpegSecond.Add(0xFF); jpegSecond.Add(0xD8);
		AppendSegment(jpegSecond, 0xE1, BuildExifApp1Payload(tiffNoOrientation.ToArray()));
		AppendSegment(jpegSecond, 0xE1, BuildExifApp1Payload(BuildTiffWithOrientation(8, false)));
		jpegSecond.Add(0xFF); jpegSecond.Add(0xD9);
		Assert.AreEqual(ImageOrientation.Rotate270, ExifData.FromByteArray(jpegSecond.ToArray()).Orientation);
	}

	[Test]
	[Ignore("Pure-Uno ExifDotNetImpl parser tests", "NATIVE || Android || iOS")]
	public void InvalidTagTypeCountAndReservedValues()
	{
		// Wrong TIFF type (4 = LONG instead of 3 = SHORT)
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(6, true, 4, 1)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(6, false, 2, 1)).Orientation);

		// Zero count
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(6, true, 3, 0)).Orientation);

		// Reserved / out-of-range orientation tag values (0, 9, 99, 65535) in both endiannesses
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(0, true)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(0, false)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(9, true)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(9, false)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(99, true)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(65535, true)).Orientation);
		Assert.AreEqual(ImageOrientation.Identity, ExifData.FromByteArray(BuildSimpleExifJpeg(65535, false)).Orientation);
	}
}
