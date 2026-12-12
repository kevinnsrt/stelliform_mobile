import 'package:flutter_test/flutter_test.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/notifications/push_notification_service.dart';

void main() {
  group('PushNotificationService.parseTargetRoute', () {
    test('prefers explicit target_route when it starts with slash', () {
      expect(
        PushNotificationService.parseTargetRoute({
          'target_route': '/owner/procurement',
          'type': 'delivery_order',
        }),
        AppRoutes.ownerProcurement,
      );
    });

    test('maps cross-role notification types to canonical routes', () {
      expect(
        PushNotificationService.parseTargetRoute({'type': 'delivery_order'}),
        AppRoutes.deliveryDispatch,
      );
      expect(
        PushNotificationService.parseTargetRoute({'type': 'delivery_verify'}),
        AppRoutes.financeProcurement,
      );
      expect(
        PushNotificationService.parseTargetRoute({
          'type': 'procurement_finance',
        }),
        AppRoutes.financeProcurement,
      );
      expect(
        PushNotificationService.parseTargetRoute({
          'type': 'procurement_owner_approval',
        }),
        AppRoutes.ownerProcurement,
      );
      expect(
        PushNotificationService.parseTargetRoute({
          'type': 'procurement_receive',
        }),
        AppRoutes.procurement,
      );
    });

    test('returns null for unknown or empty payloads', () {
      expect(PushNotificationService.parseTargetRoute({}), isNull);
      expect(
        PushNotificationService.parseTargetRoute({'type': 'unknown'}),
        isNull,
      );
    });
  });

  test('initialize fails safely without throwing when unconfigured', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PushNotificationService.instance.initialize();
    expect(PushNotificationService.instance.isInitialized, isFalse);
  });
}
