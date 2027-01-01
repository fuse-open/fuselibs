using Uno;
using Uno.Collections;
using Uno.Graphics;
using Uno.IO;
using Fuse;
using Fuse.Controls;
using Uno.Testing;
using FuseTest;
using Fuse.Resources;
using Fuse.Elements;

namespace Fuse.Controls.Test
{
	public class PanelTest : TestBase
	{
		[Test]
		public void AllElementProps()
		{
			var p = new Panel();
			ElementPropertyTester.All(p);
		}

		[Test]
		public void AllElementLayoutTest()
		{
			var p = new Panel();
			ElementLayoutTester.All(p);
		}

		[Test]
		public void AddChildrensTest()
		{
			var panel = new Panel();
			PanelTester.AddChildrensTest(panel);
		}

		[Test]
		public void AddAndRemoveChildrensTest()
		{
			var panel = new Panel();
			PanelTester.AddAndRemoveChildrensTest(panel);
		}

		[Test]
		public void HasChildrenTest()
		{
			var panel = new Panel();
			PanelTester.HasChildrenTest(panel);
		}

		[Test]
		public void LayoutAlignment()
		{
			var panel = new Panel();
			PanelTester.LayoutAlignment(panel);
		}

		[Test]
		public void SnappingToPixels()
		{
			var panel = new Panel();
			PanelTester.SnappingToPixels(panel);
		}

		[Test]
		public void MaxAndMinWidthTest()
		{
			var panel = new Panel();
			PanelTester.MaxAndMinWidthTest(panel);
		}

		[Test]
		public void MaxAndMinHeightTest()
		{
			var panel = new Panel();
			PanelTester.MaxAndMinHeightTest(panel);
		}

		[Test]
		public void LayoutCenterAlignment()
		{
			var parent = new Panel();

			using (var root = TestRootPanel.CreateWithChild(parent))
			{
				var child1 = new Panel();
				child1.Margin = float4( 10, 5, 20, 15 );
				child1.Width = 100;
				child1.Height = 50;
				child1.Alignment = Alignment.Left;
				parent.Children.Add( child1 );

				var child2 = new Panel();
				child2.Margin = float4( 10, 5, 0, 15 );
				child2.Width = 300;
				child2.Height = 200;
				child2.Alignment = Alignment.Top;
				parent.Children.Add( child2 );

				root.Layout(int2(320, 240));
				LayoutTestHelper.TestElementLayout(child1, float2(100, 50), float2(10, 240/2 - (50-5+15)/2));
				LayoutTestHelper.TestElementLayout(child2, float2(300, 200), float2(320/2 - (300-10)/2, 5));
			}
		}

		[Test]
		public void PanelPaddingTest()
		{
			var parent = new Panel();
			using (var root = TestRootPanel.CreateWithChild(parent))
			{
				PanelTester.FillPanelProperties(parent, float4( 0, 0, 0, 0 ), 200, 50, Alignment.TopLeft);
				parent.Padding = float4(11,12,13,7);

				var child = new Panel();
				parent.Children.Add(child);

				root.Layout(int2(1000,500));
				LayoutTestHelper.TestElementLayout(child, float2(200-11-13,50-7-12), float2(11,12));

				parent.Padding = float4(0,0,0,0);
				root.Layout(int2(1000,500));
				LayoutTestHelper.TestElementLayout(child, float2(200,50), float2(0,0));
			}
		}

