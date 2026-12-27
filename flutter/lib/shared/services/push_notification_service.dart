import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/ekub_repository.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class PushNotificationService {
  PushNotificationService(this._repo);

  final EkubRepository _repo;
  bool _initialized = false;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _msgSub;

  Future<void> initIfNeeded() async {
    if (_initialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await FirebaseMessaging.instance.requestPermission();

      _tokenSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        try {
          await _repo.updateFcmToken(token);
        } catch (_) {}
      });

      _msgSub = FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title;
        final body = message.notification?.body;
        if (title != null || body != null) {
          scaffoldMessengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(
                [if (title != null) title, if (body != null) body].join(': '),
              ),
            ),
          );
        }
      });

      _initialized = true;
    } catch (_) {
      // Firebase not available (e.g., unit tests or unsupported platform)
    }
  }

  Future<void> syncToken() async {
    try {
      await initIfNeeded();
      if (!_initialized) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _repo.updateFcmToken(token);
      }
    } catch (_) {}
  }

  Future<void> clearToken() async {
    try {
      await _repo.updateFcmToken(null);
    } catch (_) {}
  }

  void dispose() {
    _tokenSub?.cancel();
    _msgSub?.cancel();
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final service = PushNotificationService(ref.watch(ekubRepositoryProvider));
  ref.onDispose(service.dispose);
  return service;
});
