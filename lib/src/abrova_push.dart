import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'abrova_push_config.dart';
import 'abrova_push_auth.dart';
import 'abrova_push_message.dart';
import 'abrova_push_error.dart';
import 'inapp_message.dart';
import 'inbox_message.dart';
import 'ab_test.dart';

/// Callback for receiving push messages
typedef OnMessageCallback = void Function(AbrovaPushMessage message);

/// Callback for connection state changes
typedef OnConnectionStateCallback = void Function(bool connected);

/// Callback for registration success
typedef OnRegisteredCallback = void Function(String deviceId);

/// Callback for errors (simple string message)
typedef OnErrorCallback = void Function(String error);

/// Callback for detailed errors with error codes
typedef OnDetailedErrorCallback = void Function(AbrovaPushError error);

/// Callback for reconnection state changes during auto-retry
typedef OnReconnectingCallback = void Function(ReconnectionState state);

/// Callback for network state changes
typedef OnNetworkStateCallback = void Function(NetworkState state);

/// Callback for app state changes (foreground/background)
typedef OnAppStateCallback = void Function(AppState state);

/// Callback for app update detection
typedef OnAppUpdatedCallback = void Function(AppUpdateInfo info);

/// Callback when an in-app message is ready to be displayed
typedef OnInAppMessageReadyCallback = void Function(InAppMessage message);

/// Callback when an in-app message button is clicked
typedef OnInAppButtonClickCallback = void Function(InAppMessage message, InAppButton button);

/// Callback when an in-app message is dismissed
typedef OnInAppMessageDismissedCallback = void Function(InAppMessage message);

/// Callback when a new inbox message is received
typedef OnInboxMessageCallback = void Function(InboxMessage message);

/// Callback when inbox message status changes
typedef OnInboxMessageStatusChangedCallback = void Function(String messageId, InboxMessageStatus status);

/// Callback when a notification action button is tapped
typedef OnNotificationActionCallback = void Function(NotificationActionEvent event);

/// Callback when an A/B test variant is assigned
typedef OnABTestVariantAssignedCallback = void Function(ABTestVariant variant);

/// Callback for A/B test errors
typedef OnABTestErrorCallback = void Function(String testId, String error);

/// Callback when a notification is tapped (for foreground handling)
typedef OnNotificationTappedCallback = void Function(AbrovaPushMessage message);

/// Callback for identity errors (signed user tokens)
typedef OnAuthErrorCallback = void Function(AbrovaPushAuthErrorEvent event);

/// Log levels for the AbrovaPush SDK.
/// Controls verbosity of logging output on both iOS and Android.
enum AbrovaPushLogLevel {
  /// No logging at all (for production)
  none,

  /// Only errors
  error,

  /// Errors and warnings
  warning,

  /// Errors, warnings, and info messages
  info,

  /// All messages including debug output (default for development)
  debug,

  /// Everything including very detailed traces
  verbose,
}

/// Analytics event types for tracking SDK usage.
/// Use with [AbrovaPush.setAnalyticsHandler] to track SDK events.
enum AbrovaPushAnalyticsEvent {
  /// SDK was initialized
  sdkInitialized,

  /// Device was registered
  deviceRegistered,

  /// Device was unregistered
  deviceUnregistered,

  /// Push message was received
  messageReceived,

  /// Push message was displayed as notification
  messageDisplayed,

  /// MQTT connected successfully
  connected,

  /// MQTT disconnected
  disconnected,

  /// Connection error occurred
  connectionError,

  /// Retry attempt started (during exponential backoff)
  retryStarted,

  /// Topic subscribed
  topicSubscribed,

  /// Topic unsubscribed
  topicUnsubscribed,

  /// Network state changed
  networkStateChanged,

  /// App state changed (foreground/background)
  appStateChanged,

  /// App was updated
  appUpdated,

  /// In-app message was displayed
  inAppMessageDisplayed,

  /// In-app message button was clicked
  inAppButtonClicked,

  /// In-app message was dismissed
  inAppMessageDismissed,

  /// In-app messages were fetched
  inAppMessagesFetched,

  /// Inbox messages were fetched
  inboxMessagesFetched,

  /// Inbox message was read
  inboxMessageRead,

  /// Inbox message was archived
  inboxMessageArchived,

  /// Inbox message was deleted
  inboxMessageDeleted,

  /// A/B test variant was assigned
  abTestVariantAssigned,

  /// A/B test impression was tracked
  abTestImpression,

  /// A/B test opened was tracked
  abTestOpened,

  /// A/B test clicked was tracked
  abTestClicked,
}

/// Callback for analytics events.
/// Parameters:
/// - event: The type of analytics event
/// - properties: Optional properties associated with the event
typedef AbrovaPushAnalyticsCallback = void Function(
  AbrovaPushAnalyticsEvent event,
  Map<String, dynamic>? properties,
);

/// Whether this phone shows the app's notifications. The same names as in abrova_push_desktop, so one code path
/// serves phones and computers.
enum AbrovaPushNotificationPermission {
  /// Allowed: notifications are shown.
  allowed,

  /// Not allowed yet, or turned off in the phone's settings: pushes still arrive but are not shown. Abrova tells
  /// the server too, so the Console shows these devices and why their messages were not seen.
  notAllowed,

  /// No permission applies here (web).
  notNeeded,
}

/// Main AbrovaPush class - entry point for the SDK
class AbrovaPush {
  static const MethodChannel _channel = MethodChannel('ir.abrova.push/main');

  static final StreamController<AbrovaPushNotificationPermission> _permission =
      StreamController<AbrovaPushNotificationPermission>.broadcast();

