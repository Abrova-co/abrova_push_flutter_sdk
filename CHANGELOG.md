# Changelog

## [0.1.45] - 2026-12-24
Requires `abrova-push-android:0.1.27` and `AbrovaPushSDK ~> 0.1.25`. Bundled web SDK 0.1.22.
### Fixed
- Android: events the SDK reports from its own threads (network changes, connection state, reconnecting, errors) did
  not reach Dart: Flutter refused the call with "Methods marked with @UiThread must be executed on the main thread",
  so `onNetworkState` never fired after the connection came back. Every event is now sent to Dart on the main thread.
  iOS already did this.

## [0.1.44] - 2026-12-19
Requires `abrova-push-android:0.1.27` and `AbrovaPushSDK ~> 0.1.25`. Bundled web SDK 0.1.22.
### Added
- `notificationTag`: a new notification replaces the visible one that has the same tag (text, image, buttons, data
  and link) and alerts again. An older push that arrives late never replaces a newer one. With
  `notificationTagSilent` it updates quietly. Pushes without a tag, `collapseKey` and `threadId` work as before.
- `AbrovaPush.getInitialAction()`: the notification button that opened the app, with the notification's title, body,
  data and message id. Returned once; null when the app was not opened by a button. A press that arrives before
  `onNotificationAction` is set is kept for it too. Call it after `init`.
- iOS: images in notifications while the app is closed, with a Notification Service Extension in the iOS project.
### Fixed
- Android: a button press was lost when the app was swiped away but its process was still alive. `getInitialAction()`
  now returns it.
- Android: a tap on a notification was lost when Android had ended the process of an app that was still in recent apps.
  `getInitialMessage()` now returns it.
- Android: events that arrive while the app is closed and its process alive are delivered on `init`; before, most of them
  were lost. `onMessage` can be called for messages that arrived in that time.
- Web: a push with `sound: 'none'` lost its image and buttons.

## [0.1.43] - 2026-11-30
Requires `abrova-push-android:0.1.26` and `AbrovaPushSDK ~> 0.1.24` (unchanged). Bundled web SDK 0.1.21.
### Fixed
- Android: the release build of an app could stop with "Missing class com.google.android.play.core...". Rules an app
  added for it can stay.

## [0.1.42] - 2026-11-30
Requires `abrova-push-android:0.1.26` and `AbrovaPushSDK ~> 0.1.24` (unchanged). Bundled web SDK 0.1.21.
### Fixed
- Android: release apps with Android Gradle Plugin 9 (the Flutter template's) stopped at launch ("WorkDatabase").
- Android: notifications come back by themselves after Android stopped the app's process and after an update of the app;
  before, they waited until the app was opened.
- Android 8.1 and older: an update of the app ended in a crash in the background.
- Android: after `unregister()`, a restart of the phone no longer connects again.

## [0.1.41] - 2026-11-23
Requires `abrova-push-android:0.1.25` and `AbrovaPushSDK ~> 0.1.24` (unchanged). Bundled web SDK 0.1.21.
### Added
- In-app messages on the web, like on Android and iOS: "Session start" and "App open" messages show by themselves
  when the page opens, and "App open" again each time the person comes back to the page (also the app added to the
  home screen), with "Session start" first after 30 minutes away. They are drawn by `AbrovaPushInAppOverlay`, the
  same as on phones, and their views, button taps and closes are counted. `triggerInAppOnAppOpen()`,
  `triggerInAppEvent()` and `showInAppMessage()` work on the web too. `AbrovaPushConfig(autoInAppTriggers: false)`
  turns the automatic triggers off, as on phones.
- `AbrovaPush.removeInAppMessageReady(callback)`.
### Fixed
- An in-app message could be lost when it came before the app's in-app display was listening, while it was still
  counted as shown. This happened when the app's screen opened again while the app itself was still running in the
  background (for example, an app that keeps a notification service running): "App open" fired before the new
  screen was built. Such a message now waits up to 30 seconds and shows as soon as `AbrovaPushInAppOverlay` is
  ready. Nothing to change in your code.

## [0.1.40] - 2026-11-23
Requires `abrova-push-android:0.1.25` and `AbrovaPushSDK ~> 0.1.24` (unchanged).
### Fixed
- With `AbrovaPushInAppOverlay` above `MaterialApp`, a text field's Copy/Paste toolbar failed (a grey page in release
  builds) because the overlay had become the app's top `Overlay`. The overlay now sits beside your app and leaves its
  `Overlay` alone; it works above `MaterialApp` or inside it (in `builder`). Nothing to change in your code.

