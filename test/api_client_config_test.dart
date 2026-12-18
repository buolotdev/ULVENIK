import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/services/api_client.dart';
import 'package:ulvenik/services/api_config.dart';
import 'package:ulvenik/services/auth_session_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiConfig defaults to live Render API URL with cold-start timeout', () {
    expect(ApiConfig.baseUrl, 'https://ulvenik-api.onrender.com/api/v1');
    expect(ApiConfig.requestTimeout.inSeconds, greaterThanOrEqualTo(60));
  });

  test('UlvenikApiClient wires Firebase login, push token, promo redeem, and Stripe checkout', () async {
    final session = AuthSessionStore();
    await session.load();

    final recordedRequests = <(String, String, Map<String, dynamic>?, String?)>[];

    final mockHttp = MockClient((request) async {
      final decoded = request.body.isNotEmpty
          ? jsonDecode(request.body) as Map<String, dynamic>
          : null;
      recordedRequests.add((
        request.method,
        request.url.path,
        decoded,
        request.headers['Authorization'],
      ));

      if (request.url.path.endsWith('/auth/firebase')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'access_token': 'jwt-access-1',
              'refresh_token': 'jwt-refresh-1',
              'device_id': session.deviceId,
              'entitlements': ['CORE', 'TRAINER_PACK'],
              'user': {'id': 'u-1', 'email': 'handler@ulvenik.com'},
            },
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/auth/devices/current/push-token')) {
        return http.Response(
          jsonEncode({'success': true, 'data': {'updated': true}}),
          200,
        );
      }

      if (request.url.path.endsWith('/subscriptions/redeem')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'redeemed': true,
              'tier': 'SPORT_PACK',
              'expires_at': '2027-01-15T00:00:00.000Z',
            },
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/subscriptions/checkout')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'checkout_session_id': 'cs_test_123',
              'checkout_url': 'https://checkout.stripe.com/c/pay/cs_test_123',
              'tier': 'TRAINER_PACK',
            },
          }),
          200,
        );
      }

      return http.Response('Not found', 404);
    });

    final client = UlvenikApiClient(httpClient: mockHttp, sessionStore: session);

    await client.signInWithFirebase(
      idToken: 'firebase-id-token-sample-123456',
      firstName: 'Haram',
      lastName: 'Nawaz',
      pushToken: 'fcm-token-xyz',
    );
    expect(session.accessToken, 'jwt-access-1');
    expect(session.hasEntitlement('TRAINER_PACK'), isTrue);

    await client.updatePushToken('fcm-token-refreshed');
    final redeemRes = await client.redeemPromoCode(' ulvenik-vip ');
    expect(redeemRes['tier'], 'SPORT_PACK');

    final checkoutRes = await client.createStripeCheckout(
      tier: 'TRAINER_PACK',
      priceId: 'price_123',
    );
    expect(
      checkoutRes['checkout_url'],
      'https://checkout.stripe.com/c/pay/cs_test_123',
    );

    expect(recordedRequests.length, 4);
    expect(recordedRequests[0].$1, 'POST');
    expect(recordedRequests[0].$2, endsWith('/auth/firebase'));
    expect(recordedRequests[0].$3?['pushToken'], 'fcm-token-xyz');
    expect(recordedRequests[0].$4, isNull);

    expect(recordedRequests[1].$1, 'PATCH');
    expect(recordedRequests[1].$2, endsWith('/auth/devices/current/push-token'));
    expect(recordedRequests[1].$3?['pushToken'], 'fcm-token-refreshed');
    expect(recordedRequests[1].$4, 'Bearer jwt-access-1');

    expect(recordedRequests[2].$1, 'POST');
    expect(recordedRequests[2].$2, endsWith('/subscriptions/redeem'));
    expect(recordedRequests[2].$3?['code'], 'ULVENIK-VIP');

    expect(recordedRequests[3].$1, 'POST');
    expect(recordedRequests[3].$2, endsWith('/subscriptions/checkout'));
    expect(recordedRequests[3].$3?['tier'], 'TRAINER_PACK');
    expect(recordedRequests[3].$3?['priceId'], 'price_123');
  });
}
