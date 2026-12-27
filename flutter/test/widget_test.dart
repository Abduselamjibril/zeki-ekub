import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ekub_app/core/config/app_config.dart';
import 'package:ekub_app/core/network/api_exception.dart';
import 'package:ekub_app/core/storage/token_storage.dart';
import 'package:ekub_app/shared/auth/login_screen.dart';
import 'package:ekub_app/shared/models/ekub.dart';
import 'package:ekub_app/shared/models/payout.dart';

class _FakeTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> clearToken() async => _token = null;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async => _token = token;
}

void main() {
  test('Ekub and Payout models parse backend payloads accurately', () {
    final ekub = Ekub.fromJson({
      'id': 1,
      'collector_id': 2,
      'name': 'Daily Saver',
      'type': 'INDIVIDUAL_DAILY_CREDIT',
      'base_amount': '500.00',
      'commission_type': 'FIXED',
      'commission_value': '20.00',
      'frequency': 'DAILY',
      'total_rounds': 30,
      'start_date': '2026-01-01',
      'status': 'COMPLETED',
      'automatic_draw_enabled': false,
      'draw_reminder_lead_minutes': 60,
      'maturity_payout_status': 'NOT_PAID',
    });

    expect(ekub.isIndividual, isTrue);
    expect(ekub.automaticDrawEnabled, isFalse);
    expect(ekub.maturityPayoutStatus, 'NOT_PAID');

    final payout = Payout.fromJson({
      'id': 9,
      'ekub_id': 1,
      'ekub_member_id': 3,
      'recipient_user_id': 4,
      'payout_type': 'MATURITY',
      'amount': '15000.00',
      'paid_at': '2026-02-01T10:00:00Z',
      'has_slip': true,
      'status': 'AWAITING_RECIPIENT_CONFIRMATION',
    });

    expect(payout.canConfirm, isTrue);
    expect(payout.canDispute, isTrue);
  });

  test('ApiException extracts Laravel validation field errors', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/auth/login'),
      response: Response(
        requestOptions: RequestOptions(path: '/auth/login'),
        statusCode: 422,
        data: {
          'message': 'Validation failed',
          'errors': {
            'phone_number': ['Enter a valid Ethiopian mobile number.'],
          },
        },
      ),
    );

    final parsed = ApiException.fromDio(err);
    expect(parsed.statusCode, 422);
    expect(parsed.message, 'Enter a valid Ethiopian mobile number.');
  });

  testWidgets('LoginScreen renders unified app title and validates PIN', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(baseUrl: 'http://localhost:8000/api/v1'),
          ),
          tokenStorageProvider.overrideWithValue(_FakeTokenStorage()),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Zeki Ekub'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(find.text('Enter your mobile number'), findsOneWidget);
    expect(find.text('Enter a 4 to 6 digit PIN'), findsOneWidget);

    // Switch language to Amharic
    await tester.tap(find.text('EN | አማ'));
    await tester.pump();
    expect(find.text('ዘኪ እቁብ'), findsOneWidget);
    expect(find.text('ግባ'), findsOneWidget);
  });
}
