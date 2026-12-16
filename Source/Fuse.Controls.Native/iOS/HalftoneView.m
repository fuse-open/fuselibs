#import "HalftoneView.h"
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <CoreVideo/CoreVideo.h>

static NSString* const HalftoneShaderSource = @
	"#include <metal_stdlib>\n"
	"using namespace metal;\n"
	"struct Params { float2 sizePt; float spacing; float intensity; float smoothness; float dotTint; float paperTint; float density; };\n"
	"struct VOut { float4 position [[position]]; float2 uv; };\n"
	"vertex VOut halftoneVertex(uint vid [[vertex_id]]) {\n"
	"  float2 p = float2((vid & 1) ? 1.0 : 0.0, (vid & 2) ? 1.0 : 0.0);\n"
	"  VOut o; o.position = float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0); o.uv = p; return o;\n"
	"}\n"
	"fragment float4 halftoneFragment(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]], constant Params& P [[buffer(0)]]) {\n"
	"  constexpr sampler s(filter::linear, address::clamp_to_edge);\n"
	"  float4 c = tex.sample(s, in.uv);\n"
	"  if (c.a <= 0.0) return float4(0.0);\n"
	"  float2 p = in.uv * P.sizePt;\n"
	"  float angle = 0.7853982;\n"
	"  float ca = cos(angle); float sa = sin(angle);\n"
	"  float2 rotTarget = float2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);\n"
	"  float2 rotFloor = (floor(rotTarget / P.spacing) + 0.5) * P.spacing;\n"
	"  float2 target = float2(rotFloor.x * ca + rotFloor.y * sa, -rotFloor.x * sa + rotFloor.y * ca);\n"
	"  float lum = 1.0 - dot(c.rgb * c.rgb, float3(0.299, 0.587, 0.114));\n"
	"  float dotSize = (1.0 - sqrt(max(lum, 0.0) / 3.14159265)) * P.spacing * P.intensity;\n"
	"  float edge = dotSize - length(p - target);\n"
	"  float coverage = clamp(0.5 - edge * P.density * (1.0 / P.smoothness), 0.0, 1.0);\n"
	"  float4 paper = mix(float4(1.0, 1.0, 1.0, c.a), c, P.paperTint);\n"
	"  float4 dotColor = mix(float4(0.0, 0.0, 0.0, c.a), c, P.dotTint);\n"
	"  float4 r = mix(paper, dotColor, coverage);\n"
	"  return float4(r.rgb * r.a, r.a);\n"
	"}\n";

typedef struct { float sizeX; float sizeY; float spacing; float intensity; float smoothness; float dotTint; float paperTint; float density; } HalftoneParams;

static id<MTLDevice> HalftoneDevice;
static id<MTLCommandQueue> HalftoneQueue;
static id<MTLRenderPipelineState> HalftonePipeline;
static CVMetalTextureCacheRef HalftoneTextureCache;

static BOOL HalftoneSetup(void)
{
	if (HalftonePipeline != nil)
		return YES;
	HalftoneDevice = MTLCreateSystemDefaultDevice();
	if (HalftoneDevice == nil)
		return NO;
	HalftoneQueue = [HalftoneDevice newCommandQueue];
	NSError* error = nil;
	id<MTLLibrary> library = [HalftoneDevice newLibraryWithSource:HalftoneShaderSource options:nil error:&error];
	if (library == nil)
		return NO;
	MTLRenderPipelineDescriptor* descriptor = [[MTLRenderPipelineDescriptor alloc] init];
	descriptor.vertexFunction = [library newFunctionWithName:@"halftoneVertex"];
	descriptor.fragmentFunction = [library newFunctionWithName:@"halftoneFragment"];
	descriptor.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
	HalftonePipeline = [HalftoneDevice newRenderPipelineStateWithDescriptor:descriptor error:&error];
	if (HalftonePipeline == nil)
		return NO;
	CVMetalTextureCacheCreate(kCFAllocatorDefault, NULL, HalftoneDevice, NULL, &HalftoneTextureCache);
	return HalftoneTextureCache != NULL;
}

static uint64_t HalftoneMix(uint64_t hash, uint64_t value)
{
	return (hash ^ value) * 1099511628211ULL;
}

static uint64_t HalftoneFloatBits(CGFloat v)
{
	float f = (float)v;
	uint32_t bits;
	memcpy(&bits, &f, sizeof(bits));
	return bits;
}