  static OnMessageCallback? _onMessage;
  static OnConnectionStateCallback? _onConnectionState;
  static OnRegisteredCallback? _onRegistered;
  static OnErrorCallback? _onError;
  static OnDetailedErrorCallback? _onDetailedError;
  static OnReconnectingCallback? _onReconnecting;
  static OnNetworkStateCallback? _onNetworkState;
  static OnAppStateCallback? _onAppState;
  static OnAppUpdatedCallback? _onAppUpdated;
  static OnInAppMessageReadyCallback? _onInAppMessageReady;
  static OnInAppButtonClickCallback? _onInAppButtonClick;
  static OnInAppMessageDismissedCallback? _onInAppMessageDismissed;
  static OnInboxMessageCallback? _onInboxMessage;
  static OnInboxMessageStatusChangedCallback? _onInboxMessageStatusChanged;
  static OnNotificationActionCallback? _onNotificationAction;
  static OnABTestVariantAssignedCallback? _onABTestVariantAssigned;
  static OnABTestErrorCallback? _onABTestError;
  static OnNotificationTappedCallback? _onNotificationTapped;
  static OnAuthErrorCallback? _onAuthError;

  /// The app's token provider, asked by the native SDK through `getUserToken`.
  static AbrovaPushTokenProvider? _tokenProvider;

  /// What the provider last threw, attached to the auth error that follows.
  static Object? _tokenProviderError;

  /// A tap that arrived before the app registered its handler.
  ///
  /// On a cold start the OS launches the app *because* of the tap, so the
  /// event reaches the plugin while Dart is still starting up and no callback
  /// exists yet. Holding it here lets it be delivered as soon as the app
  /// registers, instead of being dropped and leaving the user on the home
  /// screen instead of the screen the notification pointed at.
  static AbrovaPushMessage? _pendingTappedMessage;

  /// A button press that arrived before [onNotificationAction] was set. Kept for [getInitialAction].
  static NotificationActionEvent? _pendingAction;

  /// Analytics callback for tracking SDK events
  static AbrovaPushAnalyticsCallback? _analyticsCallback;

  /// Whether analytics tracking is enabled
  static bool _analyticsEnabled = false;

  static bool _initialized = false;

  /// Initialize the SDK with configuration
  static Future<void> init(AbrovaPushConfig config) async {
    if (_initialized) return;

    _channel.setMethodCallHandler(_handleMethod);

    // Before init, so the first registration already carries the token.
    final tokenProvider = config.tokenProvider;
    if (tokenProvider != null) await setTokenProvider(tokenProvider);

    await _channel.invokeMethod('init', config.toMap());
    _initialized = true;

    _trackEvent(AbrovaPushAnalyticsEvent.sdkInitialized, {});
  }

  /// Set callback for push messages
  static void onMessage(OnMessageCallback callback) {
    _onMessage = callback;
  }

  /// Set callback for connection state changes
  static void onConnectionState(OnConnectionStateCallback callback) {
    _onConnectionState = callback;
  }

  /// Set callback for registration success
  static void onRegistered(OnRegisteredCallback callback) {
    _onRegistered = callback;
  }

  /// Set callback for errors (simple string message)
  static void onError(OnErrorCallback callback) {
    _onError = callback;
  }

  /// Set callback for detailed errors with error codes
  /// This provides more structured error information including:
  /// - Error code (int) for programmatic handling
  /// - Error message (String) for display
  /// - Additional details (String?) for debugging
  static void onDetailedError(OnDetailedErrorCallback callback) {
    _onDetailedError = callback;
  }

  /// Set callback for reconnection state changes
  /// Called when the SDK is automatically retrying connection with exponential backoff.
  /// Provides:
  /// - Current retry attempt number
  /// - Time until next retry in milliseconds
  static void onReconnecting(OnReconnectingCallback callback) {
    _onReconnecting = callback;
  }

  /// Set callback for network state changes
  /// Called when network connectivity changes (e.g., WiFi connected/disconnected).
  /// The SDK automatically reconnects MQTT when network becomes available.
  /// Provides:
  /// - Whether network is available
  /// - The type of network (wifi, cellular, etc.)
  static void onNetworkState(OnNetworkStateCallback callback) {
    _onNetworkState = callback;
  }

  /// Set callback for app state changes (foreground/background)
  /// Called when the app transitions between foreground and background.
  /// The SDK automatically reconnects MQTT when app returns to foreground.
  /// Provides:
  /// - Whether app is in foreground
  static void onAppState(OnAppStateCallback callback) {
    _onAppState = callback;
  }

  /// Set callback for app update detection
  /// Called during init when the SDK detects the app was updated.
  /// When needsReregistration is true, call register() to refresh the device token.
  /// This ensures push notifications continue working after app updates.
  static void onAppUpdated(OnAppUpdatedCallback callback) {
    _onAppUpdated = callback;
  }

  /// Set callback for notification action button taps
  /// Called when user taps an action button on a notification.
  /// Provides the action ID and original notification data.
  ///
  /// Example:
  /// ```dart
  /// AbrovaPush.onNotificationAction((event) {
  ///   print('Action tapped: ${event.actionId}');
  ///   if (event.actionId == 'view') {
  ///     Navigator.pushNamed(context, '/product/${event.data?['productId']}');
  ///   }
  /// });
  /// ```
  static void onNotificationAction(OnNotificationActionCallback callback) {
    _onNotificationAction = callback;
  }

  /// Set callback for when a notification is tapped.
  /// This is called when the user taps on a notification, regardless of whether
  /// the app is in foreground or background. Use this for real-time handling
  /// of notification taps instead of relying only on getInitialMessage().
  ///
  /// Example:
  /// ```dart
  /// AbrovaPush.onNotificationTapped((message) {
  ///   print('Notification tapped: ${message.title}');
  ///   // Navigate to relevant screen or show dialog
  /// });
  /// ```
  static void onNotificationTapped(OnNotificationTappedCallback callback) {
    _onNotificationTapped = callback;
  }

  /// Register device for push notifications.
  ///
  /// [metadata] values can be `String`, `int`, `double`, or `bool`. Native
  /// JSON types are preserved end-to-end so dashboard segments filter with
  /// real operators — `> 100` on `follower_count: 42`, `is` on
  /// `is_pro: true`. Pre-0.1.11 forced `Map<String, String>` and everything
  /// arrived stringified.
  static Future<void> register({
    String? userId,
    Map<String, Object?>? metadata,
  }) async {
    await _channel.invokeMethod('register', {
      'userId': userId,
      'metadata': metadata,
    });
  }

