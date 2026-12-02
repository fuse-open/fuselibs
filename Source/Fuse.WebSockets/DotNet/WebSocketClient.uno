using Uno;
using Uno.Text;
using Fuse.WebSocket;

namespace DotNetNative
{
	/** WebSockets on .NET's built-in ClientWebSocket.

		Events follow the same contract as the iOS and Android implementations:
		"open" once, "error" at most once, then "close" once. They arrive on a
		thread-pool thread. Messages sent while connecting go out after the
		handshake, and messages sent at any other time when not open are dropped.
	*/
	internal extern(DOTNET) class WebSocketClient : IWebSocketClient, IDisposable
	{
		const int CloseTimeout = 5000;

		enum State { Idle, Connecting, Open, Closing, Closed }

		readonly object _lock = new object();

		string _uri;
		string[] _protocols;
		Action _open;
		Action _close;
		Action<string> _error;
		Action<string> _receiveMessage;
		Action<byte[]> _receiveData;

		ClientWebSocket _socket; // the current connection; callbacks for older ones are ignored
		Task _sending; // sends run one at a time, after the handshake
		State _state = State.Idle;
		bool _errored;

		public void Create(string uri,
			string[] protocols,
			Action open,
			Action close,
			Action<string> error,
			Action<string> receiveMessage,
			Action<byte[]> receiveData)
		{
			_uri = uri;
			_protocols = protocols;
			_open = open;
			_close = close;
			_error = error;
			_receiveMessage = receiveMessage;
			_receiveData = receiveData;
		}

		public void Connect()
		{
			ClientWebSocket socket = null;
			lock (_lock)
			{
				if (_state != State.Idle && _state != State.Closed)
					return;
				socket = new ClientWebSocket();
				_socket = socket;
				_state = State.Connecting;
				_errored = false;
				_sending = Task.CompletedTask;
			}

			try
			{
				foreach (var protocol in _protocols)
					socket.Options.AddSubProtocol(protocol);

				// ClientWebSocket only takes ws:// and wss://, but the other platforms
				// also accept http:// and https://.
				var uri = _uri;
				if (uri.StartsWith("http://"))
					uri = "ws://" + uri.Substring(7);
				else if (uri.StartsWith("https://"))
					uri = "wss://" + uri.Substring(8);

				var connected = socket.ConnectAsync(new Uri(uri), CancellationToken.None)
					.ContinueWith(OnConnectedHandler(socket));
				lock (_lock)
				{
					if (_socket == socket)
						_sending = connected;
				}
			}
			catch (Exception e)
			{
				Fail(socket, e);
			}
		}

		void OnConnected(ClientWebSocket socket, Task task)
		{
			if (task.IsFaulted || task.IsCanceled)
			{
				Fail(socket, task.Exception);
				return;
			}

			lock (_lock)
			{
				if (_socket != socket || _state != State.Connecting)
					return;
				_state = State.Open;
			}
			_open();
			new Receiver(this, socket).Next();
		}

		public void Send(string data)
		{
			Enqueue(WebSocketMessageType.Text, Utf8.GetBytes(data));
		}

		public void Send(byte[] data)
		{
			Enqueue(WebSocketMessageType.Binary, data);
		}

		void Enqueue(WebSocketMessageType type, byte[] data)
		{
			lock (_lock)
			{
				if (_state != State.Connecting && _state != State.Open)
					return;
				var socket = _socket;
				_sending = _sending.ContinueWith(SendHandler(socket, type, data));
			}
		}

		void SendNow(ClientWebSocket socket, WebSocketMessageType type, byte[] data)
		{
			lock (_lock)
			{
				if (_socket != socket || _state != State.Open)
					return;
			}
			try
			{
				socket.SendAsync(new ArraySegment<byte>(data, 0, data.Length), type, true, CancellationToken.None).Wait();
			}
			catch (Exception e)
			{
				Fail(socket, e);
			}
		}

		/** Starts the closing handshake with code 1000 (normal closure). */
		public void Close()
		{
			ClientWebSocket socket = null;
			bool connecting = false;
			lock (_lock)
			{
				socket = _socket;
				connecting = _state == State.Connecting;
				if (!connecting)
				{
					if (_state != State.Open)
						return;
					_state = State.Closing;
				}
			}

			if (connecting)
			{
				Shutdown(socket);
				return;
			}

			lock (_lock)
				_sending = _sending.ContinueWith(SendCloseHandler(socket));
			// If the server never answers, end it anyway.
			Task.Delay(CloseTimeout).ContinueWith(ShutdownHandler(socket));
		}

		void SendClose(ClientWebSocket socket)
		{
			try
			{
				socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None).Wait();
			}
			catch (Exception e)
			{
				Shutdown(socket);
			}
		}

