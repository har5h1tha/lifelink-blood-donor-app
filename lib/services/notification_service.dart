import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/routes.dart';
import '../models/request_model.dart';
import '../models/user_model.dart';

/// Give this to MaterialApp(navigatorKey: navigatorKey) so a notification
/// tap can open a screen from anywhere.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Push notifications (Firebase Cloud Messaging).
/// 1. Asks permission and saves this phone's token in Firestore (fcm_tokens/{uid}).
/// 2. The notifier server reads those tokens and sends the pushes.
/// 3. Tapping a notification opens that blood request.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  bool _listening = false;
  StreamSubscription<String>? _tokenSub;

  /// Call after a user logs in.
  Future<void> start(UserModel user) async {
    try {
      final settings = await _fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await _fcm.getToken();
      if (token != null) await _saveToken(user.uid, token);

      // A token can change over time, so keep it up to date
      await _tokenSub?.cancel();
      _tokenSub = _fcm.onTokenRefresh.listen((t) => _saveToken(user.uid, t));

      if (!_listening) {
        _listening = true;
        FirebaseMessaging.onMessage.listen(_showInApp); // app is open
        FirebaseMessaging.onMessageOpenedApp.listen(_openFromMessage); // tapped, app in background
        final initial = await _fcm.getInitialMessage(); // tapped, app was closed
        if (initial != null) {
          await Future.delayed(const Duration(seconds: 3)); // let the splash finish
          _openFromMessage(initial);
        }
      }
    } catch (_) {
      // Notifications are optional: never crash the app because of them
    }
  }

  /// Call before logout, so this phone stops receiving this user's alerts.
  Future<void> stop(String uid) async {
    try {
      await _tokenSub?.cancel();
      _tokenSub = null;
      await _db.collection('fcm_tokens').doc(uid).delete();
    } catch (_) {}
  }

  Future<void> _saveToken(String uid, String token) {
    return _db.collection('fcm_tokens').doc(uid).set({
      'token': token,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  // Android does not show a banner while the app is open, so show a SnackBar
  void _showInApp(RemoteMessage m) {
    final ctx = navigatorKey.currentContext;
    final n = m.notification;
    if (ctx == null || n == null) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text('${n.title ?? ''}\n${n.body ?? ''}'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(label: 'View', onPressed: () => _openFromMessage(m)),
      ),
    );
  }

  Future<void> _openFromMessage(RemoteMessage m) async {
    final id = m.data['requestId'];
    final nav = navigatorKey.currentState;
    if (id == null || nav == null) return;
    final doc = await _db.collection(requestsCollection).doc(id).get();
    if (!doc.exists) return;
    nav.pushNamed(
      AppRoutes.requestDetails,
      arguments: RequestModel.fromMap(doc.data()!, doc.id),
    );
  }
}