  /// Unregister device and stop push service
  static Future<void> unregister() async {
    await _channel.invokeMethod('unregister');
  }

  /// Subscribe to a topic to receive targeted messages
  static Future<void> subscribeTopic(String topic) async {
    await _channel.invokeMethod('subscribeTopic', {'topic': topic});
  }

  /// Unsubscribe from a topic to stop receiving its messages
  static Future<void> unsubscribeTopic(String topic) async {
    await _channel.invokeMethod('unsubscribeTopic', {'topic': topic});
  }

  /// Check if MQTT is connected
  static Future<bool> isConnected() async {
    final result = await _channel.invokeMethod<bool>('isConnected');
    return result ?? false;
  }

  /// Get current device ID
  static Future<String?> getDeviceId() async {
    return await _channel.invokeMethod<String>('getDeviceId');
  }

  /// Get the per-install subscription ID issued by the server during registration.
  /// This is the canonical addressing key for inbox / A-B / in-app calls and the
  /// new MQTT topic. Returns `null` until registration succeeds at least once.
  static Future<String?> getSubscriptionId() async {
    return await _channel.invokeMethod<String>('getSubscriptionId');
  }

  /// Web with `webPush: true`: how Web Push went at the last [register] — `subscribed`, or why not (`off`,
  /// `no-worker`, `no-push-manager`, `no-vapid-key`, `failed: …`). Safari on iPhone accepts the subscription only
  /// right after a tap: on `failed: NotAllowedError…`, call [register] again from a button. Null on Android and iOS.
  static Future<String?> getWebPushStatus() async {
    if (!kIsWeb) return null;
    return await _channel.invokeMethod<String>('getWebPushStatus');
  }

  /// Set or update user ID for the current device
  /// Call this after user login to associate the device with the user
  static Future<void> setUserId(String userId) async {
    await _channel.invokeMethod('setUserId', {'userId': userId});
  }

  /// Clear user ID (call on logout)
  static Future<void> clearUserId() async {
    await _channel.invokeMethod('clearUserId');
  }

  // ==================== Signed User Tokens ====================

  /// Set, replace or remove (null) the signed user token provider.
  /// Same as [AbrovaPushConfig.tokenProvider]; may be called before [init].
  ///
  /// The provider is asked whenever the SDK needs a fresh token. If it throws
  /// or does not answer within 10 seconds, the request is sent without a token
  /// and [onAuthError] reports `token_provider_failed`.
  static Future<void> setTokenProvider(AbrovaPushTokenProvider? provider) async {
    _channel.setMethodCallHandler(_handleMethod);
    _tokenProvider = provider;
    _tokenProviderError = null;
    await _channel.invokeMethod('setTokenProvider', {'enabled': provider != null});
  }

  /// Hand the SDK a signed user token you fetched yourself (null forgets it).
  ///
  /// Without a token provider the SDK cannot renew it: call this again
  /// whenever you refresh the token.
  static Future<void> setUserToken(String? token) async {
    await _channel.invokeMethod('setUserToken', {'token': token});
  }

  /// Set callback for identity errors: the server refused the user token, or
  /// the token provider failed. Typically: send the user to login.
  static void onAuthError(OnAuthErrorCallback callback) {
    _onAuthError = callback;
  }

  /// Answers the native SDK's request for a user token.
  static Future<String?> _getUserToken() async {
    final provider = _tokenProvider;
    if (provider == null) {
      // Not "signed out": the native SDK keeps the token it already has.
      throw PlatformException(code: 'no_token_provider', message: 'No tokenProvider set');
    }
    try {
      final token = await provider();
      return (token == null || token.isEmpty) ? null : token;
    } catch (e) {
      _tokenProviderError = e;
      throw PlatformException(code: 'token_provider_failed', message: 'tokenProvider failed: $e');
    }
  }

  /// The notification that launched the app, if the user got here by tapping
  /// one. Returns null otherwise, and only returns a given message once.
  ///
  /// Call this when your app is ready to act on it — after auth and routing
  /// are set up — not necessarily in `main()`. A cold-start tap is delivered
  /// here rather than through [onNotificationTapped], because that callback
  /// fires while the app is still starting and any navigation it triggers is
  /// overwritten by the app's own startup routing.
  ///
  /// [onNotificationTapped] handles the other case: a tap while the app is
  /// already running (foreground or background).
  static Future<AbrovaPushMessage?> getInitialMessage() async {
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getInitialMessage');
    if (result != null) return AbrovaPushMessage.fromMap(result);

    // Fall back to a tap that reached Dart before the app registered any
    // handler. The native side only stores the launch notification when it has
    // no listener of its own; with the Flutter plugin attached it forwards
    // instead, so without this the cold-start tap would be lost.
    final pending = _pendingTappedMessage;
    _pendingTappedMessage = null;
    return pending;
  }

  /// The notification button that opened the app, with the notification's
  /// title, body, data and message id. Returns null when the app was not
  /// opened by a button, and returns a given press only once.
  ///
  /// Call it when your app is ready to act on it, as with [getInitialMessage].
  /// A press while the app is running arrives in [onNotificationAction].
  ///
  /// ```dart
  /// final action = await AbrovaPush.getInitialAction();
  /// if (action?.actionId == 'track') openOrder(action!.data?['orderId']);
  /// ```
  static Future<NotificationActionEvent?> getInitialAction() async {
    Map<dynamic, dynamic>? result;
    try {
      result = await _channel.invokeMethod<Map<dynamic, dynamic>>('getInitialAction');
    } on MissingPluginException {
      result = null; // The web and older native parts don't have it.
    }
    final pending = _pendingAction;
    _pendingAction = null;
    return result != null ? NotificationActionEvent.fromMap(result) : pending;
  }

