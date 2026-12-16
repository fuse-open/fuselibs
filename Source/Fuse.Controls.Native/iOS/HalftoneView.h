#import <UIKit/UIKit.h>

@interface HalftoneView : UIView

@property (nonatomic) CGFloat spacing;
@property (nonatomic) CGFloat intensity;
@property (nonatomic) CGFloat smoothness;
@property (nonatomic) CGFloat dotTint;
@property (nonatomic) CGFloat paperTint;

- (instancetype)initWithHost:(UIView*)host;
- (void)detach;
- (void)tick;

@end
