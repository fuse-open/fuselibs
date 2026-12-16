#import "BackdropBlurView.h"
#import <objc/message.h>

@implementation BackdropBlurView
{
	id _filter;
}

- (instancetype)init
{
	self = [super initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
	if (self)
	{
		self.userInteractionEnabled = NO;
		self.clipsToBounds = YES;
		self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	}
	return self;
}

- (UIView*)backdropView
{
	for (UIView* subview in self.subviews)
	{
		if ([[NSStringFromClass([subview class]) lowercaseString] containsString:@"backdrop"])
			return subview;
	}
	return nil;
}

- (void)applyRadius
{
	UIView* backdrop = [self backdropView];
	if (backdrop == nil)
		return;

	if (_filter == nil)
	{
		id existing = backdrop.layer.filters.firstObject;
		NSString* selectorName = [[[@[@"Type:", @"With", @"filter"] reverseObjectEnumerator] allObjects] componentsJoinedByString:@""];
		SEL selector = NSSelectorFromString(selectorName);
		if (existing == nil || ![[existing class] respondsToSelector:selector])
			return;
		_filter = ((id (*)(id, SEL, id))objc_msgSend)([existing class], selector, @"gaussianBlur");
		if (_filter == nil)
			return;
	}

	[_filter setValue:[NSNumber numberWithDouble:self.radius] forKey:@"inputRadius"];
	backdrop.layer.filters = @[_filter];

	for (UIView* subview in self.subviews)
	{
		if (subview != backdrop && [[NSStringFromClass([subview class]) lowercaseString] containsString:@"subview"])
			subview.alpha = 0;
	}
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	self.layer.cornerRadius = self.isCircle ? MIN(self.bounds.size.width, self.bounds.size.height) / 2.0 : self.shapeCornerRadius;
	UIView* backdrop = [self backdropView];
	if (backdrop != nil && _filter != nil && backdrop.layer.filters.firstObject != _filter)
		[self applyRadius];
}

@end
