using Uno;

namespace Fuse.WebSocket
{
	/** Is told what WebSockets do, for tools such as fuse-preview's dashboard.

		Only preview builds call it (PREVIEW is defined), so it costs other builds nothing.
		A socket opened before the observer was set is first seen at its next event. The calls
		come on the thread that sends or receives; an observer's exceptions are logged.
	*/
	public interface IWebSocketObserver
	{
		void Connecting(WebSocketClient socket);
		void Opened(WebSocketClient socket);
		/** A message sent (outgoing true) or received: text, or else data. */
		void Message(WebSocketClient socket, bool outgoing, string text, byte[] data);
		void Failed(WebSocketClient socket, string error);
		void Closed(WebSocketClient socket);
	}

	public static class WebSocketObserver
	{
		public static IWebSocketObserver Current;
	}
}