  /// Set the log level for native SDK logging.
  /// This controls how verbose the native logging is on both iOS and Android.
  ///
  /// Recommended usage:
  /// - Development: [AbrovaPushLogLevel.debug] (default)
  /// - Production: [AbrovaPushLogLevel.error] or [AbrovaPushLogLevel.none]
  ///
  /// Example:
  /// ```dart
  /// // In production, reduce logging
  /// if (kReleaseMode) {
  ///   await AbrovaPush.setLogLevel(AbrovaPushLogLevel.error);
  /// }
  /// ```
  static Future<void> setLogLevel(AbrovaPushLogLevel level) async {
    await _channel.invokeMethod('setLogLevel', {'level': level.name});
  }

  // ==================== In-App Messages ====================

  /// A message that came before anything listened, and when: the app's screen was still starting (for example
  /// an app whose process outlived its screen, where "App open" fires as soon as the new screen attaches).
  static InAppMessage? _waitingInApp;
  static DateTime? _waitingInAppAt;

  /// How long such a message waits for the app's in-app display to start listening.
  static const Duration _inAppWaitLimit = Duration(seconds: 30);

  /// Set callback for when an in-app message is ready to be displayed. A message that came in the moments before
  /// (no callback yet, at most 30 seconds ago) is handed to it right away instead of being lost.
  static void onInAppMessageReady(OnInAppMessageReadyCallback callback) {
    _onInAppMessageReady = callback;
    final waiting = _waitingInApp;
    final at = _waitingInAppAt;
    _waitingInApp = null;
    _waitingInAppAt = null;
    if (waiting != null && at != null && DateTime.now().difference(at) <= _inAppWaitLimit) {
      scheduleMicrotask(() => _onInAppMessageReady?.call(waiting));
    }
  }

  /// Stop handing in-app messages to [callback] (if it is still the one set), so a message that comes before the
  /// next display listens waits for it instead (see [onInAppMessageReady]).
  static void removeInAppMessageReady(OnInAppMessageReadyCallback callback) {
    if (_onInAppMessageReady == callback) _onInAppMessageReady = null;
  }

  /// Set callback for when an in-app message button is clicked
  static void onInAppButtonClick(OnInAppButtonClickCallback callback) {
    _onInAppButtonClick = callback;
  }

  /// Set callback for when an in-app message is dismissed
  static void onInAppMessageDismissed(OnInAppMessageDismissedCallback callback) {
    _onInAppMessageDismissed = callback;
  }

  /// Fetch in-app messages from the server
  /// Returns a list of available in-app messages
  static Future<List<InAppMessage>> fetchInAppMessages() async {
    final result = await _channel.invokeMethod<List<dynamic>>('fetchInAppMessages');
    if (result == null) return [];

    final messages = result
        .map((item) => InAppMessage.fromMap(Map<String, dynamic>.from(item)))
        .toList();

    _trackEvent(AbrovaPushAnalyticsEvent.inAppMessagesFetched, {
      'count': messages.length,
    });

    return messages;
  }

  /// Trigger in-app messages for app open event
  /// Call this when your app becomes active to potentially show messages
  static Future<void> triggerInAppOnAppOpen() async {
    await _channel.invokeMethod('triggerInAppOnAppOpen');
  }

  /// Trigger in-app messages for a custom event
  /// Use this to show messages based on user actions in your app
  static Future<void> triggerInAppEvent(String eventName, {Map<String, dynamic>? properties}) async {
    await _channel.invokeMethod('triggerInAppEvent', {
      'eventName': eventName,
      'properties': properties,
    });
  }

  /// Trigger in-app messages for session start
  /// Call this when a new user session begins
  static Future<void> triggerInAppOnSessionStart() async {
    await _channel.invokeMethod('triggerInAppOnSessionStart');
  }

  /// Show a specific in-app message by its ID
  static Future<void> showInAppMessage(String messageId) async {
    await _channel.invokeMethod('showInAppMessage', {'messageId': messageId});
  }

  /// Dismiss the currently displayed in-app message
  static Future<void> dismissInAppMessage() async {
    await _channel.invokeMethod('dismissInAppMessage');
  }

  /// Record a button-click impression for an in-app message.
  /// Called by [AbrovaPushInAppOverlay] when the app renders its own UI.
  static Future<void> recordInAppButtonClick(String messageId, String buttonId) async {
    await _channel.invokeMethod('recordInAppButtonClick', {
      'messageId': messageId,
      'buttonId': buttonId,
    });
  }

  /// Record a dismiss impression for an in-app message.
  /// Called by [AbrovaPushInAppOverlay] when the app renders its own UI.
  static Future<void> recordInAppDismissed(String messageId) async {
    await _channel.invokeMethod('recordInAppDismissed', {
      'messageId': messageId,
    });
  }

  // ==================== Inbox ====================

  /// Set callback for when a new inbox message is received
  static void onInboxMessage(OnInboxMessageCallback callback) {
    _onInboxMessage = callback;
  }

  /// Set callback for when inbox message status changes
  static void onInboxMessageStatusChanged(OnInboxMessageStatusChangedCallback callback) {
    _onInboxMessageStatusChanged = callback;
  }

  /// Get inbox messages with optional filters
  ///
  /// [status] - Filter by message status ('unread', 'read', 'archived')
  /// [category] - Filter by category
  /// [limit] - Maximum number of messages to return (default: 50)
  /// [offset] - Offset for pagination (default: 0)
  static Future<InboxMessagesResponse> getInboxMessages({
    InboxMessageStatus? status,
    String? category,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('getInboxMessages', {
      if (status != null) 'status': status.name,
      if (category != null) 'category': category,
      'limit': limit,
      'offset': offset,
    });

    if (result == null) {
      return InboxMessagesResponse(messages: [], total: 0, unreadCount: 0);
    }

    final response = InboxMessagesResponse.fromMap(Map<String, dynamic>.from(result));

    _trackEvent(AbrovaPushAnalyticsEvent.inboxMessagesFetched, {
      'count': response.messages.length,
      'total': response.total,
      'unread': response.unreadCount,
    });

    return response;
  }

  /// Get a single inbox message by ID
  static Future<InboxMessage?> getInboxMessage(String messageId) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'getInboxMessage',
      {'messageId': messageId},
    );

