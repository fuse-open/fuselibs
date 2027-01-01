#include <iOS/PixelBufferTexture.h>

#if @(METAL:defined)

#define EGL_EGLEXT_PROTOTYPES
#define GL_GLEXT_PROTOTYPES

#import <Metal/Metal.h>
#import <MetalANGLE/MGLKit.h>
#include <MetalANGLE/EGL/egl.h>
#include <MetalANGLE/EGL/eglext.h>
#include <MetalANGLE/GLES2/gl2.h>
#include <MetalANGLE/GLES2/gl2ext.h>

static CVMetalTextureCacheRef cache = NULL;

static CVMetalTextureRef CreateMetalTexture(CVPixelBufferRef pixelBuffer)
{
	CVMetalTextureRef texture = NULL;

	@synchronized([PixelBufferTexture class])
	{
		if (cache == NULL)
		{
			id<MTLDevice> device = MTLCreateSystemDefaultDevice();
			if (device == nil || CVMetalTextureCacheCreate(kCFAllocatorDefault, NULL, device, NULL, &cache) != kCVReturnSuccess)
				return NULL;
		}

		CVMetalTextureCacheFlush(cache, 0);

		CVReturn err = CVMetalTextureCacheCreateTextureFromImage(
			kCFAllocatorDefault,
			cache,
			pixelBuffer,
			NULL,
			MTLPixelFormatBGRA8Unorm,
			CVPixelBufferGetWidth(pixelBuffer),
			CVPixelBufferGetHeight(pixelBuffer),
			0,
			&texture);

		if (err != kCVReturnSuccess)
		{
			NSLog(@"Error at CVMetalTextureCacheCreateTextureFromImage %d", err);
			return NULL;
		}
	}

	return texture;
}

@implementation PixelBufferTexture
{
	CVMetalTextureRef _metalTexture;
}

- (instancetype)initWithPixelBuffer:(CVPixelBufferRef)pixelBuffer
{
	self = [super init];
	if (self == nil)
		return nil;

	_metalTexture = CreateMetalTexture(pixelBuffer);
	if (_metalTexture == NULL)
		return nil;

	EGLDisplay display = [MGLContext currentContext].eglDisplay;
	EGLImageKHR image = eglCreateImageKHR(
		display,
		EGL_NO_CONTEXT,
		EGL_MTL_TEXTURE_MGL,
		(__bridge EGLClientBuffer)CVMetalTextureGetTexture(_metalTexture),
		NULL);

	if (image == EGL_NO_IMAGE_KHR)
	{
		NSLog(@"Error at eglCreateImageKHR %x", eglGetError());
		return nil;
	}

	glGenTextures(1, &_name);
	glActiveTexture(GL_TEXTURE0);
	glBindTexture(GL_TEXTURE_2D, _name);
	glEGLImageTargetTexture2DOES(GL_TEXTURE_2D, image);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
	glBindTexture(GL_TEXTURE_2D, 0);
	eglDestroyImageKHR(display, image);

	return self;
}

- (void)dealloc
{
	if (_name != 0)
		glDeleteTextures(1, &_name);

	if (_metalTexture != NULL)
	{
		CFRelease(_metalTexture);

		@synchronized([PixelBufferTexture class])
		{
			CVMetalTextureCacheFlush(cache, 0);
		}
	}
}

@end

#endif
