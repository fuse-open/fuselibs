using Uno;
using Uno.Collections;

namespace Fuse.WebSocket
{
	public class WebSocketClient
	{
		readonly IWebSocketClient _client;
		readonly string _uri;
		readonly string[] _protocols;

		/** The address it connects to. */
		public string Uri { get { return _uri; } }
		/** The subprotocols asked for. */
		public string[] Protocols { get { return _protocols; } }

		public Action Opened;
		public Action Closed;
		public Action<string> MessageReceived;
		public Action<byte[]> DataReceived;
		public Action<string> ErrorReceived;

		void OnOpen()
		{
			if defined(PREVIEW)
			{
				var observer = WebSocketObserver.Current;
				if (observer != null)
					try { observer.Opened(this); } catch (Exception e) { Observed(e); }
			}
			if (Opened != null)
				Opened();
		}

		void OnClose()
		{
			if defined(PREVIEW)
			{
				var observer = WebSocketObserver.Current;
				if (observer != null)
					try { observer.Closed(this); } catch (Exception e) { Observed(e); }
			}
			if (Closed != null)
				Closed();
		}

		void OnReceiveMessage(string message)
		{
			if defined(PREVIEW)
				ObserveMessage(false, message, null);
			if (MessageReceived != null)
				MessageReceived(message);
		}

		void OnReceiveData(byte[] data)
		{
			if defined(PREVIEW)
				ObserveMessage(false, null, data);
			if (DataReceived != null)
				DataReceived(data);
		}

		void OnError(string error)
		{
			if defined(PREVIEW)
			{
				var observer = WebSocketObserver.Current;
				if (observer != null)
					try { observer.Failed(this, error); } catch (Exception e) { Observed(e); }
			}
			if (ErrorReceived != null)
				ErrorReceived(error);
		}

		public WebSocketClient(string uri, string[] protocols)
		{
			_uri = uri;
			_protocols = protocols ?? new string[0];
			if defined(iOS) {
				_client = new URLSession.WebSocketClient();
			} else if defined(Android) {
				_client = new AndroidNative.WebSocketClient();
			} else if defined(DOTNET) {
				_client = new DotNetNative.WebSocketClient();
			} else {
				throw new Exception("WebSocket is not supported on this platform");
			}
			_client.Create(uri, protocols, OnOpen, OnClose, OnError, OnReceiveMessage, OnReceiveData);
		}

		public void Send(string data)
		{
			if defined(PREVIEW)
				ObserveMessage(true, data, null);
			_client.Send(data);
		}

		public void Send(byte[] data)
		{
			if defined(PREVIEW)
				ObserveMessage(true, null, data);
			_client.Send(data);
		}

		public void Connect()
		{
			if defined(PREVIEW)
			{
				var observer = WebSocketObserver.Current;
				if (observer != null)
					try { observer.Connecting(this); } catch (Exception e) { Observed(e); }
			}
			_client.Connect();
		}

		public void Close()
		{
			_client.Close();
		}

		void ObserveMessage(bool outgoing, string text, byte[] data)
		{
			var observer = WebSocketObserver.Current;
			if (observer != null)
				try { observer.Message(this, outgoing, text, data); } catch (Exception e) { Observed(e); }
		}

		static void Observed(Exception e)
		{
			Uno.Diagnostics.Log.Error("WebSocketObserver: " + e.Message);
		}
	}

	internal interface IWebSocketClient
	{
		void Create(string uri,
			string[] protocols,
			Action open,
			Action close,
			Action<string> error,
			Action<string> receiveMessage,
			Action<byte[]> receiveData);
		void Send(string data);
		void Send(byte[] data);
		void Connect();
		void Close();
	}
}
