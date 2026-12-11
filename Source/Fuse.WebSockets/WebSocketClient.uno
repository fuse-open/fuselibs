using Uno;
using Uno.Collections;

namespace Fuse.WebSocket
{
	public class WebSocketClient : IDisposable
	{
		IWebSocketClient _client; // Used and cleared (Dispose) on one thread: the JavaScript thread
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

		// (Not observed once disposed: the observer would keep this again.)
		public void Send(string data)
		{
			var client = _client;
			if (client == null)
				return;
			if defined(PREVIEW)
				ObserveMessage(true, data, null);
			client.Send(data);
		}

		public void Send(byte[] data)
		{
			var client = _client;
			if (client == null)
				return;
			if defined(PREVIEW)
				ObserveMessage(true, null, data);
			client.Send(data);
		}

		public void Connect()
		{
			var client = _client;
			if (client == null)
				return;
			if defined(PREVIEW)
			{
				var observer = WebSocketObserver.Current;
				if (observer != null)
					try { observer.Connecting(this); } catch (Exception e) { Observed(e); }
			}
			client.Connect();
		}

		public void Close()
		{
			var client = _client;
			if (client != null)
				client.Close();
		}

		/** Tears the connection down without any more events. The native socket's callbacks keep
			this, and the platform client, which this keeps: a client that is not disposed is never
			freed. (The handlers are left as they are: native threads may be reading them.) */
		public void Dispose()
		{
			var client = _client;
			_client = null;
			var disposable = client as IDisposable;
			if (disposable != null)
				disposable.Dispose();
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