static uint64_t HalftoneSignature(CALayer* layer, CALayer* skip, uint64_t hash)
{
	if (layer == skip)
		return hash;
	CALayer* source = layer.presentationLayer ?: layer;
	hash = HalftoneMix(hash, HalftoneFloatBits(source.bounds.size.width));
	hash = HalftoneMix(hash, HalftoneFloatBits(source.bounds.size.height));
	hash = HalftoneMix(hash, HalftoneFloatBits(source.position.x));
	hash = HalftoneMix(hash, HalftoneFloatBits(source.position.y));
	hash = HalftoneMix(hash, HalftoneFloatBits(source.opacity));
	hash = HalftoneMix(hash, source.hidden ? 1 : 0);
	CATransform3D t = source.transform;
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m11));
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m12));
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m21));
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m22));
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m41));
	hash = HalftoneMix(hash, HalftoneFloatBits(t.m42));
	hash = HalftoneMix(hash, HalftoneFloatBits(source.cornerRadius));
	hash = HalftoneMix(hash, (uint64_t)(uintptr_t)(__bridge void*)layer.contents);
	hash = HalftoneMix(hash, layer.needsDisplay ? 1 : 0);
	CGColorRef color = source.backgroundColor;
	if (color != NULL)
	{
		size_t count = CGColorGetNumberOfComponents(color);
		const CGFloat* components = CGColorGetComponents(color);
		for (size_t i = 0; i < count; i++)
			hash = HalftoneMix(hash, HalftoneFloatBits(components[i]));
	}
	for (CALayer* sub in layer.sublayers)
		hash = HalftoneSignature(sub, skip, hash);
	return hash;
}

@interface HalftoneDisplayLinkTarget : NSObject
@property (weak) HalftoneView* view;
- (void)tick:(CADisplayLink*)link;
@end

@implementation HalftoneDisplayLinkTarget
- (void)tick:(CADisplayLink*)link
{
	[self.view tick];
}
@end

@implementation HalftoneView
{
	__weak UIView* _host;
	CADisplayLink* _link;
	HalftoneDisplayLinkTarget* _target;
	CVPixelBufferRef _buffers[3];
	size_t _bufferWidth;
	size_t _bufferHeight;
	int _bufferIndex;
	uint64_t _signature;
	BOOL _needsRender;
	CGSize _renderedSize;
}

+ (Class)layerClass
{
	return [CAMetalLayer class];
}

- (instancetype)initWithHost:(UIView*)host
{
	self = [super initWithFrame:host.bounds];
	if (self)
	{
		_host = host;
		self.userInteractionEnabled = NO;
		self.opaque = NO;
		self.backgroundColor = [UIColor clearColor];
		self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		_spacing = 5; _intensity = 1; _smoothness = 2; _dotTint = 0.5; _paperTint = 0.2;
		_needsRender = YES;
		if (HalftoneSetup())
		{
			CAMetalLayer* layer = (CAMetalLayer*)self.layer;
			layer.device = HalftoneDevice;
			layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
			layer.framebufferOnly = YES;
			layer.opaque = NO;
		}
	}
	return self;
}

- (void)dealloc
{
	[self detach];
	for (int i = 0; i < 3; i++)
	{
		if (_buffers[i] != NULL)
			CVPixelBufferRelease(_buffers[i]);
	}
}

- (void)detach
{
	[_link invalidate];
	_link = nil;
}

- (void)setSpacing:(CGFloat)v { _spacing = MAX(v, 0.5); _needsRender = YES; }
- (void)setIntensity:(CGFloat)v { _intensity = v; _needsRender = YES; }
- (void)setSmoothness:(CGFloat)v { _smoothness = MAX(v, 0.01); _needsRender = YES; }
- (void)setDotTint:(CGFloat)v { _dotTint = v; _needsRender = YES; }
- (void)setPaperTint:(CGFloat)v { _paperTint = v; _needsRender = YES; }

- (void)didMoveToWindow
{
	[super didMoveToWindow];
	if (self.window != nil && _link == nil && HalftonePipeline != nil)
	{
		_target = [[HalftoneDisplayLinkTarget alloc] init];
		_target.view = self;
		_link = [CADisplayLink displayLinkWithTarget:_target selector:@selector(tick:)];
		_link.preferredFramesPerSecond = 30;
		[_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
		_needsRender = YES;
	}
	else if (self.window == nil)
	{
		[self detach];
	}
}

- (CVPixelBufferRef)bufferForWidth:(size_t)width height:(size_t)height
{
	if (width != _bufferWidth || height != _bufferHeight)
	{
		for (int i = 0; i < 3; i++)
		{
			if (_buffers[i] != NULL)
			{
				CVPixelBufferRelease(_buffers[i]);
				_buffers[i] = NULL;
			}
		}
		_bufferWidth = width;
		_bufferHeight = height;
	}
	_bufferIndex = (_bufferIndex + 1) % 3;
	if (_buffers[_bufferIndex] == NULL)
	{
		NSMutableDictionary* attributes = [NSMutableDictionary dictionary];
		[attributes setObject:[NSDictionary dictionary] forKey:(id)kCVPixelBufferIOSurfacePropertiesKey];
		[attributes setObject:[NSNumber numberWithBool:YES] forKey:(id)kCVPixelBufferMetalCompatibilityKey];
		[attributes setObject:[NSNumber numberWithBool:YES] forKey:(id)kCVPixelBufferCGBitmapContextCompatibilityKey];
		CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attributes, &_buffers[_bufferIndex]);
	}
	return _buffers[_bufferIndex];
}

