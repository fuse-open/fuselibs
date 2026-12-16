#import "InnerShadowView.h"
#import <CoreText/CoreText.h>

@implementation InnerShadowView
{
	CAShapeLayer* _shadowLayer;
	CAShapeLayer* _maskLayer;
}

- (instancetype)init
{
	self = [super initWithFrame:CGRectZero];
	if (self)
	{
		self.userInteractionEnabled = NO;
		self.backgroundColor = [UIColor clearColor];
		self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		_shadowLayer = [CAShapeLayer layer];
		_shadowLayer.fillRule = kCAFillRuleEvenOdd;
		_shadowLayer.fillColor = [UIColor blackColor].CGColor;
		_maskLayer = [CAShapeLayer layer];
		_maskLayer.fillColor = [UIColor blackColor].CGColor;
		[self.layer addSublayer:_shadowLayer];
		self.layer.mask = _maskLayer;
	}
	return self;
}

- (CGPathRef)newTextPath
{
	UILabel* label = self.label;
	CGMutablePathRef path = CGPathCreateMutable();
	NSAttributedString* text = label.attributedText;
	if (label == nil || text.length == 0 || label.bounds.size.width <= 0)
		return path;

	CGSize size = label.bounds.size;
	NSMutableAttributedString* wrapped = [text mutableCopy];
	[wrapped enumerateAttribute:NSParagraphStyleAttributeName inRange:NSMakeRange(0, wrapped.length) options:0 usingBlock:^(id value, NSRange range, BOOL* stop) {
		NSParagraphStyle* style = value;
		if (style != nil && (style.lineBreakMode == NSLineBreakByTruncatingHead || style.lineBreakMode == NSLineBreakByTruncatingTail || style.lineBreakMode == NSLineBreakByTruncatingMiddle))
		{
			NSMutableParagraphStyle* copy = [style mutableCopy];
			copy.lineBreakMode = NSLineBreakByWordWrapping;
			[wrapped addAttribute:NSParagraphStyleAttributeName value:copy range:range];
		}
	}];
	NSTextStorage* storage = [[NSTextStorage alloc] initWithAttributedString:wrapped];
	NSLayoutManager* manager = [[NSLayoutManager alloc] init];
	NSTextContainer* container = [[NSTextContainer alloc] initWithSize:CGSizeMake(size.width, CGFLOAT_MAX)];
	container.lineFragmentPadding = 0;
	container.maximumNumberOfLines = label.numberOfLines;
	container.lineBreakMode = label.lineBreakMode;
	[manager addTextContainer:container];
	[storage addLayoutManager:manager];
	[manager ensureLayoutForTextContainer:container];

	CGRect used = [manager usedRectForTextContainer:container];
	CGFloat offsetY = MAX(0, (size.height - used.size.height) / 2.0);
	CTFontRef (^fontFor)(NSUInteger) = ^CTFontRef(NSUInteger characterIndex) {
		UIFont* font = [storage attribute:NSFontAttributeName atIndex:characterIndex effectiveRange:NULL] ?: label.font;
		return (__bridge CTFontRef)font;
	};

	NSRange glyphRange = [manager glyphRangeForTextContainer:container];
	[manager enumerateLineFragmentsForGlyphRange:glyphRange usingBlock:^(CGRect rect, CGRect usedRect, NSTextContainer* tc, NSRange lineGlyphRange, BOOL* stop) {
		NSRange truncated = [manager truncatedGlyphRangeInLineFragmentForGlyphAtIndex:lineGlyphRange.location];
		for (NSUInteger g = lineGlyphRange.location; g < NSMaxRange(lineGlyphRange); g++)
		{
			NSUInteger characterIndex = [manager characterIndexForGlyphAtIndex:g];
			CGPoint location = [manager locationForGlyphAtIndex:g];
			CGAffineTransform transform = CGAffineTransformMake(1, 0, 0, -1, rect.origin.x + location.x, offsetY + rect.origin.y + location.y);

			if (truncated.location != NSNotFound && NSLocationInRange(g, truncated))
			{
				if (g == truncated.location)
				{
					CTFontRef font = fontFor(characterIndex);
					UniChar ellipsis = 0x2026;
					CGGlyph glyph = 0;
					if (CTFontGetGlyphsForCharacters(font, &ellipsis, &glyph, 1))
					{
						CGPathRef glyphPath = CTFontCreatePathForGlyph(font, glyph, &transform);
						if (glyphPath)
						{
							CGPathAddPath(path, NULL, glyphPath);
							CGPathRelease(glyphPath);
						}
					}
				}
				continue;
			}

			NSGlyphProperty property = [manager propertyForGlyphAtIndex:g];
			if (property & (NSGlyphPropertyNull | NSGlyphPropertyControlCharacter))
				continue;

			CGPathRef glyphPath = CTFontCreatePathForGlyph(fontFor(characterIndex), [manager CGGlyphAtIndex:g], &transform);
			if (glyphPath)
			{
				CGPathAddPath(path, NULL, glyphPath);
				CGPathRelease(glyphPath);
			}
		}
	}];

	if (@available(iOS 16.0, *))
	{
		CGMutablePathRef empty = CGPathCreateMutable();
		CGPathRef simplified = CGPathCreateCopyByUnioningPath(path, empty, false);
		CGPathRelease(empty);
		if (simplified)
		{
			CGPathRelease(path);
			return simplified;
		}
	}
	return path;
}