		[Test]
		public void LayoutOffset()
		{
			var p = new UX.Panel.LayoutOffset();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000,400)))
			{
				LayoutTestHelper.TestElementLayout(p.r1, float2(10,10), float2(2,3) );
				LayoutTestHelper.TestElementLayout(p.r2, float2(10,10), float2(1000-13,400-14) );
				LayoutTestHelper.TestElementLayout(p.r3, float2(10,10), float2(750-5,300-5));
			}
		}

		[Test]
		public void ElementAnchor()
		{
			var p = new UX.Panel.ElementAnchor();
			using (var root = TestRootPanel.CreateWithChild(p, int2(400,1000)))
			{
				LayoutTestHelper.TestElementLayout(p.r1, float2(50,30), float2(150,500-15));
				LayoutTestHelper.TestElementLayout(p.r2, float2(20,10), float2(-6,1000-8));
			}
		}

		[Test]
		public void MaxWidthHeight()
		{
			var p = new UX.Panel.MaxWidthHeight();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				Assert.AreEqual(float2(500,400), p.P1.ActualSize);
				Assert.AreEqual(float2(200,600), p.P2.ActualSize);
				Assert.AreEqual(float2(200,400), p.P3.ActualSize);
				Assert.AreEqual(float2(200,400), p.P4.ActualSize);
				Assert.AreEqual(float2(500,600), p.P5.ActualSize);
				Assert.AreEqual(float2(200,400), p.P6.ActualSize);
				Assert.AreEqual(float2(100,300), p.P7.ActualSize);
			}
		}

		[Test]
		public void InvalidateDepend()
		{
			var p = new UX.Panel.InvalidateDepend();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				root.Layout(int2(1000));
				p.T1.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.T1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.P1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.NothingChanged, p.P2.LayoutDirty);

				root.Layout(int2(1000));
				p.T2.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.T2.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.P3.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);

				root.Layout(int2(1000));
				p.GP2.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.GP2.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.G1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);

				root.Layout(int2(1000));
				p.T3.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.T3.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.GP1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.G1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);

				root.Layout(int2(1000));
				p.N1.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.N1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.T3.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.GP1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.G1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);

				root.Layout(int2(1000));
				p.GP3.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.GP3.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.G1.LayoutDirty);

				root.Layout(int2(1000));
				p.N2.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.N2.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.T4.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.G1.LayoutDirty);

				root.Layout(int2(1000));
				p.N3.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.N3.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.P4.LayoutDirty);

				root.Layout(int2(1000));
				p.SD1.InvalidateLayout();
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.SD1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.ST1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.MarginBoxChanged, p.S1.LayoutDirty);
				Assert.AreEqual(InvalidateLayoutReason.ChildChanged, p.LayoutDirty);
			}
		}

		[Test]
		public void Issue1063()
		{
			var p = new UX.Panel.RemovingAnimationRoot();
			using (var root = TestRootPanel.CreateWithChild(p, int2(1000)))
			{
				root.IncrementFrame();

				p.innerPanel.Value = false;
				root.IncrementFrame(0.1f);
				Assert.IsTrue(p.B.Children.Contains(p.C));
				root.IncrementFrame(2);
				root.IncrementFrame(0.1f); //TODO: shouldn't be required (one frame delayed)
				Assert.IsFalse(p.B.Children.Contains(p.C));

				//reenabled while deleting.
				p.innerPanel.Value = true;
				Assert.IsTrue(p.B.Children.Contains(p.C));
				p.innerPanel.Value = false;
				root.IncrementFrame(0.1f);
				root.IncrementFrame(0.1f);
				p.innerPanel.Value = true;
				Assert.IsTrue(p.B.Children.Contains(p.C));

				//remove outer while removing
				p.innerPanel.Value = false;
				root.IncrementFrame(0.1f);
				p.outerPanel.Value = false;
				root.IncrementFrame(0.1f);
				Assert.IsFalse(p.A.Children.Contains(p.B));
				Assert.IsFalse(p.B.Children.Contains(p.C));

				p.outerPanel.Value = true;
				root.IncrementFrame(0.1f);
				Assert.IsTrue(p.A.Children.Contains(p.B));
				Assert.IsFalse(p.B.Children.Contains(p.C));

				//remove inner while outer not visible
				p.innerPanel.Value = true;
				root.IncrementFrame(0.1f);
				Assert.IsTrue(p.B.Children.Contains(p.C));

				p.outerPanel.Value = false;
				root.PumpDeferred();
				Assert.IsFalse(p.A.Children.Contains(p.B));

				p.innerPanel.Value = false;
				root.PumpDeferred();
				Assert.IsFalse(p.B.Children.Contains(p.C));
			}
		}

		[Test]
		public void ZOrder()
		{
			var p = new UX.Panel.ZOrderTest();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				var order = new Panel[]{ p.B2, p.B1, p.S2, p.S1, p.S3, p.O2, p.O1 };
				for (int i=0; i < p.VisualChildCount ; i++)
					Assert.AreEqual(order[i], p.GetZOrderChild(i));

				p.S1.ZOffset = 2;
				p.O1.ZOffset = -1;
				order = new Panel[]{ p.B2, p.B1, p.S2, p.S3, p.S1, p.O1, p.O2 };
				for (int i=0; i < p.VisualChildCount ; i++)
					Assert.AreEqual(order[i], p.GetZOrderChild(i));
			}
		}

		[Test]
		public void MinSequence()
		{
			var p = new UX.Panel.MinSequence();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
 				Assert.AreEqual( float2(75,20), p.c1.ActualSize);
 				Assert.AreEqual( float2(75,20), p.c2.ActualSize);
 				Assert.AreEqual( float2(75,20), p.c3.ActualSize);
 				Assert.AreEqual( float2(75,20), p.c4.ActualSize);
 				Assert.AreEqual( float2(75,20), p.c5.ActualSize);

				Assert.AreEqual( float2(75,20), p.a.ActualSize );
 				Assert.AreEqual( float2(75,20), p.d.ActualSize);
			}
		}

		[Test]
		public void MinAspect()
		{
			var p = new UX.Panel.MinAspect();
			using (var root = TestRootPanel.CreateWithChild(p))
			{
				Assert.AreEqual( float2(20,20), p.a.ActualSize );
			}
		}

		class CaptureResults
		{
			public readonly List<string> Paths = new List<string>();
			public readonly List<string> Errors = new List<string>();

			public void Resolve(string path) { Paths.Add(path); }
			public void Reject(Exception e) { Errors.Add(e.Message); }

			public void DeleteFiles()
			{
				foreach (var path in Paths)
					if (File.Exists(path))
						File.Delete(path);
			}
		}

		[Test]
		public extern(DOTNET) void CaptureBackToBack()
		{
			var results = new CaptureResults();
			var panel = new Panel { Width = 20, Height = 10, Color = float4(1, 0, 0, 1) };
			try
			{
				using (var root = TestRootPanel.CreateWithChild(panel, int2(50)))
				{
					for (var i = 0; i < 3; i++)
						panel.Capture(results.Resolve, results.Reject);
					using (var fb = root.CaptureDraw()) { }

					Assert.AreEqual(3, results.Paths.Count + results.Errors.Count);
					for (var i = 0; i < results.Paths.Count; i++)
					{
						Assert.IsTrue(File.Exists(results.Paths[i]));
						Assert.AreEqual(i, results.Paths.IndexOf(results.Paths[i]));
					}
				}
			}
			finally
			{
				results.DeleteFiles();
			}
		}

		[Test]
		public extern(DOTNET) void CaptureUndrawn()
		{
			var results = new CaptureResults();
			var empty = new Panel { Width = 20, Height = 10 };
			var transparent = new Panel { Width = 20, Height = 10, Color = float4(1, 0, 0, 1), Opacity = 0.5f };
			var outside = new Panel { Width = 20, Height = 10, Color = float4(1, 0, 0, 1), Offset = float2(500, 0) };
			var frozen = new Panel { Width = 20, Height = 10, Color = float4(1, 0, 0, 1), IsFrozen = true };
			var parent = new Panel();
			var panels = new[] { empty, transparent, outside, frozen };
			foreach (var p in panels)
				parent.Children.Add(p);
			try
			{
				using (var root = TestRootPanel.CreateWithChild(parent, int2(50)))
				{
					using (var fb = root.CaptureDraw()) { }
					root.StepFrame();
					Assert.IsTrue(frozen.TestHasFreezePrepared);

					for (var i = 0; i < panels.Length; i++)
					{
						panels[i].Capture(results.Resolve, results.Reject);
						using (var fb = root.CaptureDraw()) { }
						Assert.AreEqual(i + 1, results.Paths.Count + results.Errors.Count);
					}
				}
			}
			finally
			{
				results.DeleteFiles();
			}
		}

		[Test]
		public void CaptureRejected()
		{
			var results = new CaptureResults();
			var panel = new Panel { Width = 20, Height = 10, Color = float4(1, 0, 0, 1) };
			panel.Capture(results.Resolve, results.Reject);
			Assert.AreEqual(1, results.Errors.Count);
			Assert.AreEqual("Panel is not rooted", results.Errors[0]);

			using (var root = TestRootPanel.CreateWithChild(panel, int2(50)))
			{
				panel.Visibility = Visibility.Hidden;
				panel.Capture(results.Resolve, results.Reject);
				Assert.AreEqual(2, results.Errors.Count);
				Assert.AreEqual("Panel is not visible", results.Errors[1]);

				panel.Visibility = Visibility.Visible;
				panel.Capture(results.Resolve, results.Reject);
				Assert.AreEqual(2, results.Errors.Count);
				panel.Visibility = Visibility.Hidden;
				Assert.AreEqual(3, results.Errors.Count);
				Assert.AreEqual("Panel is not visible", results.Errors[2]);

				panel.Visibility = Visibility.Visible;
				panel.Capture(results.Resolve, results.Reject);
				panel.Capture(results.Resolve, results.Reject);
				Assert.AreEqual(3, results.Errors.Count);
				root.Children.Remove(panel);
				Assert.AreEqual(5, results.Errors.Count);
				Assert.AreEqual("Panel is not rooted", results.Errors[4]);
			}
			Assert.AreEqual(0, results.Paths.Count);
		}

		[Test]
		public extern(DOTNET) void CaptureSavePngWritesValidPng()
		{
			const int width = 16;
			const int height = 12;
			var data = new byte[width * height * 4];
			for (var i = 0; i < data.Length; i += 4)
			{
				data[i] = 200;
				data[i + 1] = 100;
				data[i + 2] = 50;
				data[i + 3] = 255;
			}

			var cacheDir = Directory.GetUserDirectory(UserDirectory.Cache);
			if (!Directory.Exists(cacheDir))
				Directory.CreateDirectory(cacheDir);

			var path = Uno.IO.Path.Combine(cacheDir, "panel-capture-test-" + Guid.NewGuid().ToString() + ".png");
			try
			{
				var panel = new Panel();
				panel.SavePng(data, width, height, path);

				Assert.IsTrue(File.Exists(path));
				var bytes = File.ReadAllBytes(path);
				Assert.IsTrue(bytes.Length > 24);

				// PNG signature
				Assert.AreEqual((byte)0x89, bytes[0]);
				Assert.AreEqual((byte)0x50, bytes[1]);
				Assert.AreEqual((byte)0x4E, bytes[2]);
				Assert.AreEqual((byte)0x47, bytes[3]);
				Assert.AreEqual((byte)0x0D, bytes[4]);
				Assert.AreEqual((byte)0x0A, bytes[5]);
				Assert.AreEqual((byte)0x1A, bytes[6]);
				Assert.AreEqual((byte)0x0A, bytes[7]);

				// IHDR chunk header + big-endian dimensions
				Assert.AreEqual((byte)'I', bytes[12]);
				Assert.AreEqual((byte)'H', bytes[13]);
				Assert.AreEqual((byte)'D', bytes[14]);
				Assert.AreEqual((byte)'R', bytes[15]);
				int pngWidth = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
				int pngHeight = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
				Assert.AreEqual(width, pngWidth);
				Assert.AreEqual(height, pngHeight);
			}
			finally
			{
				if (File.Exists(path))
					File.Delete(path);
			}
		}
	}
}
