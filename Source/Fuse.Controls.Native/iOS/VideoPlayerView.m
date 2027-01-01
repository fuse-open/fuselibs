
#import "VideoPlayerView.h"
#import <CoreImage/CoreImage.h>

@implementation VideoPlayerView

	@synthesize player;
	@synthesize playerLayer;
	@synthesize onLoadingCallback;
	@synthesize onReadyCallback;
	@synthesize onCompleteCallback;
	@synthesize onErrorCallback;
	@synthesize onFrameAvailableCallback;


	+ (Class)layerClass {
		return [AVPlayerLayer class];
	}

	- (instancetype)initWithFrame:(CGRect)frame {
		self = [super initWithFrame:frame];
		if (self) {
			self.player = [[AVPlayer alloc] init];
			self.playerLayer = (AVPlayerLayer *)self.layer;
			self.playerLayer.videoGravity = AVLayerVideoGravityResizeAspect;
			self.playerLayer.player = self.player;
		}
		return self;
	}

	- (void)layoutSubviews {
		[super layoutSubviews];
		self.playerLayer.frame = self.bounds;
	}

	- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context
	{
		AVPlayer * player = (AVPlayer *)object;
		CGSize size = [[player currentItem] presentationSize];
		CGFloat screenScale = [[UIScreen mainScreen] scale];

		if ([keyPath isEqualToString:@"currentItem.status"]) {
			if ([player currentItem].status == AVPlayerItemStatusReadyToPlay) {
				if (onReadyCallback != NULL)
					onReadyCallback();
			}
			else if ([player currentItem].status == AVPlayerItemStatusFailed) {
				if (onErrorCallback != NULL)
					onErrorCallback([player currentItem].error.localizedDescription);
			}
		} else if ([keyPath isEqualToString:@"currentItem.playbackLikelyToKeepUp"]) {
			if ([player currentItem].playbackLikelyToKeepUp) {
				if (onFrameAvailableCallback != NULL)
					onFrameAvailableCallback();
			}else {
				if ([player currentItem].playbackBufferEmpty)
					if (onLoadingCallback != NULL)
						onLoadingCallback();
			}
		} else if ([keyPath isEqualToString:@"currentItem.playbackBufferFull"]) {
			if ([player currentItem].playbackBufferFull) {
				if (onFrameAvailableCallback != NULL)
					onFrameAvailableCallback();
			}
		} else if ([keyPath isEqualToString:@"currentItem.playbackBufferEmpty"]) {
			if ([player currentItem].playbackBufferEmpty) {
				if (onLoadingCallback != NULL)
					onLoadingCallback();
			} else {
				if ([player currentItem].playbackLikelyToKeepUp) {
					if (onFrameAvailableCallback != NULL)
						onFrameAvailableCallback();
				}
			}
		} else {
			[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
		}
	}

	- (void)contentDidFinishPlaying:(NSNotification *)notification
	{
		if (onCompleteCallback != NULL)
			onCompleteCallback();
	}

	+ (void)findVideosInView:(UIView *)view result:(NSMutableArray<VideoPlayerView *> *)result
	{
		if (view.hidden)
			return;
		if ([view isKindOfClass:[VideoPlayerView class]] && ((VideoPlayerView *)view).playerLayer.readyForDisplay)
			[result addObject:(VideoPlayerView *)view];
		for (UIView *child in view.subviews)
			[self findVideosInView:child result:result];
	}

	- (CGImagePropertyOrientation)frameOrientation
	{
		for (AVPlayerItemTrack *track in self.player.currentItem.tracks)
		{
			if (![track.assetTrack.mediaType isEqualToString:AVMediaTypeVideo])
				continue;
			CGAffineTransform t = track.assetTrack.preferredTransform;
			NSInteger quarterTurns = lround(atan2(t.b, t.a) / M_PI_2);
			if (quarterTurns == 1)
				return kCGImagePropertyOrientationRight;
			if (quarterTurns == -1)
				return kCGImagePropertyOrientationLeft;
			if (quarterTurns != 0)
				return kCGImagePropertyOrientationDown;
			break;
		}
		return kCGImagePropertyOrientationUp;
	}

	- (CALayer *)addFrameLayer:(CVPixelBufferRef)pixelBuffer context:(CIContext *)context
	{
		CIImage *frame = [[CIImage imageWithCVPixelBuffer:pixelBuffer] imageByApplyingCGOrientation:[self frameOrientation]];
		CGImageRef image = [context createCGImage:frame fromRect:frame.extent];
		if (image == NULL)
			return nil;

		BOOL isFill = [self.playerLayer.videoGravity isEqualToString:AVLayerVideoGravityResizeAspectFill];
		CALayer *layer = [CALayer layer];
		layer.frame = isFill ? self.playerLayer.bounds : self.playerLayer.videoRect;
		layer.contentsGravity = isFill ? kCAGravityResizeAspectFill : kCAGravityResize;
		layer.masksToBounds = YES;
		layer.contents = (__bridge id)image;
		[self.playerLayer insertSublayer:layer atIndex:0];
		CGImageRelease(image);
		return layer;
	}

	+ (NSArray<CALayer *> *)addFrameLayersInView:(UIView *)view
	{
		NSMutableArray<VideoPlayerView *> *videos = [NSMutableArray array];
		[self findVideosInView:view result:videos];
		NSMutableArray<CALayer *> *layers = [NSMutableArray array];
		if (videos.count == 0)
			return layers;

		CIContext *context = [CIContext context];
		NSMapTable<VideoPlayerView *, AVPlayerItemVideoOutput *> *outputs = [NSMapTable strongToStrongObjectsMapTable];
		for (VideoPlayerView *video in videos)
		{
			CVPixelBufferRef pixelBuffer = NULL;
			if (@available(iOS 16.0, *))
				pixelBuffer = [video.playerLayer copyDisplayedPixelBuffer];
			if (pixelBuffer != NULL)
			{
				CALayer *layer = [video addFrameLayer:pixelBuffer context:context];
				if (layer != nil)
					[layers addObject:layer];
				CVPixelBufferRelease(pixelBuffer);
				continue;
			}

			AVPlayerItemVideoOutput *output = [[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithUnsignedInt:kCVPixelFormatType_32BGRA] forKey:(id)kCVPixelBufferPixelFormatTypeKey]];
			[video.player.currentItem addOutput:output];
			[outputs setObject:output forKey:video];
		}

		CFTimeInterval started = CACurrentMediaTime();
		while (outputs.count > 0)
		{
			BOOL isLate = CACurrentMediaTime() - started > 0.5;
			for (VideoPlayerView *video in outputs.keyEnumerator.allObjects)
			{
				AVPlayerItemVideoOutput *output = [outputs objectForKey:video];
				AVPlayerItem *item = video.player.currentItem;
				CVPixelBufferRef pixelBuffer = [output copyPixelBufferForItemTime:item.currentTime itemTimeForDisplay:NULL];
				if (pixelBuffer == NULL && !isLate)
					continue;

				if (pixelBuffer != NULL)
				{
					CALayer *layer = [video addFrameLayer:pixelBuffer context:context];
					if (layer != nil)
						[layers addObject:layer];
					CVPixelBufferRelease(pixelBuffer);
				}
				[item removeOutput:output];
				[outputs removeObjectForKey:video];
			}
			if (outputs.count > 0)
				[NSThread sleepForTimeInterval:0.004];
		}
		return layers;
	}
@end
