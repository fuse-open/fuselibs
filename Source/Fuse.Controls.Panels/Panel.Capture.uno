using Uno;
using Uno.Collections;
using Uno.IO;
using Uno.Graphics;
using Uno.Compiler.ExportTargetInterop;
using Uno.Runtime.InteropServices;
using Uno.Threading;
using Fuse.Controls.Native;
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
		class CaptureRequest
		{
			public readonly Action<string> Resolve;
			public readonly Action<Exception> Reject;

			public CaptureRequest(Action<string> resolve, Action<Exception> reject)
			{
				Resolve = resolve;
				Reject = reject;
			}
		}

		List<CaptureRequest> _captures;
		bool _isCaptureScheduled;
		bool _isCaptureListening;

		static Panel()
		{
			ScriptClass.Register(typeof(Panel), new ScriptPromise<Panel, string, string>("capture", ExecutionThread.MainThread, Save));
		}

		static Future<string> Save(Context context, Panel panel, object[] args)
		{
			var p = new Promise<string>();
			panel.Capture(p.Resolve, p.Reject);
			return p;
		}

		public void Capture(Action<string> resolve)
		{
			Capture(resolve, null);
		}

		public void Capture(Action<string> resolve, Action<Exception> reject)
		{
			if (_captures == null)
				_captures = new List<CaptureRequest>();
			_captures.Add(new CaptureRequest(resolve, reject));

			if (!IsRootingCompleted)
				RejectCaptures();
			else if (!IsVisible)
				RejectCaptures("Panel is not visible");
			ScheduleCaptures();
		}

		void ScheduleCaptures()
		{
			if (_captures == null || !IsVisible || !IsRootingStarted)
				return;

			if (!IsNativeView)
			{
				if (!_isCaptureListening)
				{
					_isCaptureListening = true;
					Internal.DrawManager.Prepared += CaptureBeforeDraw;
				}
				InvalidateVisual();
				UpdateManager.PerformNextFrame(InvalidateVisual);
			}
			else if (!_isCaptureScheduled)
			{
				_isCaptureScheduled = true;
				UpdateManager.PerformNextFrame(CaptureNative, UpdateStage.Draw);
			}
		}

		protected override void OnIsVisibleChanged()
		{
			base.OnIsVisibleChanged();
			if (_captures == null)
				return;

			if (!IsVisible)
				RejectCaptures("Panel is not visible");
			else
				ScheduleCaptures();
		}

		bool IsNativeView
		{
			get { return defined(Android || iOS) ? ViewHandle != null : false; }
		}

		static string CreateImagePath()
		{
			if defined(Android)
				return Path.Combine(Directory.GetUserDirectory(UserDirectory.Data), Guid.NewGuid().ToString() + ".png");
			else if defined(iOS || CIL)
				return Path.Combine(Directory.GetUserDirectory(UserDirectory.Cache), Guid.NewGuid().ToString() + ".png");
			else
				throw new NotSupportedException("Panel.Capture");
		}

		void CaptureBeforeDraw(DrawContext dc)
		{
			if (_captures == null || !IsRootingCompleted)
				StopCaptureListener();
			else if (IsDrawnBy(dc.Viewport))
				PerformCaptures(dc);
		}

		bool IsDrawnBy(IRenderViewport viewport)
		{
			for (Visual v = this; v != null; v = v.Parent)
				if (v == viewport)
					return true;
			return false;
		}

		void StopCaptureListener()
		{
			if (!_isCaptureListening)
				return;
			_isCaptureListening = false;
			Internal.DrawManager.Prepared -= CaptureBeforeDraw;
		}

		void Resolve(CaptureRequest request, string path)
		{
			if (request.Resolve == null)
				return;
			try
			{
				request.Resolve(path);
			}
			catch (Exception e)
			{
				Fuse.Diagnostics.UnknownException("Panel.Capture callback failed", e, this);
			}
		}

		void Reject(CaptureRequest request, Exception error)
		{
			if (request.Reject == null)
				return;
			try
			{
				request.Reject(error);
			}
			catch (Exception e)
			{
				Fuse.Diagnostics.UnknownException("Panel.Capture callback failed", e, this);
			}
		}

		void RejectCaptures(string message = "Panel is not rooted")
		{
			StopCaptureListener();
			var captures = _captures;
			_captures = null;
			if (captures == null)
				return;

			foreach (var c in captures)
			{
				if (c.Reject != null)
					continue;
				if (_captures == null)
					_captures = new List<CaptureRequest>();
				_captures.Add(c);
			}

			foreach (var c in captures)
				Reject(c, new Exception(message));
		}

		void CaptureNative()
		{
			_isCaptureScheduled = false;
			if (_captures != null && IsRootingCompleted && IsVisible && IsNativeView)
				PerformCaptures(null);
		}

		void PerformCaptures(DrawContext dc)
		{
			StopCaptureListener();
			var captures = _captures;
			_captures = null;

			foreach (var c in captures)
			{
				string path = null;
				try
				{
					path = CreateImagePath();
					if (dc != null)
						ScreenshotContent(dc, path);
					else
						ScreenshotView(path);
				}
				catch (Exception e)
				{
					Reject(c, e);
					continue;
				}

				Resolve(c, path);
			}
		}

		protected override void DrawWithChildren(DrawContext dc)
		{
			if (_captures != null)
				PerformCaptures(dc);
			base.DrawWithChildren(dc);
		}

		Recti GetCaptureRect()
		{
			var bounds = RenderBoundsWithEffects;
			var local = bounds.IsInfinite || bounds.IsEmpty ? new Rect(float2(0), ActualSize) : bounds.FlatRect;
			var scaled = Rect.Scale(local, AbsoluteZoom);
			int2 origin = (int2)Math.Floor(scaled.LeftTop);
			int2 size = (int2)Math.Ceil(scaled.Size);
			if (size.X <= 0 || size.Y <= 0)
				throw new Exception("Panel has no size");
			return new Recti(origin.X, origin.Y, origin.X + size.X, origin.Y + size.Y);
		}

		void ScreenshotView(string path)
		{
			if defined(Android || iOS)
			{
				var rect = GetCaptureRect();
				if defined(iOS)
					Fuse.Controls.Native.iOS.ViewCapture.SavePng(ViewHandle, (float2)rect.Minimum / AbsoluteZoom, rect.Size, AbsoluteZoom, path);
				else
					Fuse.Controls.Native.Android.ViewCapture.SavePng(ViewHandle.Wrapper ?? ViewHandle, (float2)rect.Minimum, rect.Size, path);
			}
		}

		void ScreenshotContent(DrawContext dc, string path)
		{
			if defined(OPENGL)
			{
				var rect = GetCaptureRect();
				var size = rect.Size;

				if (size.X > texture2D.MaxSize || size.Y > texture2D.MaxSize)
					throw new Exception("Panel is too large to capture: " + size.X + "x" + size.Y + " pixels, the limit is " + texture2D.MaxSize);

				var fb = new framebuffer(size, Format.RGBA8888, FramebufferFlags.None);
				try
				{
					var cc = new OrthographicFrustum
					{
						Origin = float2(rect.Minimum.X, rect.Minimum.Y) / AbsoluteZoom,
						Size = float2(size.X, size.Y) / AbsoluteZoom,
						LocalFromWorld = WorldTransformInverse
					};

					var buffer = new byte[size.X * size.Y * 4];
					dc.PushRenderTargetFrustum(fb, cc);
					try
					{
						dc.Clear(float4(1, 1, 1, 1));
						base.DrawWithChildren(dc);

						GL.PixelStore(GLPixelStoreParameter.PackAlignment, 1);
						GL.ReadPixels(0, 0, size.X, size.Y, GLPixelFormat.Rgba, GLPixelType.UnsignedByte, buffer);
					}
					finally
					{
						dc.PopRenderTargetFrustum();
					}
					SavePng(buffer, size.X, size.Y, path);
				}
				finally
				{
					fb.Dispose();
				}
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