- (CGPathRef)newShapePath:(CGRect)rect
{
	if (self.label != nil)
		return [self newTextPath];
	CGMutablePathRef path = CGPathCreateMutable();
	if (self.outline != nil)
	{
		NSUInteger count = self.outline.count / 7;
		for (NSUInteger i = 0; i < count; i++)
		{
			NSUInteger o = i * 7;
			int type = [self.outline[o] intValue];
			CGPoint to = CGPointMake([self.outline[o + 1] floatValue], [self.outline[o + 2] floatValue]);
			if (type == 0)
				CGPathMoveToPoint(path, NULL, to.x, to.y);
			else if (type == 1)
				CGPathAddLineToPoint(path, NULL, to.x, to.y);
			else if (type == 2)
				CGPathAddCurveToPoint(path, NULL, [self.outline[o + 3] floatValue], [self.outline[o + 4] floatValue], [self.outline[o + 5] floatValue], [self.outline[o + 6] floatValue], to.x, to.y);
			else
				CGPathCloseSubpath(path);
		}
		return path;
	}
	CGFloat limit = MIN(rect.size.width, rect.size.height) / 2;
	CGFloat tl = MIN(self.topLeft, limit), tr = MIN(self.topRight, limit), br = MIN(self.bottomRight, limit), bl = MIN(self.bottomLeft, limit);
	CGFloat minX = CGRectGetMinX(rect), maxX = CGRectGetMaxX(rect), minY = CGRectGetMinY(rect), maxY = CGRectGetMaxY(rect);
	CGPathMoveToPoint(path, NULL, minX + tl, minY);
	CGPathAddLineToPoint(path, NULL, maxX - tr, minY);
	CGPathAddArcToPoint(path, NULL, maxX, minY, maxX, minY + tr, tr);
	CGPathAddLineToPoint(path, NULL, maxX, maxY - br);
	CGPathAddArcToPoint(path, NULL, maxX, maxY, maxX - br, maxY, br);
	CGPathAddLineToPoint(path, NULL, minX + bl, maxY);
	CGPathAddArcToPoint(path, NULL, minX, maxY, minX, maxY - bl, bl);
	CGPathAddLineToPoint(path, NULL, minX, minY + tl);
	CGPathAddArcToPoint(path, NULL, minX, minY, minX + tl, minY, tl);
	CGPathCloseSubpath(path);
	return path;
}

- (void)apply
{
	CGRect bounds = self.bounds;
	CGFloat reach = self.radius * 3 + MAX(fabs(self.shadowOffsetValue.width), fabs(self.shadowOffsetValue.height)) + 8;
	CGPathRef shape = [self newShapePath:bounds];
	CGMutablePathRef ring = CGPathCreateMutable();
	CGPathAddRect(ring, NULL, CGRectInset(bounds, -reach, -reach));
	CGPathAddPath(ring, NULL, shape);

	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	_shadowLayer.frame = bounds;
	_shadowLayer.path = ring;
	_maskLayer.frame = bounds;
	_maskLayer.path = shape;
	CGColorRef color = CGColorCreateSRGB(self.red, self.green, self.blue, 1.0);
	_shadowLayer.shadowColor = color;
	CGColorRelease(color);
	_shadowLayer.shadowOpacity = self.shadowAlpha;
	_shadowLayer.shadowOffset = self.shadowOffsetValue;
	_shadowLayer.shadowRadius = self.radius;
	[CATransaction commit];

	CGPathRelease(ring);
	CGPathRelease(shape);
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	[self apply];
}

@end

void FCVRefreshTextInnerShadows(UIView* view)
{
	for (UIView* subview in view.subviews)
	{
		if ([subview isKindOfClass:[InnerShadowView class]])
			[subview setNeedsLayout];
	}
}