## [0.1.39] - 2026-11-23
Requires `abrova-push-android:0.1.25` and `AbrovaPushSDK ~> 0.1.24`. Bundled web SDK 0.1.21.
### Added
- In-app messages whose trigger is "App open" or "Session start" now show by themselves on Android and iOS, as in
  `abrova_push_desktop`. Before, they showed only if the app called `AbrovaPush.triggerInAppOnAppOpen()` itself.
  Apps that still call it are fine: a second trigger within a few seconds is ignored, so nothing shows twice.
  `AbrovaPushConfig(autoInAppTriggers: false)` keeps the old behaviour.
- `AbrovaPushConfig(askNotificationPermission: false)`: the SDK never asks for permission to show notifications;
  call `AbrovaPush.requestNotificationPermission()` at the moment that suits your app. Default `true` (unchanged).
### Changed
- `onNotificationPermissionChanged` gives each new listener the current state first, then every change. Before, an
  app that started listening after the SDK's first check missed it.
### Fixed
- On Android the permission prompt could appear before `init()`; it now waits for `init()`.

## [0.1.38] - 2026-11-22
Requires `abrova-push-android:0.1.24` and `AbrovaPushSDK ~> 0.1.23`. Bundled web SDK 0.1.21.
### Added
- Notifications turned off: `AbrovaPush.onNotificationPermissionChanged` (a stream), `notificationPermission()` and
  `openNotificationSettings()`, with the same names as `abrova_push_desktop`
  (`AbrovaPushNotificationPermission.allowed` / `notAllowed`; `notNeeded` on the web). The native SDKs also tell
  Abrova, so the Console shows these devices and why their messages were not seen.
- In-app messages update at once: when you publish or change one in the Console, open apps show it within a minute.
- `InAppMessageContent.position` (`top` or `bottom`).
### Changed
- `AbrovaPushInAppOverlay` draws each type like the Console's preview: image 2:1 in a modal and full screen, 3:1 in a
  card, a small square in a banner; a banner at the top or the bottom with its buttons; a card at the bottom without
  dimming; close button on the corner (left for right-to-left text). Its public API and theme are unchanged.
### Fixed
- `AbrovaPushInAppOverlay` placed above `MaterialApp`, as documented, failed with "No Directionality widget found"
  when a message showed. It now works there and below `MaterialApp`.

## [0.1.37] - 2026-11-18

Requires `abrova-push-android:0.1.23` and `AbrovaPushSDK ~> 0.1.22`. Bundled web SDK 0.1.21.

### Added
- Error reports say why (Android, iOS and web). With `sendDiagnostics` on (the default), the SDK's own error counts
  now also carry a short reason from a fixed list (for example `timeout`, `dns`, `tls`, a connection or HTTP status code),
  the port and, on phones, the network type (Wi-Fi or mobile). Never a message, address, user or device detail.
- New error code `AbrovaPushErrorCode.connectionSetupFailed` (`1007`): a connection that failed while it was being
  set up, before any network traffic. It was reported as `unknownError` (`9999`) before.

### Security
- Tokens and passwords are never written to the log.

## [0.1.36] - 2026-11-15

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21` (unchanged).

### Added
- Web: `webPushAtRoot: true` registers the service worker at the app's root, so it controls the page (some iPhones
  accept a Web Push subscription only then). `dart run abrova_push:web_push_setup --root` writes a
  `web/flutter_bootstrap.js` that does not start Flutter's own service worker. A worker left under `abrova-push/` is
  removed. Bundled web SDK 0.1.20.

## [0.1.35] - 2026-11-15

**Withdrawn from Abrova Center:** Web Push did not subscribe on some iPhones (worker under its own scope). Use 0.1.36 with `webPushAtRoot: true`.

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21` (unchanged).

### Changed
- Bundled web SDK 0.1.19: a refused Web Push subscription reports what the browser said, with the registration.

## [0.1.34] - 2026-11-15

