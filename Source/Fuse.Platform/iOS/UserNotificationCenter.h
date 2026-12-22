#pragma once

#if @(APPDELEGATE.USERNOTIFICATIONCENTER:defined)
#ifdef __OBJC__
#include <UIKit/UIKit.h>
#include <UserNotifications/UserNotifications.h>

@interface uUserNotificationCenterDelegate : NSObject <UNUserNotificationCenterDelegate>
+ (void)install;
@end

#endif
#endif
