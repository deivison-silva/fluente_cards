import 'dart:developer';

import 'package:fluent_cards/app/copy/fun_copy.dart';
import 'package:fluent_cards/features/notifications/domain/review_notifier.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Android implementation backed by `flutter_local_notifications` (local
/// alarms only: no server, no push).
class LocalReviewNotifier implements ReviewNotifier {
  LocalReviewNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _notificationId = 1;
  static const _channelId = 'review_reminders';
  static const _systemChannel = MethodChannel(
    'dev.deivisonsilva.fluent_cards/system',
  );

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initialization;

  Future<void> _ensureInitialized() => _initialization ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      )
      .then((_) {});

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    return await _android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<bool> hasPermission() async {
    await _ensureInitialized();
    return await _android?.areNotificationsEnabled() ?? true;
  }

  @override
  Future<void> schedule({required DateTime at, required int dueCount}) async {
    await _ensureInitialized();
    // Varies between reminders, stable for the same one.
    final seed = at.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    await _plugin.zonedSchedule(
      id: _notificationId,
      title: FunCopy.notificationTitle(seed),
      body: FunCopy.notificationBody(dueCount, seed),
      // An absolute instant: UTC avoids needing the device's time zone.
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Lembretes de revisão',
          channelDescription: 'Avisa quando há cards prontos para revisar.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      // Inexact: needs no exact-alarm permission; a few minutes' delay is
      // harmless for flashcards.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel() async {
    await _ensureInitialized();
    await _plugin.cancel(id: _notificationId);
  }

  @override
  Future<void> openNotificationSettings() =>
      _invoke('openNotificationSettings');

  @override
  Future<void> openBatterySettings() => _invoke('openBatterySettings');

  Future<void> _invoke(String method) async {
    try {
      await _systemChannel.invokeMethod<void>(method);
    } on PlatformException catch (error) {
      log('FluentCards: $method failed', error: error);
    } on MissingPluginException catch (error) {
      log('FluentCards: $method unavailable', error: error);
    }
  }
}