**Withdrawn from Abrova Center:** Web Push did not subscribe on some iPhones (worker under its own scope). Use 0.1.36 with `webPushAtRoot: true`.

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21` (unchanged).

### Added
- `AbrovaPush.getWebPushStatus()` (web): `subscribed`, or why Web Push is not (`failed: NotAllowedError…` on iPhone
  = call `register()` again from a tap). Null on Android and iOS.

### Fixed
- Web (`webPush: true`), iPhone home-screen apps: Safari refused the subscription although notifications were
  allowed. The worker is now prepared when the app starts, and `register()` subscribes first (web SDK 0.1.18).

## [0.1.33] - 2026-11-15

**Withdrawn from Abrova Center:** Web Push on iPhone home-screen apps did not work in this version. Use 0.1.34.

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21` (unchanged).

### Fixed
- Web (`webPush: true`): bundled web SDK 0.1.17 subscribes only once the service worker is active. On iPhone
  home-screen apps the first subscription was refused, so notifications came only while the app was open.

## [0.1.32] - 2026-11-15

**Withdrawn from Abrova Center:** Web Push on iPhone home-screen apps did not work in this version. Use 0.1.34.

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21` (unchanged).

### Added
- Web: `AbrovaPushConfig(webPush: true)` (opt-in) for notifications while the web app is closed, through the
  browser's Web Push, also in an iPhone home-screen app (iOS 16.4+). `dart run abrova_push:web_push_setup` copies
  the service worker into `web/`. It is registered under its own scope (`abrova-push/`), next to Flutter's own. A tap
  while the app is closed opens it and `getInitialMessage()` returns the message. Off by default: apps that do not
  set it behave as before.

### Changed
- Bundled web SDK 0.1.16: permission is asked before anything slow (Safari needs it close to the tap); a worker of
  another library is never subscribed to Web Push.

## [0.1.31] - 2026-11-15

Requires `abrova-push-android:0.1.22` and `AbrovaPushSDK ~> 0.1.21`.

### Added
- Chat-style notifications from the native SDKs and the bundled web SDK 0.1.15: a message whose `data` has a
  `conversationId` shows the sender's photo and keeps one conversation together (Android Conversations, iOS
  communication notifications, one web notification per conversation). Keys: `conversationId` (required), `senderName`, `senderId`, `senderAvatarUrl`, `conversationTitle`, `conversationIsGroup`. iOS: call
  `AbrovaPushServiceExtension.conversationContent` in your Notification Service Extension (see the README).

## [0.1.30] - 2026-11-13

Requires `abrova-push-android:0.1.21` and `AbrovaPushSDK ~> 0.1.20` (unchanged).

### Fixed
- Web: clicking a browser notification calls `onNotificationTapped` instead of throwing a `NoSuchMethodError`.

## [0.1.29] - 2026-11-13

Requires `abrova-push-android:0.1.21` and `AbrovaPushSDK ~> 0.1.20` (unchanged).

### Added
- Web: Flutter web apps register and receive messages while the page is open, with the same Dart API
  (`init`, `register`, `onMessage`, `onNotificationTapped`, topics, user ID, signed user tokens). The browser asks for
  notification permission once. A visible page gets `onMessage`; a page in a background tab also shows a browser
  notification. The web SDK ships inside the package, so nothing is loaded from a third-party site.

### Changed
- Needs Dart 3.3 / Flutter 3.19 or newer.

## [0.1.28] - 2026-11-06

Requires `abrova-push-android:0.1.21` and `AbrovaPushSDK ~> 0.1.20`.

### Added
- Notification channels: send with `channelId`; the native SDKs create the Console's channels and show each message
  on its channel. `AbrovaPushMessage.channelId` and `channel` in Dart.

## [0.1.27] - 2026-11-01

Requires `abrova-push-android:0.1.20` and `AbrovaPushSDK ~> 0.1.18` (unchanged).

### Fixed
- Android: after a device restart, messages sent to this device arrive without the app being opened first.
- Android: a message shown just before the app was closed is confirmed as delivered when it arrives again, so it is not sent repeatedly.

## [0.1.26] - 2026-10-30

Requires `abrova-push-android:0.1.19` and `AbrovaPushSDK ~> 0.1.18` (unchanged).

### Added
- iOS: Swift Package Manager support. Flutter apps with Swift Package Manager on (the default in current Flutter) get the native iOS SDK through it; apps on CocoaPods work as before.

## [0.1.25] - 2026-10-30

Requires `abrova-push-android:0.1.19` and `AbrovaPushSDK ~> 0.1.18` (unchanged).

### Fixed
- iOS: apps using 0.1.24 failed to build ("attribute 'private' can only be used in a non-local scope" in `AbrovaPushPlugin.swift`). Update to 0.1.25; nothing else changes.

## [0.1.24] - 2026-10-28

Requires `abrova-push-android:0.1.19` and `AbrovaPushSDK ~> 0.1.18`.

### Added
- Opened, clicked and dismissed tracking from the native Android and iOS SDKs: tapping a notification is reported as `opened`, an action button as `clicked`, a swipe-away (Android) as `dismissed`. A tap that cold-starts the app on iOS is reported too.

### Fixed
- Android: action buttons open the app on Android 12 and later (from the native SDK).

## [0.1.23] - 2026-10-14

### Added
- `sendDiagnostics` (default `true`): the SDK sends counts of its own errors, by error code, with its requests. Counts only, no personal data. Requires `abrova-push-android:0.1.18` and `AbrovaPushSDK` 0.1.17.

## [0.1.22] - 2026-10-10

### Fixed
- Android 12+: a crash when registration finished while the app was not in the foreground. Requires `abrova-push-android:0.1.17`.

## [0.1.21] - 2026-10-08

### Fixed
- Android: a crash when the connection was closed while it was still opening, for example on a device with no internet. Requires `abrova-push-android:0.1.16`.

## [0.1.20] - 2026-10-02

### Changed
- iOS: requires `AbrovaPushSDK ~> 0.1.16`, which keeps the signed user token in the Keychain instead of UserDefaults.

## [0.1.19] - 2026-10-02

### Added
- Signed user tokens (optional): `tokenProvider` on `AbrovaPushConfig`, `AbrovaPush.setTokenProvider`,
  `AbrovaPush.setUserToken` and `AbrovaPush.onAuthError`. The same provider you pass to Abrova Chat works here.
  Without a provider nothing changes.

### Changed
- Requires `AbrovaPushSDK ~> 0.1.15` (iOS) and `abrova-push-android:0.1.15`.

## [0.1.18] - 2026-09-29

### Changed
- Uses native Android 0.1.14 and iOS 0.1.14: faster reconnects (retry capped at 60 s), 30 s keepalive, reconnect when the network returns or the app opens, and optional server-provided connection endpoints.

### Fixed
- iOS: the connection now reopens when the app returns from the background.

## [0.1.17] - 2026-09-18

### Added
- A reinstall no longer leaves a ghost device behind: the native SDKs send a hashed per-install
  fingerprint, so the server retires the row the previous install left active. Pushes stop going
  to devices that no longer exist, and delivery stats reflect reality.
- Android: optional Firebase Cloud Messaging bridge (`ir.abrova:abrova-push-fcm`) for devices
  where Android has closed the Abrova connection to save battery.

### Changed
- Requires `AbrovaPushSDK ~> 0.1.13` (iOS) and `abrova-push-android:0.1.13`.

## [0.1.16] - 2026-09-14

### Added
- `autoRefresh` on `AbrovaPushConfig` (default `true`): keeps a registered device up to date on launch.
- The plugin reports itself as `flutter` with its version (`abrovaPushSdkVersion`).
- iOS: delivery confirmation for foreground and silent notifications.

### Changed
- Requires `AbrovaPushSDK ~> 0.1.12` (iOS) and `abrova-push-android:0.1.12`.

## [0.1.15] - 2026-09-09

### Changed
- Requires iOS `AbrovaPushSDK ~> 0.1.11`, which fixes a launch crash (`Symbol not found: AbrovaPush.shared`) for apps that also ship a Notification Service Extension. If you use delivery confirmation, your extension target now takes the separate `AbrovaPushSDKExtension` pod instead of the `AbrovaPushSDK/Extension` subspec — see the [iOS setup guide](https://abrova.ir/cloud/abrova-push/docs/sdks-ios).

## [0.1.14] - 2026-09-08

### Fixed
- iOS: tapping a notification while the app was not running opened the app but never navigated. Apps using the UIScene lifecycle (the Flutter default) register plugins too late for iOS to deliver the launch tap, so it was discarded. The tap is now captured and returned by `getInitialMessage()`, matching Android.

### Added
- `appGroup` on `AbrovaPushConfig` (iOS only) — enables delivery confirmation from a Notification Service Extension.

### Changed
- Requires `AbrovaPushSDK ~> 0.1.9` (iOS) and `abrova-push-android:0.1.11`.

## [0.1.13] - 2026-08-23

### Added
- The app build number (Android `versionCode` / iOS `CFBundleVersion`) is now sent as a separate device attribute on every `register()` call. Filter on it in the dashboard's segment builder to target specific builds within the same release — useful for hotfix rollouts and staged releases.

## [0.1.12] - 2026-08-23

### Added
- Device attributes (app version, OS version, device model, language, country, timezone) are now sent automatically on every `register()` call. Use them as preset filters in the dashboard's segment builder to target specific app releases, OS versions, locales, or regions — no need to populate metadata yourself.

## [0.1.11] - 2026-08-23

### Changed
- `AbrovaPush.register(metadata: ...)` now accepts `Map<String, Object?>` (was `Map<String, String>`). Values can be `String`, `int`, `double`, or `bool`. Native JSON types are preserved end-to-end so dashboard segments filter with real operators (`> 100` on `follower_count: 42`, `is true` on `is_pro`). Backward-compatible — existing `Map<String, String>` callers keep working.
- Bumped iOS SDK to 0.1.6 (matching type-preserving change on the native side).

### Fixed
- Numeric and boolean metadata previously arrived at the backend as JSON strings, so segment operator dropdowns only exposed `=` / `≠` / `contains`. Now they arrive with correct JSON types and `>`, `<`, `is`, `is not` become available.

## [0.1.10] - 2026-08-23

### Added
- `AbrovaPushInAppOverlay` widget renders in-app messages out of the box (modal, banner, fullscreen, card). Wrap your app once — no per-app renderer needed.
- `AbrovaPushInAppTheme` for styling knobs (colors, border radius, elevation, max width, animation duration).
- `AbrovaPushInAppBuilders` to fully replace any renderer with your own widget.
- `AbrovaPush.recordInAppButtonClick(messageId, buttonId)` and `AbrovaPush.recordInAppDismissed(messageId)` — used internally by the overlay to record impressions on Flutter-rendered UI.

### Fixed
- In-app messages no longer silently drop when no manual `onInAppMessageReady` handler is set. The native SDK skips its own UI when the plugin sets a callback; the new overlay now renders it.

## [0.1.9] - 2026-08-18

### Fixed
- Android <14: crash on start (0.1.8 regression). Bumped native SDK to 0.1.8.

## [0.1.8] - 2026-08-17

### Fixed
- Android 15+: app crashed at boot (`ForegroundServiceStartNotAllowedException`). Switched foreground service to `specialUse`.

### Changed
- Bumped Android native SDK to 0.1.7.

## [0.1.7] - 2026-05-26

### Fixed
- iOS: `onNotificationTapped` now fires when tapping a foreground notification.

## [0.1.6] - 2026-05-13

### Fixed
- Android: custom notification sounds from `res/raw/` now play reliably across OEMs.

### Changed
- Bumped Android native SDK to 0.1.6

## [0.1.5] - 2026-05-12

### Fixed
- Notification action buttons now fire the `onNotificationAction` callback on Android and iOS.
- Android: notifications auto-dismiss after an action button tap.

### Changed
- Bumped Android native SDK to 0.1.5 and iOS native SDK to 0.1.5

## [0.1.4] - 2026-05-12

### Fixed
- Android: tapping a notification from the status bar now reliably brings the app to the foreground (previously the tap was silently dropped on Android 10+ when the app was in the background)

### Changed
- Bumped Android native SDK to 0.1.4

## [0.1.3] - 2026-04-30

### Changed
- Bumped Android native SDK to 0.1.3 and iOS native SDK to 0.1.4
- subscriptionId migration: backend-issued per-install UUID alongside deviceId
- userId now persists across app launches; `setUserId` only needs to be called after install or login

## [0.1.1] - 2026-04-24

### Fixed
- APNs registration no longer triggers when PushKit is in use, preventing duplicate token registration

### Added
- VoIP call UI support in example app via abrova_push_voip plugin

## [0.1.0] - 2026-04-22

### Added
- Push notifications for Android and iOS
- In-app messages (modal, banner, fullscreen)
- Inbox with read/archive/delete support
- A/B testing with variant assignment and tracking
- Topic subscriptions
- Silent messages
- Notification tap handling
- Analytics tracking with custom handler
- Auto-reconnection with exponential backoff
- Log level configuration
- User management (set/clear user ID)
- Badge management
- Network and app state callbacks
