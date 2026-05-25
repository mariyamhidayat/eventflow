import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

/// Plays varied system notification sounds (random pick per alert).
class NotificationSoundService {
  static final Random _random = Random();

  static final List<({AndroidSound? android, IosSound? ios})> _soundPairs = [
    (android: AndroidSounds.notification, ios: IosSounds.triTone),
    (android: AndroidSounds.notification, ios: IosSounds.glass),
    (android: AndroidSounds.notification, ios: IosSounds.chime),
    (android: AndroidSounds.notification, ios: IosSounds.bell),
    (android: AndroidSounds.ringtone, ios: IosSounds.electronic),
    (android: AndroidSounds.ringtone, ios: IosSounds.horn),
    (android: AndroidSounds.alarm, ios: IosSounds.newMail),
    (android: AndroidSounds.alarm, ios: IosSounds.receivedMessage),
  ];

  static Future<void> playRandomAlert({
    required bool enabled,
    required bool busyMode,
  }) async {
    if (!enabled || busyMode) return;

    try {
      HapticFeedback.heavyImpact();
      final pick = _soundPairs[_random.nextInt(_soundPairs.length)];
      await FlutterRingtonePlayer().play(
        android: pick.android,
        ios: pick.ios,
        looping: false,
        asAlarm: false,
        volume: 1.0,
      );
    } catch (_) {
      try {
        final fallback = _random.nextInt(3);
        if (fallback == 0) {
          await FlutterRingtonePlayer().playNotification();
        } else if (fallback == 1) {
          await FlutterRingtonePlayer().playRingtone(looping: false);
        } else {
          await SystemSound.play(SystemSoundType.alert);
        }
      } catch (_) {
        await SystemSound.play(SystemSoundType.click);
      }
    }
  }

  static Future<void> playAlert({
    required bool enabled,
    required bool busyMode,
  }) async {
    await playRandomAlert(enabled: enabled, busyMode: busyMode);
  }
}
