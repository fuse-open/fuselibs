#import <UIKit/UIKit.h>

@interface BackdropBlurView : UIVisualEffectView

@property (nonatomic) CGFloat radius;
@property (nonatomic) CGFloat shapeCornerRadius;
@property (nonatomic) BOOL isCircle;

- (instancetype)init;
- (void)applyRadius;

@end
