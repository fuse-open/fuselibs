using Fuse;
using Uno;
using Fuse.Scripting;
using Fuse.Reactive;
using Uno.UX;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.WebSocket
{
	public abstract class NativeFunctionModule : NativeModule
	{
		static readonly NativeFunctionModule _instance;

		protected NativeFunctionModule(string name)
		{
			if (string.IsNullOrEmpty(name))
				throw new ArgumentNullException(name);

			if (_instance != null) return;
			Resource.SetGlobalKey(_instance = this, name);
		}

		public override void Evaluate(Context c, ModuleResult result)
		{
			result.GetObject(c)["exports"] = new FunctionClosure(c, Create).Callback;
		}

		protected abstract object Create(Context context, object[] args);

		class FunctionClosure
		{
			Context _context;
			Func<Context, object[], object> _callback;

			public FunctionClosure(Context context, Func<Context, object[], object> callback)
			{
				_context = context;
				_callback = callback;
			}

			object function(Context context, object[] args)
			{
				return _callback(_context, args);
			}

			public Callback Callback
			{
				get { return (Callback)this.function; }
			}
		}
	}

	[UXGlobalModule]
	public class WebSocketClientModule : NativeFunctionModule
	{
		public WebSocketClientModule() : base("FuseJS/WebSocketClient")
		{
			this.Reset += this.OnReset;
		}

		public void OnReset(object o, EventArgs e) {

		}

		protected override object Create(Context context, object[] args)
		{
			var wrapper = new WebSocketClientWrapper(args, context.ThreadWorker);
			var exports = wrapper.EvaluateExports(context, null);
			wrapper.ClearMembersOnceEvaluated();
			return exports;
		}
	}

	/*
		One per socket. It keeps the JavaScript EventEmitter (which its functions keep it by), and
		the client, whose callbacks keep it: loops that are only broken once the socket has closed
		(Release). A socket that is still open stays, as in a browser.
	*/
	internal class WebSocketClientWrapper : NativeEventEmitterModule
	{
		WebSocketClient _client; // Read and cleared on the JavaScript thread
		readonly IThreadWorker _worker;
		bool _released;
		bool _closed; // Set by the native socket's callback (a flag: no ordering needed)

		public WebSocketClientWrapper(object[] args, IThreadWorker worker) : base(true, "open", "error", "close", "receive")
		{
			_worker = worker;
			var uri = args.Length > 0 ? args[0] as string : null;

			if (uri == null)
				throw new Exception("Could not get uri to service");

			var protocols = new string[0];
			if (args.Length > 1) {
				object p = args[1];
				if (p is string)
				{
					protocols = new string [] { p as string };
				}
				else if (p is Scripting.Array)
				{
					var arr = p as Scripting.Array;
					protocols = new string[arr.Length];
					for(var i = 0; i < arr.Length; i++)
						protocols[i] = arr[i] as string;
				}
			}

			_client = new WebSocketClient(uri, protocols);
			_client.MessageReceived = MessageReceived;
			_client.DataReceived = DataReceived;
			_client.Opened = Opened;
			_client.ErrorReceived = ErrorReceived;
			_client.Closed = Closed;

			AddMember(new NativeFunction("connect", Connect));
			AddMember(new NativeFunction("send", Send));
			AddMember(new NativeFunction("close", Close));
		}

		internal void ClearMembersOnceEvaluated()
		{
			ClearMembers();
		}

		object Connect(Context c, object[] args)
		{
			// One connection per client (as the browser's WebSocket): once closed, it is released.
			if (_closed)
			{
				Fuse.Diagnostics.UserError("A WebSocketClient cannot connect again after it has closed: make a new one", this);
				return null;
			}
			var client = _client;
			if (client != null)
				client.Connect();
			return null;
		}

		object Send(Context c, object[] args)
		{
			var client = _client;
			if (client == null || _closed)
				return null;
			if (args != null && args.Length > 0)
			{
				var a = args[0];

				if (a is string)
				{
					client.Send(a as string);
				}
				else if (a is byte[])
				{
					var b = a as byte[];
					client.Send(b);
				}
				else
				{
					var obj = a as Scripting.Object;
					if (obj != null && obj["buffer"] != null)
					{
						var b = obj["buffer"] as byte[];
						client.Send(b);
					}
				}
			}
			return null;
		}

		object Close(Context c, object[] args)
		{
			var client = _client;
			if (client != null)
				client.Close();
			return null;
		}

		void Opened()
		{
			Emit("open", "");
		}

		void ErrorReceived(string message)
		{
			Emit("error", message);
		}

		void Closed()
		{
			_closed = true;
			Emit("close", "");
			// "close" is the last event. Released on the JavaScript thread, after the event and
			// with connect/send/close (which use the client there); and not from here, the native
			// socket's callback, which the release lets go of.
			_worker.Invoke(Release);
		}

		void Release(Context context)
		{
			if (_released)
				return;
			_released = true;
			var client = _client;
			_client = null;
			if (client != null)
				client.Dispose();
			DetachEmitter();
		}

		void MessageReceived(string message)
		{
			Emit("receive", message);
		}

		void DataReceived(byte[] data)
		{
			Emit("receive", data);
		}
	}
}
