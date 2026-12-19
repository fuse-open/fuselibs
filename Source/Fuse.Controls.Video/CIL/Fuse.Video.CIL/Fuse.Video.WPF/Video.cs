using System;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Fuse.Video.CILInterface;
using System.Runtime.InteropServices;
using System.Windows;
using PixelFormat = Fuse.Video.CILInterface.PixelFormat;

namespace Fuse.Video.WPF
{
	public static class VideoImpl
	{
		static IGL _gl;

		public static void SetOpenGL(IGL gl)
		{
			_gl = gl;
		}

		public static IVideo FromUrl(string url, Action loaded, Action<string> error)
		{
			var video = new Video(_gl);
			video.LoadUrl(url, loaded, error);
			return video;
		}

		public static IVideo FromFile(string fileName, Action loaded, Action<string> error)
		{
			var video = new Video(_gl);
			video.LoadFile(fileName, loaded, error);
			return video;
		}
	}

	internal interface IMediaPlayerAdapter
	{
		event EventHandler MediaOpened;
		event EventHandler MediaEnded;
		event EventHandler<string> MediaFailed;

		void Open(Uri source);
		void Play();
		void Pause();
		void Stop();
		void Close();

		bool CanPause { get; }
		int NaturalVideoWidth { get; }
		int NaturalVideoHeight { get; }
		double DurationSeconds { get; }
		TimeSpan Position { get; set; }
		double Volume { get; set; }

		bool CopyFramePixels(int width, int height, IntPtr pixelBuffer, int bufferSize, int stride);
	}

	sealed class WpfMediaPlayerAdapter : IMediaPlayerAdapter
	{
		readonly MediaPlayer _mediaPlayer;
		readonly DrawingVisual _drawingVisual;
		RenderTargetBitmap _renderTargetBitmap;
		int _rtbWidth = -1;
		int _rtbHeight = -1;

		public event EventHandler MediaOpened;
		public event EventHandler MediaEnded;
		public event EventHandler<string> MediaFailed;

		public WpfMediaPlayerAdapter()
		{
			_mediaPlayer = new MediaPlayer();
			_mediaPlayer.MediaOpened += HandleMediaOpened;
			_mediaPlayer.MediaEnded += HandleMediaEnded;
			_mediaPlayer.MediaFailed += HandleMediaFailed;
			_drawingVisual = new DrawingVisual();
		}

		void HandleMediaOpened(object sender, EventArgs e)
		{
			MediaOpened?.Invoke(this, e);
		}

		void HandleMediaEnded(object sender, EventArgs e)
		{
			MediaEnded?.Invoke(this, e);
		}

		void HandleMediaFailed(object sender, ExceptionEventArgs e)
		{
			MediaFailed?.Invoke(this, e.ErrorException?.Message ?? "Media failed");
		}

		public void Open(Uri source) => _mediaPlayer.Open(source);
		public void Play() => _mediaPlayer.Play();
		public void Pause() => _mediaPlayer.Pause();
		public void Stop() => _mediaPlayer.Stop();

		public void Close()
		{
			_mediaPlayer.MediaOpened -= HandleMediaOpened;
			_mediaPlayer.MediaEnded -= HandleMediaEnded;
			_mediaPlayer.MediaFailed -= HandleMediaFailed;
			_mediaPlayer.Close();
			_renderTargetBitmap = null;
			_rtbWidth = -1;
			_rtbHeight = -1;
		}

		public bool CanPause => _mediaPlayer.CanPause;
		public int NaturalVideoWidth => _mediaPlayer.NaturalVideoWidth;
		public int NaturalVideoHeight => _mediaPlayer.NaturalVideoHeight;
		public double DurationSeconds => _mediaPlayer.NaturalDuration.HasTimeSpan ? _mediaPlayer.NaturalDuration.TimeSpan.TotalSeconds : 0.0;

		public TimeSpan Position
		{
			get => _mediaPlayer.Position;
			set => _mediaPlayer.Position = value;
		}

		public double Volume
		{
			get => _mediaPlayer.Volume;
			set => _mediaPlayer.Volume = value;
		}

