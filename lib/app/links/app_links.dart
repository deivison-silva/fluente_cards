import 'dart:developer';

import 'package:flutter/services.dart';

/// Where the app's public pages and contact live.
abstract final class AppInfo {
  static const privacyPolicyUrl =
      'https://deivison-silva.github.io/fluente_cards/privacidade.html';
  static const contactEmail = 'deivison.ds1999@gmail.com';
}

/// Leaving the app for the browser or the e-mail app, and the installed
/// version; behind an interface so tests never reach the platform.
abstract interface class AppLinks {
  /// Returns `false` when nothing on the phone could open it.
  Future<bool> openUrl(String url);

  /// Opens the e-mail app addressed to [to]; `false` when there is none.
  Future<bool> sendEmail(String to, {String? subject});

  /// "1.8.0", or `null` when unknown.
  Future<String?> appVersion();
}

/// Opens nothing (tests, unsupported platforms).
class NoopAppLinks implements AppLinks {
  const NoopAppLinks();

  @override
  Future<bool> openUrl(String url) async => false;

  @override
  Future<bool> sendEmail(String to, {String? subject}) async => false;

  @override
  Future<String?> appVersion() async => null;
}

/// Android intents, through the app's own system channel.
class DeviceAppLinks implements AppLinks {
  const DeviceAppLinks([
    this._channel = const MethodChannel(
      'dev.deivisonsilva.fluent_cards/system',
    ),
  ]);

  final MethodChannel _channel;

  @override
  Future<bool> openUrl(String url) => _call('openUrl', {'url': url});

  @override
  Future<bool> sendEmail(String to, {String? subject}) =>
      _call('sendEmail', {'to': to, 'subject': subject});

  @override
  Future<String?> appVersion() async {
    try {
      return await _channel.invokeMethod<String>('appVersion');
    } on PlatformException catch (error) {
      log('FluentCards: appVersion failed', error: error);
    } on MissingPluginException catch (error) {
      log('FluentCards: appVersion unavailable', error: error);
    }
    return null;
  }

  Future<bool> _call(String method, Map<String, Object?> arguments) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
      return true;
    } on PlatformException catch (error) {
      log('FluentCards: $method failed', error: error);
    } on MissingPluginException catch (error) {
      log('FluentCards: $method unavailable', error: error);
    }
    return false;
  }
}
