This section covers how to set up the Apple Push Notification service (APNs) so that you can send push notifications to a Fuse app.

### Enabling push notifications

- In your [Apple Developer account](https://developer.apple.com/account), open `Certificates, Identifiers & Profiles`.
- Create an explicit App ID (not a wildcard) for your app's bundle identifier, and enable `Push Notifications` for it.
- Create an APNs authentication key (`.p8`) under `Keys`. Your server uses it to send notifications.
- Enable the push capability in your project file, which adds the `aps-environment` entitlement:
```json
    "ios": {
        "bundleIdentifier": "com.mycompany.myapp",
        "systemCapabilities": {
            "push": true
        }
    }
```

When the app starts it asks the user for permission to show notifications, and registers with APNs.
If you set `RegisterOnLaunch` to `false`, this happens when you call `register()` instead.

### Sending notifications

When registration succeeds, the `registrationSucceeded` event is emitted with the device token as a hex string.
Send this token to your server, and send notifications to it with the [APNs provider API](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns).

When the app is in the foreground the notification is passed to `receivedMessage` without being shown.
Otherwise iOS shows it, and the notification is passed to `receivedMessage` when the user taps it, also when the tap launches the app.

### Testing on the iOS Simulator

The simulator can receive notifications without APNs:
```sh
xcrun simctl push booted com.mycompany.myapp notification.json
```
where `notification.json` contains the payload, for example:
```json
{
    "aps": {
        "alert": {
            "title": "Well would ya look at that!",
            "body": "Hello from the simulator"
        }
    },
    "payload": "anything you like"
}
```
