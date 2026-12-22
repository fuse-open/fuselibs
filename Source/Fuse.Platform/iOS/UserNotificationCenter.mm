#include <uno.h>
#include "UserNotificationCenter.h"

#if @(APPDELEGATE.USERNOTIFICATIONCENTER:defined)
#include <objc/message.h>
#include <Uno-iOS/Context.h>

@implementation uUserNotificationCenterDelegate

+ (void)install {
	static uUserNotificationCenterDelegate* shared = nil;
	if (shared == nil)
		shared = [[uUserNotificationCenterDelegate alloc] init];
	[UNUserNotificationCenter currentNotificationCenter].delegate = shared;
}

static void uDispatch(UNNotification* notification, BOOL fromBar) {
	id context = [uContext sharedContext];
	if ([notification.request.trigger isKindOfClass:[UNPushNotificationTrigger class]]) {
		SEL selector = NSSelectorFromString(@"application:dispatchPushNotification:fromBar:");
		if ([context respondsToSelector:selector])
			((void (*)(id, SEL, UIApplication*, NSDictionary*, BOOL))objc_msgSend)(context, selector, [UIApplication sharedApplication], notification.request.content.userInfo, fromBar);
	} else {
		SEL selector = NSSelectorFromString(@"dispatchLocalNotification:fromBar:");
		if ([context respondsToSelector:selector])
			((void (*)(id, SEL, UNNotificationContent*, BOOL))objc_msgSend)(context, selector, notification.request.content, fromBar);
	}
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center willPresentNotification:(UNNotification *)notification withCompletionHandler:(void (^)(UNNotificationPresentationOptions))completionHandler {
	uDispatch(notification, NO);
	completionHandler(UNNotificationPresentationOptionNone);
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center didReceiveNotificationResponse:(UNNotificationResponse *)response withCompletionHandler:(void (^)(void))completionHandler {
	if ([response.actionIdentifier isEqualToString:UNNotificationDefaultActionIdentifier])
		uDispatch(response.notification, YES);
	completionHandler();
}

@end
#endif
