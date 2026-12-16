#import <UIKit/UIKit.h>

@interface InnerShadowView : UIView

@property (nonatomic) CGFloat red;
@property (nonatomic) CGFloat green;
@property (nonatomic) CGFloat blue;
@property (nonatomic) CGFloat shadowAlpha;
@property (nonatomic) CGSize shadowOffsetValue;
@property (nonatomic) CGFloat radius;
@property (nonatomic) CGFloat topLeft;
@property (nonatomic) CGFloat topRight;
@property (nonatomic) CGFloat bottomRight;
@property (nonatomic) CGFloat bottomLeft;
@property (nonatomic, copy) NSArray<NSNumber*>* outline;
@property (nonatomic, weak) UILabel* label;

- (instancetype)init;
- (void)apply;

@end

#ifdef __cplusplus
extern "C" {
#endif
void FCVRefreshTextInnerShadows(UIView* view);
#ifdef __cplusplus
}
#endif