		public bool CopyFramePixels(int width, int height, IntPtr pixelBuffer, int bufferSize, int stride)
		{
			using (var dc = _drawingVisual.RenderOpen())
				dc.DrawVideo(_mediaPlayer, new System.Windows.Rect(0, 0, width, height));

			if (_renderTargetBitmap == null || _rtbWidth != width || _rtbHeight != height)
			{
				_renderTargetBitmap = new RenderTargetBitmap(width, height, 100, 100, PixelFormats.Pbgra32);
				_rtbWidth = width;
				_rtbHeight = height;
			}

			_renderTargetBitmap.Render(_drawingVisual);
			_renderTargetBitmap.CopyPixels(Int32Rect.Empty, pixelBuffer, bufferSize, stride);
			return true;
		}
	}

	internal class Video : IVideo, IDisposable
	{
		const double MinFrameIntervalMs = 16.0;

		readonly IGL _gl;
		readonly IMediaPlayerAdapter _mediaPlayer;

		Action _loadedCallback;
		Action<string> _errorCallback;

		int _naturalWidth;
		int _naturalHeight;
		double _cachedDuration;

		TimeSpan _prevPosition = TimeSpan.Zero;
		TimeSpan _cachedPosition = TimeSpan.Zero;
		bool _isPlaying;
		bool _frameDirty;
		bool _isDisposed;

		byte[] _pixelBuffer;
		GCHandle _pixelBufferHandle;
		IntPtr _pixelBufferPtr;

		int _widthCache = -1;
		int _heightCache = -1;
		int _lastTextureHandle = -1;

		public Video(IGL gl) : this(gl, new WpfMediaPlayerAdapter())
		{
		}

		internal Video(IGL gl, IMediaPlayerAdapter mediaPlayer)
		{
			_gl = gl;
			_mediaPlayer = mediaPlayer;
			_mediaPlayer.MediaOpened += OnMediaOpened;
			_mediaPlayer.MediaEnded += OnMediaEnded;
			_mediaPlayer.MediaFailed += OnMediaFailed;
		}

		internal bool IsPixelBufferPinned => _pixelBufferHandle.IsAllocated;

		internal void ResetSizeCacheForTest()
		{
			_naturalWidth = 0;
			_naturalHeight = 0;
		}

		void OnMediaFailed(object sender, string message)
		{
			if (!_isDisposed)
				_errorCallback?.Invoke(message);
		}

		void OnMediaOpened(object sender, EventArgs e)
		{
			if (_isDisposed)
				return;

			var w = _mediaPlayer.NaturalVideoWidth;
			var h = _mediaPlayer.NaturalVideoHeight;
			if (w > 0)
				_naturalWidth = w;
			if (h > 0)
				_naturalHeight = h;

			var d = _mediaPlayer.DurationSeconds;
			if (d > 0.0)
				_cachedDuration = d;

			_cachedPosition = _mediaPlayer.Position;
			_frameDirty = true;
			_loadedCallback?.Invoke();
		}

		void OnMediaEnded(object sender, EventArgs e)
		{
			if (_isDisposed)
				return;

			_isPlaying = false;
			_cachedPosition = _mediaPlayer.Position;
		}

		public void LoadUrl(string url, Action loaded, Action<string> error)
		{
			_loadedCallback = loaded;
			_errorCallback = error;
			try
			{
				_mediaPlayer.Open(new Uri(url));
			}
			catch (Exception e)
			{
				error(e.Message);
			}
		}

		public void LoadFile(string filePath, Action loaded, Action<string> error)
		{
			LoadUrl(filePath, loaded, error);
		}

		public void Play()
		{
			if (_isDisposed)
				return;

			_isPlaying = true;
			_mediaPlayer.Play();
		}

		public void Stop()
		{
			if (_isDisposed)
				return;

			_isPlaying = false;
			_mediaPlayer.Stop();
			_cachedPosition = TimeSpan.Zero;
			_frameDirty = true;
		}

		public void Pause()
		{
			if (_isDisposed)
				return;

			if (_mediaPlayer.CanPause)
			{
				_mediaPlayer.Pause();
				_isPlaying = false;
				_cachedPosition = _mediaPlayer.Position;
			}
		}

		public int Width
		{
			get
			{
				if (_isDisposed)
					return 0;

				if (_naturalWidth > 0)
					return _naturalWidth;

				var w = _mediaPlayer.NaturalVideoWidth;
				if (w > 0)
					_naturalWidth = w;
				return w;
			}
		}

		public int Height
		{
			get
			{
				if (_isDisposed)
					return 0;

				if (_naturalHeight > 0)
					return _naturalHeight;

				var h = _mediaPlayer.NaturalVideoHeight;
				if (h > 0)
					_naturalHeight = h;
				return h;
			}
		}

