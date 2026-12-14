using Uno;
using Uno.IO;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;
using Uno.Collections;
using Uno.Graphics;
using OpenGL;
using Fuse.Resources;
using Fuse.Elements;

namespace Fuse.Controls.Native.iOS
{

	extern(iOS) internal class ImageView : LeafView, IImageView
	{

		ImageSource _imageSource;
		public ImageSource ImageSource
		{
			set
			{
				if (ImageSource is MultiDensityImageSource)
					((MultiDensityImageSource)ImageSource).ActiveChanged -= OnMultiDensityImageSourceActiveChanged;

				_imageSource = value;
				Follow(null);
				if (value == null)
					return;

				if (value is FileImageSource)
					UpdateImage((FileImageSource)value);
				else if (value is HttpImageSource)
					UpdateImage((HttpImageSource)value);
				else if (value is MultiDensityImageSource)
				{
					((MultiDensityImageSource)ImageSource).ActiveChanged += OnMultiDensityImageSourceActiveChanged;
					UpdateImage((MultiDensityImageSource)value);
				}
				else
				{
					throw new Exception(value + " not supported in native context");
				}
			}
			private get
			{
				return _imageSource;
			}
		}

		void OnMultiDensityImageSourceActiveChanged()
		{
			if (ImageSource is MultiDensityImageSource)
			{
				UpdateImage((MultiDensityImageSource)ImageSource);
			}
		}

		float4 _tintColor = Uno.Color.FromRgba(0x000000FF);
		public float4 TintColor
		{
			set
			{
				_tintColor = value;
				UpdateImage();
			}
		}

		bool _isLoad = true;
		public bool IsLoaded
		{
			set { _isLoad = value; }
		}

		string _symbols;
		public string Symbols
		{
			set
			{
				if (_symbols != value)
				{
					_symbols = value;
					UpdateImage();
				}
			}
		}

		bool _isFilled;
		public bool IsFilled
		{
			set
			{
				_isFilled = value;
				UpdateImage();
			}
		}

		void UpdateImage()
		{
			if (_uiImageView == null) return;

			if (!string.IsNullOrEmpty(_symbols) && Size.X > 0)
			{
				var systemImage = GetSystemImage(_symbols, Size.X);
				var tintedSystemImage = TintSymbol(systemImage, _tintColor.X, _tintColor.Y, _tintColor.Z, _tintColor.W);
				SetImage(_uiImageView, tintedSystemImage);
				SetContentMode(_uiImageView);
			}
			else
			{
				if (_uiImageHandle != null)
				{
					var tintedImage = TintImage(_uiImageHandle, _tintColor.X, _tintColor.Y, _tintColor.Z, _tintColor.W);
					SetImage(_uiImageView, tintedImage);
					LayoutImage();
				}
			}
		}

		// The image view sits in a view of its own that clips it: Fuse sets the clipping of
		// Handle from the element's ClipToBounds, but a stretched image must never spill.
		ObjC.Object _uiClipView;
		ObjC.Object _uiImageView;
		public ImageView() : base(Create())
		{
			_uiClipView = CreateClipView(Handle);
			_uiImageView = CreateImageView(_uiClipView);
			SetAnchorPoint(_uiImageView);
		}

		[Foreign(Language.ObjC)]
		static void SetAnchorPoint(ObjC.Object handle)
		@{
			::UIView* view = (::UIView*)handle;
			[[view layer] setAnchorPoint: { 0.0f, 0.0f }];
		@}

		bool _isDisposed;
		public override void Dispose()
		{
			_isDisposed = true;
			Follow(null);
			ImageHandle = null;
			_uiImageView = null;
			_uiClipView = null;
			if (ImageSource != null && ImageSource is MultiDensityImageSource)
			{
				((MultiDensityImageSource)ImageSource).ActiveChanged -= OnMultiDensityImageSourceActiveChanged;
			}
			base.Dispose();
		}

		ObjC.Object _uiImageHandle;
		IDisposable _imageHandle;
		ImageHandle ImageHandle
		{
			set
			{
				if (_imageHandle != null)
				{
					ClearImage(_uiImageView);
					_imageHandle.Dispose();
					_imageHandle = null;
					_uiImageHandle = null;
				}

				_imageHandle = value;

				if (_imageHandle != null)
				{
					_uiImageHandle = (ObjC.Object)value.Handle;
					UpdateImage();
				}
			}
		}

		void UpdateImage(FileImageSource fileImageSource)
		{
			if (_isLoad)
				ImageHandle = ImageLoader.Load(fileImageSource.File);
		}

		void UpdateImage(HttpImageSource http)
		{
			if (_isLoad)
				Follow(http);
		}

		HttpImageSource _http;
		void Follow(HttpImageSource http)
		{
			if (_http == http)
				return;
			if (_http != null)
				_http.Changed -= OnHttpChanged;
			_http = http;
			if (_http != null)
			{
				_http.Changed += OnHttpChanged;
				OnHttpChanged(_http, EventArgs.Empty);
			}
		}

		void OnHttpChanged(object sender, EventArgs args)
		{
			if (_isDisposed || _http == null)
				return;
			var state = _http.State;
			if (state == ImageSourceState.Failed)
				ImageHandle = null;
			else if (state == ImageSourceState.Ready && !Shows(_http.Url))
			{
				var bytes = _http.GetBytes();
				if (bytes != null)
					ImageHandle = ImageLoader.Load(_http.Url, bytes);
			}
		}

		bool Shows(string url)
		{
			var shown = _imageHandle as ImageHandle;
			return shown != null && shown.Name == url;
		}

		void UpdateImage(MultiDensityImageSource multi)
		{
			var active = multi.Active;
			if (active != null)
			{
				if (active is FileImageSource)
					UpdateImage((FileImageSource)active);
				else if (active is HttpImageSource)
					UpdateImage((HttpImageSource)active);
				else
					throw new Exception(active + " not supported in native context");
			}
		}


		float2 _origin;
		float2 _scale = float2(1.0f);

		public void UpdateImageTransform(float density, float2 origin, float2 scale, float2 drawSize)
		{
			_origin = origin;
			_scale = scale;
			LayoutImage();
			if (!string.IsNullOrEmpty(_symbols))
				UpdateImage();
		}

		internal protected override void OnSizeChanged()
		{
			if (_uiClipView != null)
				SetFrame(_uiClipView, 0.0f, 0.0f, Size.X, Size.Y);
			LayoutImage();
			if (!string.IsNullOrEmpty(_symbols))
				UpdateImage();
		}

		// Symbols are fitted to the view by UIKit. Bitmaps keep their own size and are placed
		// with the scale and origin Image computed for its StretchMode, so their bounds have to
		// follow the image, also when it is replaced after layout.
		void LayoutImage()
		{
			if (_uiImageView == null)
				return;

			SetTransform(_uiImageView, float4x4.Identity);
			if (!string.IsNullOrEmpty(_symbols))
			{
				SetBounds(_uiImageView, 0.0f, 0.0f, Size.X, Size.Y);
				return;
			}

			var imageSize = ImageSizeInPoints();
			SetBounds(_uiImageView, 0.0f, 0.0f, imageSize.X, imageSize.Y);
			SetTransform(_uiImageView, Matrix.Compose(float3(_scale, 1.0f), float4.Identity, float3(_origin, 0.0f)));
		}

		static void SetTransform(ObjC.Object handle, float4x4 t)
		{
			SetTransform(handle,
				t.M11, t.M12, t.M13, t.M14,
				t.M21, t.M22, t.M23, t.M24,
				t.M31, t.M32, t.M33, t.M34,
				t.M41, t.M42, t.M43, t.M44);
		}

		[Foreign(Language.ObjC)]
		static void SetTransform(ObjC.Object handle,
			float m11, float m12, float m13, float m14,
			float m21, float m22, float m23, float m24,
			float m31, float m32, float m33, float m34,
			float m41, float m42, float m43, float m44)
		@{
			CATransform3D transform = {
				m11, m12, m13, m14,
				m21, m22, m23, m24,
				m31, m32, m33, m34,
				m41, m42, m43, m44
			};
			::UIView* view = (::UIView*)handle;
			[[view layer] setTransform:transform];
		@}

		[Foreign(Language.ObjC)]
		static void SetBounds(ObjC.Object handle, float x, float y, float w, float h)
		@{
			::UIView* view = (::UIView*)handle;
			[view setBounds: { { x, y }, { w, h } }];
		@}

		// The size Image lays the bitmap out with, which its scale and origin are relative to: a
		// 48 px file with Density="2" is 24 points, while UIKit, loading it at scale 1, says 48.
		// The image view stretches the bitmap to it.
		float2 ImageSizeInPoints()
		{
			var source = ImageSource;
			if (source != null)
			{
				var size = source.Size;
				if (size.X > 0 && size.Y > 0)
					return size;
			}
			return GetImageSize();
		}

		float2 GetImageSize()
		{
			return float2(
				GetImageWidth(_uiImageView),
				GetImageHeight(_uiImageView));
		}

		[Foreign(Language.ObjC)]
		static void SetFrame(ObjC.Object handle, float x, float y, float w, float h)
		@{
			::UIView* view = (::UIView*)handle;
			[view setFrame: { { x, y }, { w, h } }];
		@}

		[Foreign(Language.ObjC)]
		static float GetImageWidth(ObjC.Object handle)
		@{
			UIImageView* imageView = (UIImageView*)handle;
			return (imageView.image)
				? (float)imageView.image.size.width
				: 0.0f;
		@}

		[Foreign(Language.ObjC)]
		static float GetImageHeight(ObjC.Object handle)
		@{
			UIImageView* imageView = (UIImageView*)handle;
			return (imageView.image)
				? (float)imageView.image.size.height
				: 0.0f;
		@}

		[Foreign(Language.ObjC)]
		static void SetImage(ObjC.Object imageViewHandle, ObjC.Object uiImageHandle)
		@{
			UIImageView* imageView = (UIImageView*)imageViewHandle;
			UIImage* image = (UIImage*)uiImageHandle;
			[imageView setImage:image];
		@}

		[Foreign(Language.ObjC)]
		static void ClearImage(ObjC.Object imageViewHandle)
		@{
			UIImageView* imageView = (UIImageView*)imageViewHandle;
			[imageView setImage:nil];
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object Create()
		@{
			UIControl* uicontrol = [[UIControl alloc] init];
			[uicontrol setMultipleTouchEnabled:true];
			[uicontrol setAutoresizesSubviews:false];
			[uicontrol setTranslatesAutoresizingMaskIntoConstraints:false];
			[uicontrol setClipsToBounds:true];
			return uicontrol;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object CreateClipView(ObjC.Object container)
		@{
			UIView* clipView = [[UIView alloc] init];
			[clipView setClipsToBounds:true];
			[clipView setUserInteractionEnabled:false];
			[container addSubview:clipView];
			return clipView;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object CreateImageView(ObjC.Object container)
		@{
			UIImageView* imageView = [[UIImageView alloc] init];
			[container addSubview:imageView];
			return imageView;
		@}

		[Foreign(Language.ObjC)]
		static ObjC.Object GetSystemImage(string symbolName, float size)
		@{
			if (@available(iOS 13.0, *)) {
				UIImage* image = [UIImage systemImageNamed:symbolName];
				UIImageSymbolConfiguration* config = [UIImageSymbolConfiguration configurationWithPointSize:size];
				image = [image imageByApplyingSymbolConfiguration:config];
				return image;
			}
			return nil;
		@}

		[Foreign(Language.ObjC)]
		static void SetContentMode(ObjC.Object imageViewHandle)
		@{
			UIImageView* imageView = (UIImageView*)imageViewHandle;
			imageView.contentMode = UIViewContentModeScaleAspectFit;
		@}

		// Symbols are templates: the tint is their color.
		[Foreign(Language.ObjC)]
		static ObjC.Object TintSymbol(ObjC.Object imageHandle, float r, float g, float b, float a)
		@{
			UIImage* image = (UIImage*)imageHandle;
			UIColor* tintColor = [UIColor colorWithRed:r green:g blue:b alpha:a];
			return [image imageWithTintColor:tintColor renderingMode:UIImageRenderingModeAlwaysOriginal];
		@}

		// Bitmaps are multiplied by the tint, as Image.Color does when drawn with graphics;
		// replacing their color would turn every opaque photo into a solid box.
		[Foreign(Language.ObjC)]
		static ObjC.Object TintImage(ObjC.Object imageHandle, float r, float g, float b, float a)
		@{
			UIImage* image = (UIImage*)imageHandle;
			if (r == 1.0f && g == 1.0f && b == 1.0f && a == 1.0f)
				return image;

			UIGraphicsBeginImageContextWithOptions(image.size, NO, image.scale);
			CGRect imageRect = CGRectMake(0.0f, 0.0f, image.size.width, image.size.height);
			CGContextRef ctx = UIGraphicsGetCurrentContext();
			[[UIColor colorWithRed:r green:g blue:b alpha:a] setFill];
			CGContextTranslateCTM(ctx, 0, image.size.height);
			CGContextScaleCTM(ctx, 1.0, -1.0);
			CGContextSetBlendMode(ctx, kCGBlendModeMultiply);
			CGContextDrawImage(ctx, imageRect, image.CGImage);
			CGContextClipToMask(ctx, imageRect, image.CGImage);
			CGContextAddRect(ctx, imageRect);
			CGContextDrawPath(ctx, kCGPathFill);
			UIImage* result = UIGraphicsGetImageFromCurrentImageContext();
			UIGraphicsEndImageContext();
			return result;
		@}

	}
}
