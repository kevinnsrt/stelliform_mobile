import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/firebase_options.dart';

/// Top-level background FCM handler invoked in its own isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    debugPrint('[FCM] Background init skipped: $e');
  }
  debugPrint('[FCM] Background message received: ${message.messageId}');
}

/// Callback invoked when a user taps a notification with a resolved route.
typedef NotificationNavigateCallback =
    void Function(String route, Map<String, dynamic> data);

/// Callback invoked when an FCM message arrives while the app is in foreground.
typedef ForegroundMessageCallback = void Function(RemoteMessage message);

/// Centralized Firebase & FCM setup, permission, token, and message handling.
class PushNotificationService {
  PushNotificationService._();

  /// Shared singleton instance.
  static final PushNotificationService instance = PushNotificationService._();

  /// Android notification channel ID matching AndroidManifest default metadata.
  static const String defaultChannelId = 'stelliform_default_channel';
  static const String defaultChannelName = 'Notifikasi Operasional';
  static const String defaultChannelDescription =
      'Notifikasi pesanan antar, verifikasi pengantaran, dan approval pengadaan.';

  static const AndroidNotificationChannel _defaultChannel =
      AndroidNotificationChannel(
        defaultChannelId,
        defaultChannelName,
        description: defaultChannelDescription,
        importance: Importance.high,
      );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _registeredSub;
  StreamSubscription<String>? _unregisteredSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;
  NotificationNavigateCallback? _onNavigate;
  ForegroundMessageCallback? _onForegroundMessage;
  (String route, Map<String, dynamic> data)? _pendingNavigation;
  ApiClient? _apiClient;
  bool Function()? _isAuthenticated;

  bool _initialized = false;
  String? _currentToken;

  /// Whether Firebase and FCM listeners were initialized successfully.
  bool get isInitialized => _initialized;

  /// Latest cached FCM device token, if available.
  String? get currentToken => _currentToken;

