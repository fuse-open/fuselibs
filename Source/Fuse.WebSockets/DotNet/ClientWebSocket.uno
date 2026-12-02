using Uno;
using Uno.Compiler.ExportTargetInterop;

// Bindings for the parts of .NET's built-in System.Net.WebSockets.ClientWebSocket
// (and the task types it uses) that DotNetNative.WebSocketClient needs.
namespace DotNetNative
{
	[DotNetType("System.Uri")]
	extern(DOTNET) class Uri
	{
		public extern Uri(string uriString);
	}

	[DotNetType("System.Threading.CancellationToken")]
	extern(DOTNET) struct CancellationToken
	{
		public static extern CancellationToken None { get; }
	}

	[DotNetType("System.ArraySegment`1")]
	extern(DOTNET) struct ArraySegment<T>
	{
		public extern ArraySegment(T[] array, int offset, int count);
	}

	[DotNetType("System.Threading.Tasks.Task")]
	extern(DOTNET) class Task
	{
		public static extern Task CompletedTask { get; }
		public static extern Task Delay(int millisecondsDelay);
		public extern bool IsFaulted { get; }
		public extern bool IsCanceled { get; }
		public extern Exception Exception { get; }
		public extern Task ContinueWith(Action<Task> continuationAction);
		public extern void Wait();
	}

	[DotNetType("System.Threading.Tasks.Task`1")]
	extern(DOTNET) class Task<T> : Task
	{
		public extern T Result { get; }
	}

	[DotNetType("System.Net.WebSockets.WebSocketMessageType")]
	extern(DOTNET) enum WebSocketMessageType
	{
		Text = 0,
		Binary = 1,
		Close = 2
	}

	[DotNetType("System.Net.WebSockets.WebSocketCloseStatus")]
	extern(DOTNET) enum WebSocketCloseStatus
	{
		NormalClosure = 1000
	}

	[DotNetType("System.Net.WebSockets.WebSocketState")]
	extern(DOTNET) enum WebSocketState
	{
		None = 0,
		Connecting = 1,
		Open = 2,
		CloseSent = 3,
		CloseReceived = 4,
		Closed = 5,
		Aborted = 6
	}

	[DotNetType("System.Net.WebSockets.WebSocketReceiveResult")]
	extern(DOTNET) class WebSocketReceiveResult
	{
		public extern int Count { get; }
		public extern bool EndOfMessage { get; }
		public extern WebSocketMessageType MessageType { get; }
	}

	[DotNetType("System.Net.WebSockets.ClientWebSocketOptions")]
	extern(DOTNET) class ClientWebSocketOptions
	{
		public extern void AddSubProtocol(string subProtocol);
	}

	[DotNetType("System.Net.WebSockets.ClientWebSocket")]
	extern(DOTNET) class ClientWebSocket
	{
		public extern ClientWebSocket();
		public extern ClientWebSocketOptions Options { get; }
		public extern WebSocketState State { get; }
		public extern Task ConnectAsync(Uri uri, CancellationToken cancellationToken);
		public extern Task SendAsync(ArraySegment<byte> buffer, WebSocketMessageType messageType, bool endOfMessage, CancellationToken cancellationToken);
		public extern Task<WebSocketReceiveResult> ReceiveAsync(ArraySegment<byte> buffer, CancellationToken cancellationToken);
		public extern Task CloseOutputAsync(WebSocketCloseStatus closeStatus, string statusDescription, CancellationToken cancellationToken);
		public extern void Abort();
		public extern void Dispose();
	}
}
