using Uno;
using Uno.IO;
using Uno.Graphics;
using Uno.Compiler.ExportTargetInterop;
using Uno.Runtime.InteropServices;
using Uno.Threading;
using Fuse.Scripting;
using Fuse.Drawing;
using OpenGL;
using Fuse.Drawing.DotNetNative;

namespace Fuse.Controls
{

	[ForeignInclude(Language.ObjC, "OpenGLES/ES2/glext.h")]
	[extern(CPlusPlus) Require("source.include", "png.h")]
	[extern(CPlusPlus) Require("source.include", "cstdio")]
	[extern(CPlusPlus) Require("source.include", "climits")]
	[extern(CPlusPlus) Require("source.include", "@{Exception:include}")]
	[extern(CPlusPlus) Require("template", "png")]
	public partial class Panel
	{
		string _imagePath;
		Action<string> _callback;

		static Panel()
		{
			ScriptClass.Register(typeof(Panel), new ScriptPromise<Panel, string, string>("capture", ExecutionThread.Any, Save));
		}

		static Future<string> Save(Context context, Panel panel, object[] args)
		{
			var p = new Promise<string>();
			panel.Capture(p.Resolve);
			return p;
		}

		public void Capture(Action<string> resolve) {
			_callback = resolve;
			SetupImagePath();
			_captureNextFrame = true;
			InvalidateVisual();
		}

		private void SetupImagePath()
		{
			if defined(Android)
				_imagePath = Path.Combine(Directory.GetUserDirectory(UserDirectory.Data), Guid.NewGuid().ToString() + ".png");
			if defined(iOS)
				_imagePath = Path.Combine(Directory.GetUserDirectory(UserDirectory.Cache), Guid.NewGuid().ToString() + ".png");
			if defined(CIL)
				_imagePath = Path.Combine(Directory.GetUserDirectory(UserDirectory.Cache), Guid.NewGuid().ToString() + ".png");
		}

		protected override void DrawWithChildren(DrawContext dc)
		{
			if (_captureNextFrame)
			{
				ScreenshotContent(dc);
				if (_callback != null)
					_callback(_imagePath);

				_captureNextFrame = false;
			}
			base.DrawWithChildren(dc);
		}

		bool _captureNextFrame;
		bool TryGetCaptureRect(out Recti rect)
		{
			var bounds = RenderBoundsWithEffects;
			if (bounds.IsInfinite || bounds.IsEmpty)
			{
				rect = new Recti(0,0,0,0);
				return false;
			}

			var scaled = Rect.Scale(bounds.FlatRect, AbsoluteZoom);
			int2 origin = (int2)Math.Floor(scaled.LeftTop);
			int2 size = (int2)Math.Ceil(scaled.Size);
			rect = new Recti(origin.X, origin.Y, origin.X + size.X, origin.Y + size.Y);
			return true;
		}

		void ScreenshotContent(DrawContext dc)
		{
			if defined(OPENGL)
			{
				Recti rect;
				if (!TryGetCaptureRect(out rect))
				{
					rect = dc.Scissor;
				}

				var size = rect.Size;

				var fb = new framebuffer(size, Format.RGBA8888, FramebufferFlags.None);
				var cc = new OrthographicFrustum
				{
					Origin = float2(rect.Minimum.X, rect.Minimum.Y) / AbsoluteZoom,
					Size = float2(size.X, size.Y) / AbsoluteZoom,
					LocalFromWorld = WorldTransformInverse
				};

				dc.PushRenderTargetFrustum(fb, cc);

				dc.Clear(float4(1, 1, 1, 1));
				base.DrawWithChildren(dc);

				var buffer = new byte[size.X * size.Y * 4];
				GL.PixelStore(GLPixelStoreParameter.PackAlignment, 1);
				GL.ReadPixels(0, 0, size.X, size.Y, GLPixelFormat.Rgba, GLPixelType.UnsignedByte, buffer);

				dc.PopRenderTargetFrustum();
				SavePng(buffer, size.X, size.Y, _imagePath);
				fb.Dispose();
			}
		}

		internal extern(DOTNET) void SavePng(byte[] data, int w, int h, string path)
		{
			// flip r and b
			int size = w * h * 4;
			for (var i = 0; i < size; i += 4)
			{
				var a = data[i];
				var b = data[i + 2];
				data[i] = b;
				data[i + 2] = a;
			}

			var handle = GCHandle.Alloc(data, GCHandleType.Pinned);
			try
			{
				var buffer = handle.AddrOfPinnedObject();
				var image = new Bitmap(w, h, w * 4, PixelFormat.Format32bppPArgb, buffer);
				try
				{
					image.RotateFlip(RotateFlipType.Rotate180FlipX);
					image.Save(path, ImageFormat.Png);
				}
				finally
				{
					image.Dispose();
				}
			}
			finally
			{
				handle.Free();
			}
		}

		internal extern(CPlusPlus) void SavePng(byte[] data, int w, int h, string path)
		@{
			if (w <= 0 || h <= 0 || w > INT_MAX / 4 || h > INT_MAX / (w * 4) || data->Length() < w * h * 4)
				U_THROW(@{Exception(string):new(uString::Utf8("Invalid PNG dimensions or pixel buffer"))});

			uCString temp(path);
			FILE* file = std::fopen(temp.Ptr, "wb");
			if (!file)
				U_THROW(@{Exception(string):new(uString::Utf8("Failed to open PNG file"))});

			png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, nullptr, nullptr, nullptr);
			if (!png)
			{
				std::fclose(file);
				U_THROW(@{Exception(string):new(uString::Utf8("Failed to create PNG writer"))});
			}
			png_infop info = png_create_info_struct(png);
			if (!info)
			{
				png_destroy_write_struct(&png, nullptr);
				std::fclose(file);
				U_THROW(@{Exception(string):new(uString::Utf8("Failed to create PNG info"))});
			}
			if (setjmp(png_jmpbuf(png)))
			{
				png_destroy_write_struct(&png, &info);
				std::fclose(file);
				U_THROW(@{Exception(string):new(uString::Utf8("Failed to write PNG file"))});
			}

			png_init_io(png, file);
			png_set_IHDR(png, info, w, h, 8, PNG_COLOR_TYPE_RGBA,
				PNG_INTERLACE_NONE, PNG_COMPRESSION_TYPE_BASE, PNG_FILTER_TYPE_BASE);
			png_write_info(png, info);
			const uint8_t* pixels = (const uint8_t*)data->Ptr();
			int pitch = w * 4;
			// OpenGL stores the bottom row first; PNG stores the top row first.
			for (int y = h - 1; y >= 0; --y)
				png_write_row(png, (png_const_bytep)(pixels + y * pitch));
			png_write_end(png, info);
			png_destroy_write_struct(&png, &info);
			std::fclose(file);
		@}
	}
}
