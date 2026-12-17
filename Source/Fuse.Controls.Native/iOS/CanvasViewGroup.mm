#import "CanvasViewGroup.h"

@interface CanvasLayer : CALayer

@property (copy) DrawCallback onDrawCallback;

@property CGFloat translateX;
@property CGFloat translateY;

@end

@implementation CanvasLayer

-(void)drawInContext:(CGContextRef)ctx {
	[self removeAllAnimations];
	[super drawInContext:ctx];
	if (self.onDrawCallback != NULL)
	{
		CGContextTranslateCTM(ctx, self.translateX, self.translateY);

		CGAffineTransform t = CGContextGetCTM(ctx);

		CGFloat scaleX = sqrt((t.a * t.a) + (t.b + t.b));
		CGFloat scaleY = sqrt((t.c * t.c) + (t.d * t.d));

		CGAffineTransform scale = CGAffineTransformInvert(CGAffineTransformMakeScale(scaleX, scaleY));
		CGContextConcatCTM(ctx, scale);

		self.onDrawCallback(ctx);
	}
}

@end

@implementation CanvasViewGroup {
	CanvasLayer* _canvasLayer;
	BOOL _simpleFill;
	CGFloat _simpleRadius;
}

-(instancetype)initWithDensity:(CGFloat)density {
	if (self = [super init])
	{
		_canvasLayer = [[CanvasLayer alloc] init];
		_canvasLayer.shouldRasterize = false;
		_canvasLayer.contentsScale = density;
		_canvasLayer.drawsAsynchronously = true;
		_canvasLayer.actions = @{
			@"onOrderIn": [NSNull null],
			@"onOrderOut": [NSNull null],
			@"sublayers": [NSNull null],
			@"contents": [NSNull null],
			@"bounds": [NSNull null],
			@"position": [NSNull null],
			@"backgroundColor": [NSNull null],
			@"cornerRadius": [NSNull null]
		};
		[self.layer addSublayer:_canvasLayer];
	}
	return self;
}

-(void)setRenderBounds:(CGRect)bounds {
	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	_canvasLayer.frame = bounds;
	_canvasLayer.translateX = -bounds.origin.x;
	_canvasLayer.translateY = -bounds.origin.y;
	if (_simpleFill)
		_canvasLayer.cornerRadius = MIN(_simpleRadius, MIN(bounds.size.width, bounds.size.height) * 0.5);
	else
		[_canvasLayer setNeedsDisplay];
	[CATransaction commit];
}

-(void)setNeedsDisplay {
	if (!_simpleFill)
		[_canvasLayer setNeedsDisplay];
	[super setNeedsDisplay];
}

-(void)setSimpleFill:(BOOL)on r:(CGFloat)r g:(CGFloat)g b:(CGFloat)b a:(CGFloat)a radius:(CGFloat)radius {
	if (on)
	{
		CGFloat limit = MIN(_canvasLayer.bounds.size.width, _canvasLayer.bounds.size.height) * 0.5;
		CGColorRef color = CGColorCreateGenericRGB(r, g, b, a);
		[CATransaction begin];
		[CATransaction setDisableActions:YES];
		if (!_simpleFill)
			_canvasLayer.contents = nil;
		_simpleFill = YES;
		_canvasLayer.backgroundColor = color;
		_simpleRadius = radius;
		_canvasLayer.cornerRadius = MIN(radius, limit);
		[CATransaction commit];
		CGColorRelease(color);
	}
	else if (_simpleFill)
	{
		_simpleFill = NO;
		[CATransaction begin];
		[CATransaction setDisableActions:YES];
		_canvasLayer.backgroundColor = nil;
		_canvasLayer.cornerRadius = 0;
		[CATransaction commit];
		[_canvasLayer setNeedsDisplay];
	}
}

-(void)setOnDrawCallback:(DrawCallback)callback {
	_canvasLayer.onDrawCallback = callback;
}

-(DrawCallback)onDrawCallback {
	return _canvasLayer.onDrawCallback;
}

@end