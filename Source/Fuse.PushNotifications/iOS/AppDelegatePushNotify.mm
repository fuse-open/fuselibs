#include <uno.h>
#include <objc/message.h>
#include "AppDelegatePushNotify.h"
@{Fuse.PushNotifications.iOSImpl:includeDirective}

static NSDictionary* uLastDispatchedPush = nil;
static CFAbsoluteTime uLastDispatchedPushTime = 0;

@implementation uContext (PushNotify)

- (void)application:(UIApplication *)application initializePushNotifications:(NSDictionary *)launchOptions {
	NSDictionary* remote = launchOptions[UIApplicationLaunchOptionsRemoteNotificationKey];
	if ([remote isKindOfClass:[NSDictionary class]])
		[self application:application dispatchPushNotification:remote fromBar:YES];
#if (!@(project.ios.pushNotifications.registerOnLaunch:isSet)) || @(project.ios.pushNotifications.registerOnLaunch:or(0))
	@{Fuse.PushNotifications.iOSImpl.RegisterForPushNotifications():call()};
#endif
}

- (void)application:(UIApplication *)application didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
	uAutoReleasePool pool;
	const unsigned char* bytes = (const unsigned char*)[deviceToken bytes];
	NSUInteger length = [deviceToken length];
	NSMutableString* hexToken = [NSMutableString stringWithCapacity:length * 2];
	for (NSUInteger i = 0; i < length; i++)
		[hexToken appendFormat:@"%02x", bytes[i]];
	@{Fuse.PushNotifications.iOSImpl.OnNotificationRegistrationSucceeded(string):call(uPlatform::iOS::ToUno(hexToken))};
}

- (void)application:(UIApplication *)application didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
	uAutoReleasePool pool;
	NSString* reason = error.localizedDescription ?: @"Could not register for remote notifications";
	@{Fuse.PushNotifications.iOSImpl.OnNotificationRegistrationFailed(string):call(uPlatform::iOS::ToUno(reason))};
}

- (void)application:(UIApplication *)application didReceiveRemoteNotification:(NSDictionary *)userInfo {
	BOOL fromBar = application.applicationState != UIApplicationStateActive;
	[self application:application dispatchPushNotification:userInfo fromBar:fromBar];
}

- (void)application:(UIApplication *)application dispatchPushNotification:(NSDictionary *)userInfo fromBar:(BOOL)fromBar {
	uAutoReleasePool pool;
	if (![userInfo isKindOfClass:[NSDictionary class]] || ![NSJSONSerialization isValidJSONObject:userInfo])
		return;

	CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
	if (uLastDispatchedPush != nil && now - uLastDispatchedPushTime < 2.0 && [uLastDispatchedPush isEqualToDictionary:userInfo])
		return;
	uLastDispatchedPush = userInfo;
	uLastDispatchedPushTime = now;

	NSData* jsonData = [NSJSONSerialization dataWithJSONObject:userInfo options:0 error:nil];
	if (jsonData == nil)
		return;
	NSString* json = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
	if (json == nil)
		return;
	@{Fuse.PushNotifications.iOSImpl.OnReceivedNotification(string, bool):call(uPlatform::iOS::ToUno(json), fromBar)};
}

@end

@implementation uPushNotificationCenterDelegate

+ (void)install {
	static uPushNotificationCenterDelegate* shared = nil;
	if (shared == nil)
		shared = [[uPushNotificationCenterDelegate alloc] init];
	[UNUserNotificationCenter currentNotificationCenter].delegate = shared;
}

static BOOL uIsPush(UNNotification* notification) {
	return [notification.request.trigger isKindOfClass:[UNPushNotificationTrigger class]];
}

static void uForwardLocal(UNNotification* notification) {
	id context = [uContext sharedContext];
	SEL selector = @selector(application:didReceiveLocalNotification:);
	if (![context respondsToSelector:selector])
		return;
	UNNotificationContent* content = notification.request.content;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
	UILocalNotification* local = [[UILocalNotification alloc] init];
	local.alertBody = content.body;
	if (content.title.length > 0)
		local.alertAction = content.title;
	local.userInfo = content.userInfo;
	((void (*)(id, SEL, UIApplication*, UILocalNotification*))objc_msgSend)(context, selector, [UIApplication sharedApplication], local);
#pragma clang diagnostic pop
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center willPresentNotification:(UNNotification *)notification withCompletionHandler:(void (^)(UNNotificationPresentationOptions))completionHandler {
	if (uIsPush(notification))
		[[uContext sharedContext] application:[UIApplication sharedApplication] dispatchPushNotification:notification.request.content.userInfo fromBar:NO];
	else
		uForwardLocal(notification);
	completionHandler(UNNotificationPresentationOptionNone);
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center didReceiveNotificationResponse:(UNNotificationResponse *)response withCompletionHandler:(void (^)(void))completionHandler {
	if ([response.actionIdentifier isEqualToString:UNNotificationDefaultActionIdentifier]) {
		UNNotification* notification = response.notification;
		if (uIsPush(notification))
			[[uContext sharedContext] application:[UIApplication sharedApplication] dispatchPushNotification:notification.request.content.userInfo fromBar:YES];
		else
			uForwardLocal(notification);
	}
	completionHandler();
}

@end
