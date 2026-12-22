#include <uno.h>
#include "AppDelegateLocalNotify.h"
@{Fuse.LocalNotifications.iOSImpl:includeDirective}

@implementation uContext (LocalNotify)

- (void)initializeLocalNotifications:(UIApplication *)application {
	UNAuthorizationOptions options = UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge;
	[[UNUserNotificationCenter currentNotificationCenter] requestAuthorizationWithOptions:options completionHandler:^(BOOL granted, NSError* _Nullable error) {}];
}

- (void)dispatchLocalNotification:(UNNotificationContent *)content fromBar:(BOOL)fromBar {
	uAutoReleasePool pool;
	NSMutableDictionary* message = [NSMutableDictionary dictionary];
	for (id key in content.userInfo) {
		id value = content.userInfo[key];
		if ([key isKindOfClass:[NSString class]] && [NSJSONSerialization isValidJSONObject:@[value]])
			message[key] = value;
	}
	if (message[@"title"] == nil)
		message[@"title"] = content.title ?: @"";
	if (message[@"body"] == nil)
		message[@"body"] = content.body ?: @"";
	if (message[@"payload"] == nil)
		message[@"payload"] = @"";

	NSData* data = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
	if (data == nil)
		return;
	NSString* json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
	if (json == nil)
		return;
	@{Fuse.LocalNotifications.iOSImpl.OnReceivedLocalNotification(string,bool):call(uPlatform::iOS::ToUno(json), fromBar)};
}

@end
