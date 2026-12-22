import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backup/offsite_backup.dart';
import '../db/shoe_repository.dart';
import '../models/shoe.dart';
import '../screens/shoe_size_report_screen.dart';
import 'app_lock.dart';

/// Shoes: roz subah ek notification — "X size khatam" (kaunse article ke kaunse size mangwane hain).
/// Tap par Size Stock Report khulti hai.
///
/// * Subah [alertHour] baje ke baad din mein ek baar, sirf agar koi size khatam / kam ho.
/// * Foreground (app khulte waqt) aur Android WorkManager (backup_background.dart) dono [checkAndNotify] chalate hain.
/// * Sirf Android; koi bhi ghalti app ko nahi rokti.
/// * Isi plugin se OffsiteBackup ka reminder bhi dikhta hai (ek hi init / tap handler).
class DueAlertService {
  DueAlertService._();

  static const keyEnabled = 'due_alert_enabled'; // default: on
  static const keyLastDate = 'size_alert_last_date';
  static const alertHour = 9; // subah 9 baje ke baad
  static const _payload = 'shoe_sizes';
  static const _channelId = 'size_alerts';

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static FlutterLocalNotificationsPlugin get plugin => _plugin;
  static bool get supported => _supported;

  /// `onTap` sirf foreground isolate mein dena hai (screen kholne ke liye).
  static Future<void> init({bool withTap = false}) async {
    if (!_supported || _inited) return;
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: withTap ? (r) => _open(r.payload) : null,
    );
    _inited = true;
  }

  /// App band thi aur notification se khuli — pehle frame ke baad sahi screen kholo.
  static Future<void> handleLaunch() async {
    if (!_supported) return;
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d?.didNotificationLaunchApp == true) _open(d?.notificationResponse?.payload);
    } catch (_) {}
  }

  static void _open(String? payload) {
    if (payload == OffsiteBackup.payload) {
      WidgetsBinding.instance.addPostFrameCallback((_) => OffsiteBackup.shareLatest());
      return;
    }
    if (payload != _payload) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLock.navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const ShoeSizeReportScreen()));
    });
  }

  static String _dateKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Notification ka matn (pure — test ke liye). [articles] = jin mein koi size khatam / kam.
  static String bodyFor(List<ShoeArticle> articles) {
    final out = articles.fold(0, (a, x) => a + x.outOfStock.length);
    final low = articles.fold(0, (a, x) => a + x.low.length);
    final head = [if (out > 0) '$out size khatam', if (low > 0) '$low kam'].join(' • ');
    final names = articles.take(3).map((a) {
      final s = [...a.outOfStock, ...a.low].map((v) => v.size).toSet().toList()..sort(compareSizes);
      return '${a.title}: ${s.join(', ')}';
    }).join('\n');
    final more = articles.length > 3 ? '\n+${articles.length - 3} aur articles' : '';
    return '$head\n$names$more\nTap karke mangwane ki list dekhein.';
  }

  /// Din mein notification dikhao. true = dikhayi gayi.
  static Future<bool> checkAndNotify({DateTime? now, bool force = false}) async {
    if (!_supported) return false;
    try {
      final t = now ?? DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final today = _dateKey(t);
      if (!force) {
        if (prefs.getBool(keyEnabled) == false) return false;
        if (t.hour < alertHour) return false;
        if (prefs.getString(keyLastDate) == today) return false;
      }
      final need = (await ShoeRepository.instance.articles())
          .where((a) => a.outOfStock.isNotEmpty || a.low.isNotEmpty)
          .toList();
      if (need.isEmpty && !force) {
        await prefs.setString(keyLastDate, today);
        return false;
      }
      final body = bodyFor(need);
      await init();
      await _plugin.show(
        7301,
        'Sizes mangwane hain',
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Size alerts',
            channelDescription: 'Khatam / kam sizes ki roz yaad dihani',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
        payload: _payload,
      );
      await prefs.setString(keyLastDate, today);
      return true;
    } catch (_) {
      return false;
    }
  }
}