  /// Initializes Firebase, local notifications, permissions, and FCM handlers.
  ///
  /// Fails safely if Firebase credentials (`google-services.json` /
  /// `firebase_options.dart`) have not been configured yet.
  Future<void> initialize({NotificationNavigateCallback? onNavigate}) async {
    if (onNavigate != null) {
      _onNavigate = onNavigate;
    }
    if (_initialized) return;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _initLocalNotifications();
      await requestPermission();
      await _setupTokenListeners();
      await _setupMessageHandlers();

      _initialized = true;
    } catch (e) {
      debugPrint('[FCM] Initialization skipped (safe fallback): $e');
    }
  }

  /// Updates the foreground message listener for in-app notification feed sync.
  void setForegroundMessageHandler(ForegroundMessageCallback? handler) {
    _onForegroundMessage = handler;
  }

  /// Updates the navigation handler (e.g. once GoRouter is mounted).
  void setNavigationHandler(NotificationNavigateCallback? onNavigate) {
    _onNavigate = onNavigate;
    final pending = _pendingNavigation;
    if (onNavigate != null && pending != null) {
      _pendingNavigation = null;
      onNavigate(pending.$1, pending.$2);
    }
  }

  /// Attaches [ApiClient] and auth state reader for backend token synchronization.
  void attachClient(
    ApiClient apiClient, {
    required bool Function() isAuthenticated,
  }) {
    _apiClient = apiClient;
    _isAuthenticated = isAuthenticated;
  }

  /// Requests OS notification permissions (iOS/macOS and Android 13+).
  Future<NotificationSettings?> requestPermission() async {
    if (Firebase.apps.isEmpty) return null;

    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();

    return settings;
  }

  /// Retrieves the current FCM registration token/FID, requesting registration if needed.
  Future<String?> getToken() async {
    if (Firebase.apps.isEmpty) return null;
    if (_currentToken != null) return _currentToken;
    try {
      await FirebaseMessaging.instance.register();
      return _currentToken;
    } catch (e) {
      debugPrint('[FCM] Failed to register device token: $e');
      return null;
    }
  }

  /// Sends the FCM device token to the backend when a user session is active.
  Future<void> registerDeviceToken({String? userId}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return;

    final client = _apiClient;
    if (client == null) {
      debugPrint('[FCM] Ready to sync token for user=$userId (client not attached)');
      return;
    }

    try {
      await client.post<Map<String, dynamic>>(
        ApiEndpoints.fcmToken,
        data: {
          'fcm_token': token,
          'device_type': defaultTargetPlatform.name,
        },
      );
      debugPrint('[FCM] Token synced for user=$userId');
    } catch (e) {
      debugPrint('[FCM] Failed to sync token to backend: $e');
    }
  }

  /// Removes the FCM device token from backend and Firebase upon user logout.
  Future<void> unregisterDeviceToken() async {
    final client = _apiClient;
    final tokenToDelete = _currentToken;
    if (client != null) {
      try {
        await client.delete<Map<String, dynamic>>(
          ApiEndpoints.fcmToken,
          data: tokenToDelete != null ? {'fcm_token': tokenToDelete} : null,
        );
      } catch (e) {
        debugPrint('[FCM] Failed to delete token on backend: $e');
      }
    }

    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseMessaging.instance.unregister();
      _currentToken = null;
    } catch (e) {
      debugPrint('[FCM] Failed to unregister device token: $e');
    }
  }

  /// Resolves a GoRouter target path from notification payload `target_route` or `type`.
  static String? parseTargetRoute(Map<String, dynamic> data) {
    final explicitRoute = data['target_route']?.toString().trim();
    if (explicitRoute != null && explicitRoute.startsWith('/')) {
      return switch (explicitRoute) {
        '/scm/deliveries' => AppRoutes.deliveryDispatch,
        '/finance' => AppRoutes.financeProcurement,
        '/owner' => AppRoutes.ownerProcurement,
        '/finance/payroll-history' => AppRoutes.myPayrollHistory,
        _ => explicitRoute,
      };
    }

    switch (data['type']?.toString().trim()) {
      case 'delivery_order':
        return AppRoutes.deliveryDispatch;
      case 'delivery_verify':
      case 'procurement_finance':
      case 'procurement_received':
      case 'procurement_partial':
        return AppRoutes.financeProcurement;
      case 'procurement_owner_approval':
        return AppRoutes.ownerProcurement;
      case 'procurement_receive':
        return AppRoutes.procurement;
      case 'opname_review':
      case 'opname_result':
        return AppRoutes.stockOpname;
      case 'payroll_paid':
        return AppRoutes.myPayrollHistory;
      default:
        return null;
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            _handleNotificationTap(decoded);
          }
        } catch (e) {
          debugPrint('[FCM] Invalid local notification payload: $e');
        }
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_defaultChannel);
  }

  Future<void> _setupTokenListeners() async {
    await _registeredSub?.cancel();
    _registeredSub = FirebaseMessaging.instance.onRegistered.listen((token) {
      _currentToken = token;
      debugPrint('[FCM] Device registered/refreshed');
      if (_isAuthenticated?.call() == true) {
        unawaited(registerDeviceToken());
      }
    });

    await _unregisteredSub?.cancel();
    _unregisteredSub = FirebaseMessaging.instance.onUnregistered.listen((_) {
      _currentToken = null;
      debugPrint('[FCM] Device unregistered');
    });

    await FirebaseMessaging.instance.register();
  }

  Future<void> _setupMessageHandlers() async {
    await _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen(_showForegroundBanner);

    await _onMessageOpenedSub?.cancel();
    _onMessageOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((
      message,
    ) {
      _handleNotificationTap(message.data);
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage.data);
    }
  }

  Future<void> _showForegroundBanner(RemoteMessage message) async {
    _onForegroundMessage?.call(message);

    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          defaultChannelId,
          defaultChannelName,
          channelDescription: defaultChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: message.data.isEmpty ? null : jsonEncode(message.data),
    );
  }

  void _handleNotificationTap(Map<String, dynamic> data) {
    final route = parseTargetRoute(data);
    if (route == null) return;
    final handler = _onNavigate;
    if (handler == null) {
      _pendingNavigation = (route, data);
      return;
    }
    handler(route, data);
  }

  /// Cancels active stream subscriptions (useful for testing/cleanup).
  Future<void> dispose() async {
    await _registeredSub?.cancel();
    await _unregisteredSub?.cancel();
    await _onMessageSub?.cancel();
    await _onMessageOpenedSub?.cancel();
    _registeredSub = null;
    _unregisteredSub = null;
    _onMessageSub = null;
    _onMessageOpenedSub = null;
    _initialized = false;
  }
}
