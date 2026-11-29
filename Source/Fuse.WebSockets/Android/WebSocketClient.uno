using Uno;
using Uno.Collections;
using Uno.Compiler.ExportTargetInterop;
using Fuse.WebSocket;

namespace AndroidNative
{
	[ForeignInclude(Language.Java, "com.fuse.websocket.WebSocket")]
	internal extern(Android) class WebSocketClient : IWebSocketClient, IDisposable
	{
		Java.Object _webSocket;

		public void Create(string uri,
			string[] protocols,
			Action open,
			Action close,
			Action<string> error,
			Action<string> receiveMessage,
			Action<byte[]> receiveData)
		{
			_webSocket = NewWebSocket(uri, protocols, open, close, error, receiveMessage, receiveData);
		}

		[Foreign(Language.Java)]
		static Java.Object NewWebSocket(string url,
			string[] protocols,
			Action open,
			Action close,
			Action<string> error,
			Action<string> receiveMessage,
			Action<byte[]> receiveData)
		@{
			return new WebSocket(url, protocols.copyArray(), new WebSocket.Listener() {
				public void onOpen() { open.run(); }
				public void onClose() { close.run(); }
				public void onError(String message) { error.run(message); }
				public void onText(String text) { receiveMessage.run(text); }
				public void onBinary(byte[] data) { receiveData.run(new com.uno.ByteArray(data)); }
			});
		@}

		public void Connect()
		{
			JavaConnect(_webSocket);
		}

		public void Close()
		{
			JavaClose(_webSocket);
		}

		public void Send(string data)
		{
			JavaSendText(_webSocket, data);
		}

		public void Send(byte[] data)
		{
			JavaSendData(_webSocket, data);
		}

		public void Dispose()
		{
			if (_webSocket != null)
				JavaDispose(_webSocket);
			_webSocket = null;
		}

		[Foreign(Language.Java)]
		static void JavaConnect(Java.Object webSocket)
		@{
			((WebSocket)webSocket).connect();
		@}

		[Foreign(Language.Java)]
		static void JavaClose(Java.Object webSocket)
		@{
			((WebSocket)webSocket).close();
		@}

		[Foreign(Language.Java)]
		static void JavaSendText(Java.Object webSocket, string data)
		@{
			((WebSocket)webSocket).send(data);
		@}

		[Foreign(Language.Java)]
		static void JavaSendData(Java.Object webSocket, byte[] data)
		@{
			((WebSocket)webSocket).send(data.copyArray());
		@}

		[Foreign(Language.Java)]
		static void JavaDispose(Java.Object webSocket)
		@{
			((WebSocket)webSocket).dispose();
		@}
	}
}
