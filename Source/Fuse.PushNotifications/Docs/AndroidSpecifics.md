This section covers how to set up Firebase Cloud Messaging (FCM) so that you can send push notifications to a Fuse app.

### Requirements

`Fuse.PushNotifications` uses Firebase Cloud Messaging, which requires Android 7.0 (API level 24) or later.
Set the minimum SDK version in your project file:
```json
    "android": {
        "sdk": {
            "minVersion": 24
        }
    }
```
The build stops with an error if the minimum SDK version is lower.

### Registering the Android app with Firebase

- Open the [Firebase Console](https://console.firebase.google.com) and select or create a project.
- Add an Android app to the project. Use your app's package name, which is `com.apps.<yourappnameinlowercase>` unless you set your own:
```json
    "android": {
        "package": "com.mycompany.myapp"
    }
```
- Download the `google-services.json` file, put it in the root of your project and add it to your project file:
```json
    "includes": [
        "*",
        "google-services.json:file"
    ]
```
- Add an `Android.uxl` file to your project that copies it into the Android build:
```xml
<extensions backend="cplusplus" condition="ANDROID">
    <copyFile name="google-services.json" targetName="app/google-services.json" />
</extensions>
```

### Permission

From Android 13 (API level 33) the user must allow the app to show notifications.
The permission is requested when the app starts, or when you call `register()` if `RegisterOnLaunch` is `false`.
If the user declines, the `error` event is emitted.
Use `isRegisteredForRemoteNotifications()` to check whether notifications are allowed.

### Sending notifications

When your app starts, the `registrationSucceeded` event is emitted with the FCM registration token.
Send this token to your server, and send messages to it with the [FCM HTTP v1 API](https://firebase.google.com/docs/cloud-messaging/send-message).

Data values in FCM messages must be strings, so nested objects such as `notification` are sent as JSON text.
Fuse parses data values that contain JSON objects or arrays, so your JavaScript receives them as objects:
```json
{
    "message": {
        "token": "<registration token>",
        "android": { "priority": "high" },
        "data": {
            "notification": "{\"alert\":{\"title\":\"Well would ya look at that!\",\"body\":\"Hello from the server\"}}",
            "payload": "anything you like"
        }
    }
}
```

When the app is in the foreground the message is passed to `receivedMessage` straight away.
Otherwise Fuse shows a notification built from `notification.alert` (or `aps.alert`), and passes the message to `receivedMessage` when the user taps it.
Messages without an alert are passed to `receivedMessage` the next time the app comes to the foreground.

Messages sent with an FCM `notification` section (for example from the Firebase Console) also work.
When the app is in the background, Android shows them itself, and the message's `data` is passed to `receivedMessage` when the user taps the notification.
When the app is in the foreground, the title and body are added to the payload as `notification.alert`.

Use high priority for messages that show a notification, so that Android lets the app download a `featuredImage` while it is in the background.

### Dependency versions

You can override the versions of the Firebase libraries in your project file:
```json
    "android": {
        "pushNotifications": {
            "firebaseMessagingVersion": "26.0.3",
            "playServicesBaseVersion": "18.9.0",
            "googleServicesVersion": "4.6.0"
        }
    }
```

`Fuse.PushNotifications` doesn't include Firebase Analytics. If you want it, add `com.google.firebase:firebase-analytics` to your app with a `gradle.dependency.implementation` requirement in a `.uxl` file.
