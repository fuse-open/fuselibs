package com.fuse.webview;
import com.foreign.Uno.Action_String;
import android.webkit.JavascriptInterface;

public class JsInterface
{
	Action_String _handler;
	public JsInterface(Action_String handler)
	{
		_handler = handler;
	}

	public void dispose()
	{
		_handler = null;
	}

	@JavascriptInterface
	public void onResult(String result)
	{
		Action_String handler = _handler;
		if (handler != null)
			handler.run(result);
	}
}
