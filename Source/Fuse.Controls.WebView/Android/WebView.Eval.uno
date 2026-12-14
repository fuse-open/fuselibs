using Uno;
using Uno.UX;
using Uno.Platform;
using Uno.Collections;
using Fuse;
using Fuse.Navigation;
using Uno.Compiler.ExportTargetInterop;
using Fuse.Android.Controls.WebViewUtils.WebViewForeign;

namespace Fuse.Android.Controls.WebViewUtils
{
	extern (Android) sealed internal class EvaluateJsCommand
	{
		readonly Action<string> _handler;
		public readonly string JavaScript;

		public EvaluateJsCommand(string javaScript, Action<string> handler)
		{
			JavaScript = javaScript;
			_handler = handler;
		}

		public void Execute(Java.Object webViewHandle, string expression)
		{
			webViewHandle.LoadUrl("javascript:"+expression);
		}

		public void HandleResult(string result){
			if(_handler!=null)
				_handler(result);
		}
	}

	extern (Android) sealed public class JSEvalRequestManager : IDisposable
	{
		List<EvaluateJsCommand> _evaluateRequests = new List<EvaluateJsCommand>();
		EvaluateJsCommand _currentRequest;
		Java.Object _webViewHandle;
		Java.Object _jsInterface;
		string _interfaceName;
		public JSEvalRequestManager(Java.Object webViewHandle)
		{
			_webViewHandle = webViewHandle;
			_jsInterface = _webViewHandle.AddJavascriptInterface(_interfaceName = "FuseJSInterface", OnJsResult);
		}

		public void Dispose()
		{
			if (_jsInterface != null)
			{
				_webViewHandle.RemoveJavascriptInterface(_interfaceName, _jsInterface);
				_jsInterface = null;
			}
			_evaluateRequests.Clear();
			_currentRequest = null;
		}

		public void EvaluateJs(string js, Action<string> handler)
		{
			if (_jsInterface == null)
				return;
			var cmd = new EvaluateJsCommand(js, handler);
			_evaluateRequests.Add(cmd);
			if(_evaluateRequests.Count==1)
				NextRequest();
		}

		void NextRequest()
		{
			if(_evaluateRequests.Count==0) return;
			_currentRequest = _evaluateRequests[0];
			_evaluateRequests.RemoveAt(0);
			_currentRequest.Execute(_webViewHandle, CreateExpression(_currentRequest.JavaScript));
		}

		string CreateExpression(string original){
			return _interfaceName+".onResult( eval(\'"+original+"\') );";
		}

		void OnJsResult(string result)
		{
			if (_currentRequest == null)
				return;
			_currentRequest.HandleResult(result);
			_currentRequest = null;
			NextRequest();
		}
	}
}