		void OnReceiveFailed(ClientWebSocket socket, Exception e)
		{
			bool expected = false;
			lock (_lock)
				expected = _state == State.Closing || _state == State.Closed;
			if (expected)
				Shutdown(socket);
			else
				Fail(socket, e);
		}

		void OnCloseReceived(ClientWebSocket socket)
		{
			lock (_lock)
			{
				if (_socket != socket)
					return;
				if (_state == State.Open)
					_state = State.Closing;
			}

			if (socket.State == WebSocketState.CloseReceived)
			{
				// The server started closing; answer it, then end the connection.
				lock (_lock)
					_sending = _sending.ContinueWith(ReplyCloseHandler(socket));
			}
			else
				Shutdown(socket);
		}

		void OnMessage(ClientWebSocket socket, WebSocketMessageType type, byte[] data)
		{
			lock (_lock)
			{
				if (_socket != socket)
					return;
			}
			if (type == WebSocketMessageType.Text)
				_receiveMessage(Utf8.GetString(data));
			else
				_receiveData(data);
		}

		void Fail(ClientWebSocket socket, Exception e)
		{
			bool notify = false;
			lock (_lock)
			{
				if (_socket != socket)
					return;
				notify = !_errored && (_state == State.Connecting || _state == State.Open);
				if (notify)
					_errored = true;
			}
			if (notify)
				_error(Describe(e));
			Shutdown(socket);
		}

		void Shutdown(ClientWebSocket socket)
		{
			lock (_lock)
			{
				if (_socket != socket || _state == State.Closed)
					return;
				_state = State.Closed;
				_socket = null;
			}
			Abort(socket);
			_close();
		}

		/** Tears down the connection without delivering any more events. */
		public void Dispose()
		{
			ClientWebSocket socket = null;
			lock (_lock)
			{
				socket = _socket;
				_socket = null;
				_state = State.Closed;
			}
			if (socket != null)
				Abort(socket);
		}

		// Uno can't compile lambdas inside try or lock blocks, so the
		// continuations are made here.
		Action<Task> OnConnectedHandler(ClientWebSocket socket) { return t => OnConnected(socket, t); }
		Action<Task> SendHandler(ClientWebSocket socket, WebSocketMessageType type, byte[] data) { return t => SendNow(socket, type, data); }
		Action<Task> SendCloseHandler(ClientWebSocket socket) { return t => SendClose(socket); }
		Action<Task> ShutdownHandler(ClientWebSocket socket) { return t => Shutdown(socket); }
		Action<Task> ReplyCloseHandler(ClientWebSocket socket)
		{
			return t => {
				SendClose(socket);
				Shutdown(socket);
			};
		}

		static void Abort(ClientWebSocket socket)
		{
			try
			{
				socket.Abort();
				socket.Dispose();
			}
			catch (Exception e)
			{
			}
		}

		static string Describe(Exception e)
		{
			if (e == null)
				return "WebSocket error";
			// Task failures wrap the real cause, often several layers deep
			// (WebSocketException > HttpRequestException > SocketException).
			while (e.InnerException != null)
				e = e.InnerException;
			return e.Message;
		}

		/** Receives messages for one connection, one frame at a time. */
		class Receiver
		{
			readonly WebSocketClient _client;
			readonly ClientWebSocket _socket;
			readonly byte[] _buffer = new byte[16384];
			byte[] _message = new byte[16384];
			int _length;

			public Receiver(WebSocketClient client, ClientWebSocket socket)
			{
				_client = client;
				_socket = socket;
			}

			public void Next()
			{
				try
				{
					_socket.ReceiveAsync(new ArraySegment<byte>(_buffer, 0, _buffer.Length), CancellationToken.None)
						.ContinueWith(OnReceived);
				}
				catch (Exception e)
				{
					_client.OnReceiveFailed(_socket, e);
				}
			}

			void OnReceived(Task task)
			{
				if (task.IsFaulted || task.IsCanceled)
				{
					_client.OnReceiveFailed(_socket, task.Exception);
					return;
				}

				var result = ((Task<WebSocketReceiveResult>) task).Result;
				if (result.MessageType == WebSocketMessageType.Close)
				{
					_client.OnCloseReceived(_socket);
					return;
				}

				Append(result.Count);
				if (result.EndOfMessage)
				{
					var data = new byte[_length];
					Array.Copy(_message, data, _length);
					_length = 0;
					_client.OnMessage(_socket, result.MessageType, data);
				}
				Next();
			}

			void Append(int count)
			{
				if (_length + count > _message.Length)
				{
					var size = _message.Length * 2;
					while (size < _length + count)
						size *= 2;
					var grown = new byte[size];
					Array.Copy(_message, grown, _length);
					_message = grown;
				}
				Array.Copy(_buffer, 0, _message, _length, count);
				_length += count;
			}
		}
	}
}
