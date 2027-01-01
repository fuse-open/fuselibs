using Uno;
using Uno.Compiler.ExportTargetInterop;

namespace Fuse.Controls.Native.iOS
{
	[Require("source.include", "UIKit/UIKit.h")]
	[Require("source.include", "iOS/VideoPlayerView.h")]
	[Require("xcode.framework", "CoreImage.framework")]
	extern(iOS) internal static class ViewCapture
	{
		public static void SavePng(ViewHandle view, float2 origin, int2 pixelSize, float zoom, string path)
		{
			var error = SavePng(view.NativeHandle, origin.X, origin.Y, pixelSize.X, pixelSize.Y, zoom, path);
			if (error != null)
				throw new Exception("Failed to capture view: " + error);
		}

		[Foreign(Language.ObjC)]
		static string SavePng(ObjC.Object handle, float x, float y, int width, int height, float zoom, string path)
		@{
			UIView* view = (UIView*)handle;
			CGRect rect = view.bounds;
			rect.origin = CGPointMake(-x, -y);

			UIGraphicsImageRendererFormat* format = [UIGraphicsImageRendererFormat defaultFormat];
			format.scale = zoom;
			format.opaque = NO;
			format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
			CGRect full = CGRectMake(0, 0, (CGFloat)width / zoom, (CGFloat)height / zoom);
			UIGraphicsImageRenderer* renderer = [[UIGraphicsImageRenderer alloc] initWithSize:full.size format:format];

			NSArray<CALayer*>* videoFrames = [VideoPlayerView addFrameLayersInView:view];
			UIImage* content = [renderer imageWithActions:^(UIGraphicsImageRendererContext* context) {
				BOOL hasSnapshot = [view drawViewHierarchyInRect:rect afterScreenUpdates:YES];
				if (hasSnapshot && CGRectContainsRect(rect, full))
					return;

				if (hasSnapshot)
				{
					CGContextAddRect(context.CGContext, full);
					CGContextAddRect(context.CGContext, rect);
					CGContextEOClip(context.CGContext);
				}

				CGContextTranslateCTM(context.CGContext, -x, -y);
				[view.layer renderInContext:context.CGContext];
			}];

			for (CALayer* frame in videoFrames)
				[frame removeFromSuperlayer];

			NSData* data = [renderer PNGDataWithActions:^(UIGraphicsImageRendererContext* context) {
				[[UIColor whiteColor] setFill];
				[context fillRect:full];
				[content drawInRect:full];
			}];

			NSError* error = nil;
			if (![data writeToFile:path options:NSDataWritingAtomic error:&error])
				return error != nil ? error.localizedDescription : @"No image";

			return nil;
		@}
	}
}
