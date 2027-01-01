#pragma once

#if @(METAL:defined)

#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>

@interface PixelBufferTexture : NSObject

@property (nonatomic, readonly) unsigned int name;

- (instancetype)initWithPixelBuffer:(CVPixelBufferRef)pixelBuffer;

@end

#endif
