#pragma once

#ifdef __OBJC__
#include <UIKit/UIKit.h>
#include <UserNotifications/UserNotifications.h>
#include <Uno-iOS/Context.h>
#include <Uno-iOS/Uno-iOS.h>

@interface uContext (LocalNotify)
- (void)initializeLocalNotifications:(UIApplication *)application;
- (void)dispatchLocalNotification:(UNNotificationContent *)content fromBar:(BOOL)fromBar;
@end

#endif
