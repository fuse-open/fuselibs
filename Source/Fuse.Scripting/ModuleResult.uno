using Uno;
using Uno.Collections;
using Uno.Text;
using Uno.Threading;
using Uno.IO;
using Uno.UX;

namespace Fuse.Scripting
{
	public class ModuleResult
	{
		public readonly Context Context;
		public readonly string Id;
		public readonly Module Module;

		readonly Scripting.Object _object;

		public Scripting.Object GetObject(Context c)
		{
			return _object;
		}

		public object GetExports(Context c) { return _object["exports"]; }

		public ScriptException Error { get; internal set; }

		bool _globalKeyListening;
		bool _fileListening;

		public ModuleResult(Context context, string id, Module mod, Scripting.Object obj)
		{
			Context = context;
			Module = mod;
			_object = obj;
			Id = id;

			// Watch global key for changes
			if (Id != null)
			{
				_globalKeyListening = true;
				Uno.UX.Resource.AddGlobalKeyListener(OnGlobalKeyChanged);
			}

			// Watch source file for changes
			if (Module.GetFile() != null)
			{
				Module.GetFile().DataChanged += OnDataChanged;
				_fileListening = true;
			}

			// Other implementations of Module (e.g. NativeModule)
			// can't change at runtime, so just silent ignore
		}

		void OnGlobalKeyChanged(string key)
		{
			if (key == Id) Invalidate();
		}

		List<Action> _invalidateCallbacks = new List<Action>();

		public void AddDependency(Action invalidateCallback)
		{
			lock (_invalidateCallbacks)
				_invalidateCallbacks.Add(invalidateCallback);
		}

		public void RemoveDependency(Action invalidateCallback)
		{
			lock (_invalidateCallbacks)
				_invalidateCallbacks.Remove(invalidateCallback);
		}

		List<ModuleResult> _requiredModules;
		Action _invalidate;

		public void DependOn(ModuleResult module)
		{
			if (_requiredModules == null)
			{
				_requiredModules = new List<ModuleResult>();
				_invalidate = Invalidate;
			}
			if (_requiredModules.Contains(module))
				return;
			_requiredModules.Add(module);
			module.AddDependency(_invalidate);
		}

		void OnDataChanged(object sender, EventArgs args)
		{
			Invalidate();
		}

		public override string ToString()
		{
			if (Id != null) return Id;
			if (Module.GetFile() != null) return Module.GetFile().Name;
			return "(unknown module)";
		}

		/** Marks the module result as invalid. This means the module
			is garbage and should not be used again after all dependants
			are notified.  */
		public void Invalidate()
		{
			// Take copy to avoid stackoverflow on circular dependencies
			// Circular require()-dependencies are legal in JS
			Action[] callbacks = null;
			lock (_invalidateCallbacks)
			{
				callbacks = _invalidateCallbacks.ToArray();
				_invalidateCallbacks.Clear();
			}

			Dispose();

			foreach (var c in callbacks)
				c();
		}

		public void Dispose()
		{
			if (_fileListening)
			{
				Module.GetFile().DataChanged -= OnDataChanged;
				_fileListening = false;
			}

			if (_globalKeyListening)
			{
				Uno.UX.Resource.RemoveGlobalKeyListener(OnGlobalKeyChanged);
				_globalKeyListening = false;
			}

			if (Id != null) Context.DeleteGlobalModuleResult(this);

			Context.Invoke(OnDisposed);
		}

		void OnDisposed(Scripting.Context context)
		{
			if (_requiredModules != null)
			{
				foreach (var module in _requiredModules)
					module.RemoveDependency(_invalidate);
				_requiredModules.Clear();
			}
			lock (_invalidateCallbacks)
				_invalidateCallbacks.Clear();

			if (_object.ContainsKey("disposed"))
			{
				var disposed = _object["disposed"] as Scripting.Array;
				if (disposed != null)
				{
					for (int i = 0; i < disposed.Length; i++)
					{
						var func = (Function)disposed[i];
						if (func != null) func.Call(context);
					}
				}
			}
		}

	}
}