    if (result == null) return null;
    return InboxMessage.fromMap(Map<String, dynamic>.from(result));
  }

  /// Mark an inbox message as read
  static Future<void> markInboxMessageAsRead(String messageId) async {
    await _channel.invokeMethod('markInboxMessageAsRead', {'messageId': messageId});
    _trackEvent(AbrovaPushAnalyticsEvent.inboxMessageRead, {'message_id': messageId});
  }

  /// Archive an inbox message
  static Future<void> archiveInboxMessage(String messageId) async {
    await _channel.invokeMethod('archiveInboxMessage', {'messageId': messageId});
    _trackEvent(AbrovaPushAnalyticsEvent.inboxMessageArchived, {'message_id': messageId});
  }

  /// Delete an inbox message
  static Future<void> deleteInboxMessage(String messageId) async {
    await _channel.invokeMethod('deleteInboxMessage', {'messageId': messageId});
    _trackEvent(AbrovaPushAnalyticsEvent.inboxMessageDeleted, {'message_id': messageId});
  }

  /// Mark multiple inbox messages with a status
  static Future<void> markMultipleInboxMessages(
    List<String> messageIds,
    InboxMessageStatus status,
  ) async {
    await _channel.invokeMethod('markMultipleInboxMessages', {
      'messageIds': messageIds,
      'status': status.name,
    });
  }

  /// Mark all inbox messages as read
  static Future<void> markAllInboxMessagesAsRead() async {
    await _channel.invokeMethod('markAllInboxMessagesAsRead');
  }

  /// Get unread inbox count (from cache, synchronous)
  static Future<int> getInboxUnreadCount() async {
    final result = await _channel.invokeMethod<int>('getInboxUnreadCount');
    return result ?? 0;
  }

  /// Fetch unread inbox count from server
  static Future<int> fetchInboxUnreadCount() async {
    final result = await _channel.invokeMethod<int>('fetchInboxUnreadCount');
    return result ?? 0;
  }

  /// Get cached inbox messages without network call
  static Future<List<InboxMessage>> getCachedInboxMessages() async {
    final result = await _channel.invokeMethod<List<dynamic>>('getCachedInboxMessages');
    if (result == null) return [];

    return result
        .map((item) => InboxMessage.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  /// Clear inbox cache
  static Future<void> clearInboxCache() async {
    await _channel.invokeMethod('clearInboxCache');
  }

  // ==================== A/B Testing ====================

  /// Set callback for when an A/B test variant is assigned
  static void onABTestVariantAssigned(OnABTestVariantAssignedCallback callback) {
    _onABTestVariantAssigned = callback;
  }

  /// Set callback for A/B test errors
  static void onABTestError(OnABTestErrorCallback callback) {
    _onABTestError = callback;
  }

  /// Get active A/B tests for the app
  ///
  /// Returns a list of all running A/B tests that the app can participate in.
  static Future<List<ABTestSummary>> getActiveABTests() async {
    final result = await _channel.invokeMethod<List<dynamic>>('getActiveABTests');
    if (result == null) return [];

    return result
        .map((item) => ABTestSummary.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  /// Get variant assignment for a specific A/B test
  ///
  /// [testId] - The ID of the A/B test
  /// [forceRefresh] - If true, fetches fresh assignment from server (default: false)
  ///
  /// Returns the variant assigned to this device for the test.
  /// The assignment is cached locally and persists across app restarts.
  static Future<ABTestVariant?> getABTestVariant(
    String testId, {
    bool forceRefresh = false,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'getABTestVariant',
      {
        'testId': testId,
        'forceRefresh': forceRefresh,
      },
    );

    if (result == null) return null;

    final variant = ABTestVariant.fromMap(result);
    _trackEvent(AbrovaPushAnalyticsEvent.abTestVariantAssigned, {
      'test_id': testId,
      'variant_id': variant.variantId,
      'variant_name': variant.variantName,
    });

    return variant;
  }

  /// Get cached variant for an A/B test (synchronous, no network call)
  ///
  /// Returns the cached variant if available, null otherwise.
  /// Use this for quick checks without making network requests.
  static Future<ABTestVariant?> getCachedABTestVariant(String testId) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'getCachedABTestVariant',
      {'testId': testId},
    );

    if (result == null) return null;
    return ABTestVariant.fromMap(result);
  }

  /// Track A/B test impression
  ///
  /// Call this when the variant content is shown to the user.
  /// [testId] - The A/B test ID
  /// [variantId] - The variant ID that was displayed
  static Future<void> trackABTestImpression(
    String testId,
    String variantId,
  ) async {
    await _channel.invokeMethod('trackABTestImpression', {
      'testId': testId,
      'variantId': variantId,
    });
    _trackEvent(AbrovaPushAnalyticsEvent.abTestImpression, {
      'test_id': testId,
      'variant_id': variantId,
    });
  }

  /// Track A/B test opened
  ///
  /// Call this when the user views/opens the variant content.
  /// [testId] - The A/B test ID
  /// [variantId] - The variant ID that was viewed
  static Future<void> trackABTestOpened(
    String testId,
    String variantId,
  ) async {
    await _channel.invokeMethod('trackABTestOpened', {
      'testId': testId,
      'variantId': variantId,
    });
    _trackEvent(AbrovaPushAnalyticsEvent.abTestOpened, {
      'test_id': testId,
      'variant_id': variantId,
    });
  }

  /// Track A/B test clicked
  ///
  /// Call this when the user clicks a CTA in the variant content.
  /// [testId] - The A/B test ID
  /// [variantId] - The variant ID where the CTA was clicked
  static Future<void> trackABTestClicked(
    String testId,
    String variantId,
  ) async {
    await _channel.invokeMethod('trackABTestClicked', {
      'testId': testId,
      'variantId': variantId,
    });
    _trackEvent(AbrovaPushAnalyticsEvent.abTestClicked, {
      'test_id': testId,
      'variant_id': variantId,
    });
  }

  /// Track display of an A/B test variant (impression + opened)
  ///
  /// Convenience method that tracks both impression and opened events.
  /// Use this when showing variant content to users.
  static Future<void> trackABTestDisplay(ABTestVariant variant) async {
    await _channel.invokeMethod('trackABTestDisplay', {
      'testId': variant.testId,
      'variantId': variant.variantId,
    });
    _trackEvent(AbrovaPushAnalyticsEvent.abTestImpression, {
      'test_id': variant.testId,
      'variant_id': variant.variantId,
    });
    _trackEvent(AbrovaPushAnalyticsEvent.abTestOpened, {
      'test_id': variant.testId,
      'variant_id': variant.variantId,
    });
  }

  /// Clear A/B test cache
  ///
  /// Clears all cached variant assignments. Next call to getABTestVariant
  /// will fetch fresh data from the server.
  static Future<void> clearABTestCache() async {
    await _channel.invokeMethod('clearABTestCache');
  }

  /// Enable analytics tracking with a custom handler.
  ///
  /// The callback will be invoked for each SDK event (connect, disconnect,
  /// message received, errors, etc.). You can use this to send events to
  /// your analytics service (e.g., Firebase Analytics, Mixpanel, Amplitude).
  ///
  /// Example:
  /// ```dart
  /// AbrovaPush.setAnalyticsHandler((event, properties) {
  ///   // Send to Firebase Analytics
  ///   FirebaseAnalytics.instance.logEvent(
  ///     name: 'abrova_push_${event.name}',
  ///     parameters: properties,
  ///   );
  /// });
  /// ```
  static void setAnalyticsHandler(AbrovaPushAnalyticsCallback callback) {
    _analyticsCallback = callback;
    _analyticsEnabled = true;
  }

  /// Disable analytics tracking.
  static void disableAnalytics() {
    _analyticsCallback = null;
    _analyticsEnabled = false;
  }

  /// Check if analytics tracking is enabled.
  static bool get isAnalyticsEnabled => _analyticsEnabled;

  /// Enable analytics tracking.
  /// Note: You must also set a handler with setAnalyticsHandler() to receive events.
  static void enableAnalytics() {
    _analyticsEnabled = true;
  }

  // ==================== Log Level ====================

  /// Get current log level from native SDK
  static Future<AbrovaPushLogLevel> getLogLevel() async {
    final result = await _channel.invokeMethod<String>('getLogLevel');
    if (result == null) return AbrovaPushLogLevel.debug;
    switch (result.toLowerCase()) {
      case 'none':
        return AbrovaPushLogLevel.none;
      case 'error':
        return AbrovaPushLogLevel.error;
      case 'warning':
        return AbrovaPushLogLevel.warning;
      case 'info':
        return AbrovaPushLogLevel.info;
      case 'debug':
        return AbrovaPushLogLevel.debug;
      case 'verbose':
        return AbrovaPushLogLevel.verbose;
      default:
        return AbrovaPushLogLevel.debug;
    }
  }

  // ==================== Badge Management ====================

  /// Get current badge count
  static Future<int> getBadgeCount() async {
    final result = await _channel.invokeMethod<int>('getBadgeCount');
    return result ?? 0;
  }

  /// Set badge count
  static Future<void> setBadgeCount(int count) async {
    await _channel.invokeMethod('setBadgeCount', {'count': count});
  }

  /// Clear badge (set to 0)
  static Future<void> clearBadge() async {
    await _channel.invokeMethod('clearBadge');
  }

  /// Increment badge count by a value
  static Future<void> incrementBadge({int by = 1}) async {
    await _channel.invokeMethod('incrementBadge', {'by': by});
  }

  /// Decrement badge count by a value (minimum 0)
  static Future<void> decrementBadge({int by = 1}) async {
    await _channel.invokeMethod('decrementBadge', {'by': by});
  }

  // ==================== Service Notification ====================

  /// Check if the service notification is currently hidden.
  /// Returns true if the user has disabled the notification channel.
  /// On Android 8.0+, users can disable individual notification channels.
  /// When the push service channel is disabled, the notification disappears
  /// but the foreground service keeps running.
  static Future<bool> isServiceNotificationHidden() async {
    final result = await _channel.invokeMethod<bool>('isServiceNotificationHidden');
    return result ?? false;
  }

  /// Notifications were turned on or off (checked at [init] and each time the app comes back to the front, e.g.
  /// from Settings). Show your own "Turn on notifications" hint here and call [openNotificationSettings] from it.
  ///
  /// Each new listener first gets the current state (the SDK checks it at start, often before the app listens),
  /// then every change.
  static Stream<AbrovaPushNotificationPermission> get onNotificationPermissionChanged =>
      Stream<AbrovaPushNotificationPermission>.multi((controller) {
        var changed = false;
        final sub = _permission.stream.listen((p) {
          changed = true;
          controller.add(p);
        }, onError: controller.addError);
        notificationPermission().then((p) {
          if (!changed) controller.add(p);
        }, onError: (_) {});
        controller.onCancel = sub.cancel;
      }, isBroadcast: true);

  /// Asks the user to allow notifications (Android 13+ and iOS show their prompt; after the user answered, the
  /// system answers at once with that choice). For apps that set `askNotificationPermission: false` and ask at their
  /// own moment. The answer arrives on [onNotificationPermissionChanged].
  static Future<void> requestNotificationPermission() =>
      _channel.invokeMethod<void>('requestNotificationPermission');

  /// Whether notifications may be shown now (see [AbrovaPushNotificationPermission]).
  static Future<AbrovaPushNotificationPermission> notificationPermission() async {
    final enabled = await _channel.invokeMethod<bool>('areNotificationsEnabled');
    if (enabled == null) return AbrovaPushNotificationPermission.notNeeded;
    return enabled ? AbrovaPushNotificationPermission.allowed : AbrovaPushNotificationPermission.notAllowed;
  }

  /// Opens this app's notification settings, where the user can turn notifications back on (an app can't do it
  /// itself, and the system asks only once). Returns false if no settings page could be opened.
  static Future<bool> openNotificationSettings() async {
    final opened = await _channel.invokeMethod<bool>('openNotificationSettings');
    return opened ?? false;
  }

  /// Open system settings for the push service notification channel.
  /// The user can toggle the channel off to hide the persistent notification
  /// while keeping the push service alive in the background.
  /// Only works on Android 8.0+ (API 26+). No-op on iOS and older Android.
  static Future<void> openServiceNotificationSettings() async {
    await _channel.invokeMethod('openServiceNotificationSettings');
  }

  // ==================== State Getters ====================

  /// Get current network state
  static Future<NetworkState> getNetworkState() async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('getNetworkState');
    if (result == null) {
      return NetworkState(isAvailable: false, networkType: NetworkType.unknown);
    }
    return NetworkState.fromMap(result);
  }

  /// Get current app state (foreground/background)
  static Future<AppState> getAppState() async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('getAppState');
    if (result == null) {
      return AppState(isInForeground: false);
    }
    return AppState.fromMap(result);
  }

  /// Check if the app is currently in foreground
  static Future<bool> isInForeground() async {
    final state = await getAppState();
    return state.isInForeground;
  }

  /// Internal method to track analytics events.
  static void _trackEvent(
    AbrovaPushAnalyticsEvent event, [
    Map<String, dynamic>? properties,
  ]) {
    if (_analyticsEnabled && _analyticsCallback != null) {
      try {
        _analyticsCallback!(event, properties);
      } catch (e) {
        print('[AbrovaPush] Analytics callback error: $e');
      }
    }
  }

  /// Handle method calls from native side
  static Future<dynamic> _handleMethod(MethodCall call) async {
    // Asked by the native SDK; the answer is a token, so nothing is logged.
    if (call.method == 'getUserToken') return _getUserToken();

    print('[AbrovaPush] _handleMethod called: ${call.method}');
    print('[AbrovaPush] Arguments: ${call.arguments}');

    switch (call.method) {
      case 'onAuthError':
        if (call.arguments is Map) {
          final args = call.arguments as Map<dynamic, dynamic>;
          final code = args['code'] as String? ?? '';
          final providerFailed = code == AbrovaPushAuthErrorEvent.tokenProviderFailed;
          final event = AbrovaPushAuthErrorEvent(
            code: code,
            message: args['message'] as String? ?? 'Authentication failed',
            error: providerFailed ? _tokenProviderError : null,
          );
          if (providerFailed) _tokenProviderError = null;
          _onAuthError?.call(event);
        }
        break;

      case 'onMessage':
        print('[AbrovaPush] onMessage handler - callback set: ${_onMessage != null}');
        if (_onMessage != null) {
          final message = AbrovaPushMessage.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] Parsed message: $message');
          _onMessage!(message);
          _trackEvent(AbrovaPushAnalyticsEvent.messageReceived, {
            'title': message.title,
            'silent': message.silent,
          });
        } else {
          print('[AbrovaPush] WARNING: onMessage callback is null!');
        }
        break;

      case 'onConnectionState':
        print('[AbrovaPush] onConnectionState handler - callback set: ${_onConnectionState != null}');
        final connected = call.arguments as bool;
        _onConnectionState?.call(connected);
        _trackEvent(
          connected
              ? AbrovaPushAnalyticsEvent.connected
              : AbrovaPushAnalyticsEvent.disconnected,
        );
        break;

      case 'onRegistered':
        print('[AbrovaPush] onRegistered handler - callback set: ${_onRegistered != null}');
        final deviceId = call.arguments as String;
        _onRegistered?.call(deviceId);
        _trackEvent(AbrovaPushAnalyticsEvent.deviceRegistered, {
          'device_id': deviceId,
        });
        break;

      case 'onError':
        print('[AbrovaPush] onError handler - callback set: ${_onError != null}');
        final errorMsg = call.arguments as String;
        _onError?.call(errorMsg);
        _trackEvent(AbrovaPushAnalyticsEvent.connectionError, {
          'error': errorMsg,
        });
        break;

      case 'onNotificationPermissionChanged':
        if (call.arguments is bool && !_permission.isClosed) {
          _permission.add(call.arguments as bool
              ? AbrovaPushNotificationPermission.allowed
              : AbrovaPushNotificationPermission.notAllowed);
        }
        break;

      case 'onDetailedError':
        print('[AbrovaPush] onDetailedError handler - callback set: ${_onDetailedError != null}');
        if (call.arguments is Map) {
          final error = AbrovaPushError.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] Parsed error: $error');
          _onDetailedError?.call(error);
          _trackEvent(AbrovaPushAnalyticsEvent.connectionError, {
            'error_code': error.code,
            'error_message': error.message,
          });
        }
        break;

      case 'onReconnecting':
        print('[AbrovaPush] onReconnecting handler - callback set: ${_onReconnecting != null}');
        if (call.arguments is Map) {
          final state = ReconnectionState.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] Reconnection state: $state');
          _onReconnecting?.call(state);
          _trackEvent(AbrovaPushAnalyticsEvent.retryStarted, {
            'retry_attempt': state.retryAttempt,
            'next_retry_ms': state.nextRetryMs,
          });
        }
        break;

      case 'onNetworkState':
        print('[AbrovaPush] onNetworkState handler - callback set: ${_onNetworkState != null}');
        if (call.arguments is Map) {
          final state = NetworkState.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] Network state: $state');
          _onNetworkState?.call(state);
          _trackEvent(AbrovaPushAnalyticsEvent.networkStateChanged, {
            'is_available': state.isAvailable,
            'network_type': state.networkType.name,
          });
        }
        break;

      case 'onAppState':
        print('[AbrovaPush] onAppState handler - callback set: ${_onAppState != null}');
        if (call.arguments is Map) {
          final state = AppState.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] App state: $state');
          _onAppState?.call(state);
          _trackEvent(AbrovaPushAnalyticsEvent.appStateChanged, {
            'is_in_foreground': state.isInForeground,
          });
        }
        break;

      case 'onAppUpdated':
        print('[AbrovaPush] onAppUpdated handler - callback set: ${_onAppUpdated != null}');
        if (call.arguments is Map) {
          final info = AppUpdateInfo.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] App update info: $info');
          _onAppUpdated?.call(info);
          _trackEvent(AbrovaPushAnalyticsEvent.appUpdated, {
            'previous_version': info.previousVersion,
            'current_version': info.currentVersion,
            'needs_reregistration': info.needsReregistration,
          });
        }
        break;

      // In-App Message handlers
      case 'onInAppMessageReady':
        print('[AbrovaPush] onInAppMessageReady handler - callback set: ${_onInAppMessageReady != null}');
        if (call.arguments is Map) {
          final message = InAppMessage.fromMap(
            Map<String, dynamic>.from(call.arguments as Map),
          );
          print('[AbrovaPush] In-app message ready: ${message.name}');
          final callback = _onInAppMessageReady;
          if (callback != null) {
            callback(message);
          } else {
            // Shown (and counted) by the native side already: keep it for the display that is about to listen.
            _waitingInApp = message;
            _waitingInAppAt = DateTime.now();
          }
          _trackEvent(AbrovaPushAnalyticsEvent.inAppMessageDisplayed, {
            'message_id': message.id,
            'message_name': message.name,
            'type': message.type.value,
          });
        }
        break;

      case 'onInAppButtonClick':
        print('[AbrovaPush] onInAppButtonClick handler - callback set: ${_onInAppButtonClick != null}');
        if (call.arguments is Map) {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          final message = InAppMessage.fromMap(
            Map<String, dynamic>.from(args['message']),
          );
          final button = InAppButton.fromMap(
            Map<String, dynamic>.from(args['button']),
          );
          print('[AbrovaPush] In-app button clicked: ${button.text}');
          _onInAppButtonClick?.call(message, button);
          _trackEvent(AbrovaPushAnalyticsEvent.inAppButtonClicked, {
            'message_id': message.id,
            'button_id': button.id,
            'button_action': button.action.value,
          });
        }
        break;

      case 'onInAppMessageDismissed':
        print('[AbrovaPush] onInAppMessageDismissed handler - callback set: ${_onInAppMessageDismissed != null}');
        if (call.arguments is Map) {
          final message = InAppMessage.fromMap(
            Map<String, dynamic>.from(call.arguments as Map),
          );
          print('[AbrovaPush] In-app message dismissed: ${message.name}');
          _onInAppMessageDismissed?.call(message);
          _trackEvent(AbrovaPushAnalyticsEvent.inAppMessageDismissed, {
            'message_id': message.id,
            'message_name': message.name,
          });
        }
        break;

      case 'onNotificationAction':
        print('[AbrovaPush] onNotificationAction handler - callback set: ${_onNotificationAction != null}');
        if (call.arguments is Map) {
          final event = NotificationActionEvent.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] Notification action tapped: ${event.actionId}');
          if (_onNotificationAction != null) {
            _onNotificationAction!(event);
          } else {
            // Cold start: the button opened the app and Dart is not ready yet.
            _pendingAction = event;
          }
        }
        break;

      // A/B Testing handlers
      case 'onABTestVariantAssigned':
        print('[AbrovaPush] onABTestVariantAssigned handler - callback set: ${_onABTestVariantAssigned != null}');
        if (call.arguments is Map) {
          final variant = ABTestVariant.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          print('[AbrovaPush] A/B test variant assigned: ${variant.variantName}');
          _onABTestVariantAssigned?.call(variant);
          _trackEvent(AbrovaPushAnalyticsEvent.abTestVariantAssigned, {
            'test_id': variant.testId,
            'variant_id': variant.variantId,
            'variant_name': variant.variantName,
          });
        }
        break;

      case 'onABTestError':
        print('[AbrovaPush] onABTestError handler - callback set: ${_onABTestError != null}');
        if (call.arguments is Map) {
          final args = call.arguments as Map<dynamic, dynamic>;
          final testId = args['testId'] as String? ?? '';
          final error = args['error'] as String? ?? 'Unknown error';
          print('[AbrovaPush] A/B test error for $testId: $error');
          _onABTestError?.call(testId, error);
        }
        break;

      case 'onNotificationTapped':
        if (call.arguments is Map) {
          final message = AbrovaPushMessage.fromMap(
            call.arguments as Map<dynamic, dynamic>,
          );
          if (_onNotificationTapped != null) {
            _onNotificationTapped!(message);
          } else {
            // Cold start: the tap launched the app and Dart is not ready yet.
            // Hold it for getInitialMessage() to pick up.
            _pendingTappedMessage = message;
          }
        }
        break;

      // Inbox real-time handlers
      case 'onInboxMessageReceived':
        print('[AbrovaPush] onInboxMessageReceived handler');
        if (_onInboxMessage != null && call.arguments is Map) {
          final message = InboxMessage.fromMap(
            Map<String, dynamic>.from(call.arguments as Map),
          );
          _onInboxMessage!(message);
        }
        break;

      case 'onInboxMessageStatusChanged':
        print('[AbrovaPush] onInboxMessageStatusChanged handler');
        if (_onInboxMessageStatusChanged != null && call.arguments is Map) {
          final args = call.arguments as Map<dynamic, dynamic>;
          final messageId = args['messageId'] as String? ?? '';
          final statusStr = args['status'] as String? ?? 'unread';
          final status = InboxMessageStatus.values.firstWhere(
            (s) => s.name == statusStr,
            orElse: () => InboxMessageStatus.unread,
          );
          _onInboxMessageStatusChanged!(messageId, status);
        }
        break;

      default:
        print('[AbrovaPush] Unknown method: ${call.method}');
    }
  }
}