- (void)tick
{
	UIView* host = _host;
	if (host == nil || self.window == nil || self.hidden || host.hidden || host.alpha <= 0.01)
		return;
	CGSize size = host.bounds.size;
	if (size.width < 1 || size.height < 1)
		return;
	if (!CGRectIntersectsRect([host convertRect:host.bounds toView:nil], self.window.bounds))
		return;

	if (host.subviews.lastObject != self)
		[host bringSubviewToFront:self];

	uint64_t signature = HalftoneSignature(host.layer, self.layer, 14695981039346656037ULL);
	if (!_needsRender && signature == _signature && CGSizeEqualToSize(size, _renderedSize))
		return;
	_signature = signature;
	_renderedSize = size;
	_needsRender = NO;
	[self renderHost:host size:size];
}

- (void)renderHost:(UIView*)host size:(CGSize)size
{
	CGFloat screenScale = UIScreen.mainScreen.scale;
	CGFloat scale = MIN(screenScale, 2.0);
	CGFloat area = size.width * size.height;
	if (area * scale * scale > 1200000.0)
		scale = MAX(1.0, sqrt(1200000.0 / area));
	size_t width = (size_t)ceil(size.width * scale);
	size_t height = (size_t)ceil(size.height * scale);
	CVPixelBufferRef buffer = [self bufferForWidth:width height:height];
	if (buffer == NULL)
		return;

	CVPixelBufferLockBaseAddress(buffer, 0);
	CGColorSpaceRef colorSpace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef context = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(buffer), width, height, 8, CVPixelBufferGetBytesPerRow(buffer), colorSpace, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
	CGColorSpaceRelease(colorSpace);
	if (context == NULL)
	{
		CVPixelBufferUnlockBaseAddress(buffer, 0);
		return;
	}
	CGContextClearRect(context, CGRectMake(0, 0, width, height));
	CGContextTranslateCTM(context, 0, height);
	CGContextScaleCTM(context, width / size.width, -(height / size.height));
	BOOL wasHidden = self.layer.hidden;
	self.layer.hidden = YES;
	[host.layer renderInContext:context];
	self.layer.hidden = wasHidden;
	CGContextRelease(context);
	CVPixelBufferUnlockBaseAddress(buffer, 0);

	CVMetalTextureRef metalTexture = NULL;
	CVReturn status = CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, HalftoneTextureCache, buffer, NULL, MTLPixelFormatBGRA8Unorm, width, height, 0, &metalTexture);
	if (status != kCVReturnSuccess || metalTexture == NULL)
		return;
	id<MTLTexture> texture = CVMetalTextureGetTexture(metalTexture);

	CAMetalLayer* layer = (CAMetalLayer*)self.layer;
	layer.contentsScale = scale;
	layer.drawableSize = CGSizeMake(width, height);
	id<CAMetalDrawable> drawable = [layer nextDrawable];
	if (drawable == nil)
	{
		CFRelease(metalTexture);
		return;
	}

	MTLRenderPassDescriptor* pass = [MTLRenderPassDescriptor renderPassDescriptor];
	pass.colorAttachments[0].texture = drawable.texture;
	pass.colorAttachments[0].loadAction = MTLLoadActionClear;
	pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
	pass.colorAttachments[0].storeAction = MTLStoreActionStore;

	HalftoneParams params = { (float)size.width, (float)size.height, (float)_spacing, (float)_intensity, (float)_smoothness, (float)_dotTint, (float)_paperTint, (float)screenScale };
	id<MTLCommandBuffer> commands = [HalftoneQueue commandBuffer];
	id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
	[encoder setRenderPipelineState:HalftonePipeline];
	[encoder setFragmentTexture:texture atIndex:0];
	[encoder setFragmentBytes:&params length:sizeof(params) atIndex:0];
	[encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
	[encoder endEncoding];
	[commands presentDrawable:drawable];
	[commands addCompletedHandler:^(id<MTLCommandBuffer> cb) { CFRelease(metalTexture); }];
	[commands commit];
}

@end