		public double Duration
		{
			get
			{
				if (_isDisposed)
					return 0.0;

				if (_cachedDuration > 0.0)
					return _cachedDuration;

				var d = _mediaPlayer.DurationSeconds;
				if (d > 0.0)
					_cachedDuration = d;
				return d;
			}
		}

		public double Position
		{
			get
			{
				if (_isDisposed)
					return 0.0;

				if (!_isPlaying)
					return _cachedPosition.TotalSeconds;

				var pos = _mediaPlayer.Position;
				_cachedPosition = pos;
				return pos.TotalSeconds;
			}
			set
			{
				if (_isDisposed)
					return;

				var ts = TimeSpan.FromSeconds(value);
				_mediaPlayer.Position = ts;
				_cachedPosition = ts;
				_frameDirty = true;
			}
		}

		public float Volume
		{
			get { return (float)_mediaPlayer.Volume; }
			set { _mediaPlayer.Volume = (double)value; }
		}

		public bool IsFrameAvaiable
		{
			get
			{
				if (_isDisposed)
					return false;

				if (!_isPlaying && !_frameDirty)
					return false;

				if (_frameDirty)
				{
					_frameDirty = false;
					var pos = _mediaPlayer.Position;
					_prevPosition = pos;
					_cachedPosition = pos;
					return true;
				}

				var current = _mediaPlayer.Position;
				_cachedPosition = current;
				if (Math.Abs((current - _prevPosition).TotalMilliseconds) >= MinFrameIntervalMs)
				{
					_prevPosition = current;
					return true;
				}

				return false;
			}
		}

		public int RotationDegrees
		{
			get { return 0; }
		}

		void EnsurePixelBuffer(int size)
		{
			if (_pixelBuffer != null && _pixelBuffer.Length == size && _pixelBufferHandle.IsAllocated)
				return;

			ReleasePixelBuffer();
			_pixelBuffer = new byte[size];
			_pixelBufferHandle = GCHandle.Alloc(_pixelBuffer, GCHandleType.Pinned);
			_pixelBufferPtr = _pixelBufferHandle.AddrOfPinnedObject();
		}

		void ReleasePixelBuffer()
		{
			if (_pixelBufferHandle.IsAllocated)
				_pixelBufferHandle.Free();
			_pixelBufferPtr = IntPtr.Zero;
			_pixelBuffer = null;
		}

		public void Dispose()
		{
			if (_isDisposed)
				return;

			_isDisposed = true;
			_isPlaying = false;
			_frameDirty = false;
			_naturalWidth = 0;
			_naturalHeight = 0;
			_cachedDuration = 0.0;
			_loadedCallback = null;
			_errorCallback = null;

			_mediaPlayer.MediaOpened -= OnMediaOpened;
			_mediaPlayer.MediaEnded -= OnMediaEnded;
			_mediaPlayer.MediaFailed -= OnMediaFailed;
			_mediaPlayer.Close();

			ReleasePixelBuffer();
			GC.SuppressFinalize(this);
		}

		~Video()
		{
			ReleasePixelBuffer();
		}

		public void UpdateTexture(int textureHandle)
		{
			if (_isDisposed)
				return;

			var width = Width;
			var height = Height;
			if (width <= 0 || height <= 0)
				return;

			var stride = width * 4;
			var size = height * stride;
			EnsurePixelBuffer(size);

			if (!_mediaPlayer.CopyFramePixels(width, height, _pixelBufferPtr, size, stride))
				return;

			_gl.BindTexture((int)TextureTarget.Texture2D, textureHandle);

			if (_widthCache != width || _heightCache != height || _lastTextureHandle != textureHandle)
			{
				_widthCache = width;
				_heightCache = height;
				_lastTextureHandle = textureHandle;

				_gl.TexImage2D(
					(int)TextureTarget.Texture2D,
					0,
					(int)PixelFormat.Bgra,
					width,
					height,
					0,
					(int)PixelFormat.Bgra,
					(int)PixelType.UnsignedByte,
					_pixelBufferPtr);
			}
			else
			{
				_gl.TexSubImage2D(
					(int)TextureTarget.Texture2D,
					0,
					0,
					0,
					width,
					height,
					(int)PixelFormat.Bgra,
					(int)PixelType.UnsignedByte,
					_pixelBufferPtr);
			}

			GC.KeepAlive(_pixelBuffer);
		}

		public void CopyPixels(byte[] destination)
		{
			throw new NotImplementedException();
		}
	}
}
