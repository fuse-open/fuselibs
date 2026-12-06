using Uno;
using Uno.Collections;
using Uno.Testing;

using Fuse;
using Fuse.Controls;
using FuseTest;

namespace Fuse.Leaks.Test
{
	public class MapViewTest : TestBase
	{
		static List<WeakReference<MapView>> _maps = new List<WeakReference<MapView>>();

		[Test]
		[Ignore("Needs the C++ backend (reference counting)", "DOTNET")]
		public void MapViewWithMarkerFreed()
		{
			_maps.Clear();
			LeakCheck.CountKept(NewMap);
			var count = new ImageSourceTest.CountAlive<MapView>(_maps);
			LeakCheck.InPool(count.Run);
			Assert.IsTrue(count.Alive <= 1, "Kept " + count.Alive + " of " + _maps.Count + " maps");
			_maps.Clear();
		}

		static Node NewMap()
		{
			var map = new MapView { Height = 4 };
			map.Children.Add(new MapMarker());
			map.Children.Add(new MapOverlay());
			_maps.Add(new WeakReference<MapView>(map));
			return map;
		}
	}
}
