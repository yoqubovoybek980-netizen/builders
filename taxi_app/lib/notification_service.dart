import 'dart:html' as html;
import 'package:flutter/services.dart';

class NotificationService {
  static Future<void> requestPermission() async {
    try {
      if (html.Notification.supported) {
        await html.Notification.requestPermission();
      }
    } catch (e) {
      // qo'llab-quvvatlanmasa jim o'tkazamiz
    }
  }

  static void show(String title, String body) {
    try {
      if (html.Notification.supported && html.Notification.permission == 'granted') {
        html.Notification(title, body: body);
      }
    } catch (e) {
      // xato bo'lsa jim o'tkazamiz
    }
    SystemSound.play(SystemSoundType.alert);
  }
}
