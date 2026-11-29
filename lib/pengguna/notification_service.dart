import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notifikasi_page.dart';
import 'artikel_page.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String keyNotifEnabled = 'notif_aplikasi_enabled';
  static const String keyTipsArtikelEnabled = 'notif_tips_artikel_enabled';

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  StreamSubscription<QuerySnapshot>? _userNotifSubscription;
  final Set<String> _notifiedDocIds = {};
  bool _isFirstLoad = true;
  String? _pendingPayload;

  Future<void> initNotification() async {
    tz_data.initializeTimeZones();

    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {}

    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings =
    InitializationSettings(android: initializationSettingsAndroid);

    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationTap,
    );

    final androidImplementation =
    _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      await androidImplementation.requestNotificationsPermission();
    }

    final launchDetails =
    await _flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final String? initialPayload =
          launchDetails?.notificationResponse?.payload;
      if (initialPayload != null && initialPayload.isNotEmpty) {
        _pendingPayload = initialPayload;
        _flushPendingNavigation();
      }
    }
  }

  void _flushPendingNavigation() {
    final String? payload = _pendingPayload;
    if (payload == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = appNavigatorKey.currentState;
      if (navigator != null) {
        _pendingPayload = null;
        _navigateByPayload(payload);
      } else {
        Future.delayed(const Duration(milliseconds: 250), () {
          if (_pendingPayload != null) {
            _flushPendingNavigation();
          }
        });
      }
    });
  }

  Future<bool> isNotifAplikasiEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyNotifEnabled) ?? true;
  }

  Future<bool> isTipsArtikelEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyTipsArtikelEnabled) ?? true;
  }

  Future<void> saveNotifPreferences({
    required bool notifEnabled,
    required bool tipsArtikelEnabled,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyNotifEnabled, notifEnabled);
    await prefs.setBool(keyTipsArtikelEnabled, tipsArtikelEnabled);
  }

  bool _isArticleOrTipsNotification(String title, String body) {
    final combined = '${title.toLowerCase()} ${body.toLowerCase()}';
    return combined.contains('artikel') || combined.contains('tips');
  }

  void _navigateByPayload(String payload) {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) {
      _pendingPayload = payload;
      _flushPendingNavigation();
      return;
    }

    if (payload == 'artikel') {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => const ArtikelPage(showBackButton: true),
        ),
      );
      return;
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => const NotifikasiPage(),
      ),
    );
  }

  void _handleNotificationTap(NotificationResponse response) {
    final String payload = response.payload ?? 'notifikasi';
    _navigateByPayload(payload);
  }

  void startUserNotificationListener() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('NotificationService: user belum login, listener ditunda.');
      return;
    }

    _userNotifSubscription?.cancel();
    _notifiedDocIds.clear();
    _isFirstLoad = true;

    _userNotifSubscription = FirebaseFirestore.instance
        .collection('notifications')
        .where('user_id', isEqualTo: user.uid)
        .snapshots()
        .listen(
          (snapshot) async {
        if (_isFirstLoad) {
          for (final doc in snapshot.docs) {
            _notifiedDocIds.add(doc.id);
          }
          _isFirstLoad = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added ||
              change.type == DocumentChangeType.modified) {
            final doc = change.doc;
            if (_notifiedDocIds.contains(doc.id)) continue;

            final data = doc.data() as Map<String, dynamic>?;
            if (data == null) continue;

            final bool isRead = data['is_read'] == true;
            if (!isRead) {
              _notifiedDocIds.add(doc.id);
              final String title =
              (data['title'] ?? 'Pemberitahuan').toString();
              final String body = (data['body'] ?? '').toString();
              final bool isArticle =
              _isArticleOrTipsNotification(title, body);
              final String payload = isArticle ? 'artikel' : 'notifikasi';
              final int notifId = doc.id.hashCode.abs() % 2147483647;

              await showUserNotification(
                id: notifId,
                title: title,
                body: body,
                payload: payload,
                isArticleOrTips: isArticle,
              );
            }
          }
        }
      },
      onError: (err) {
        debugPrint('NotificationService error stream: $err');
      },
    );
  }

  void stopUserNotificationListener() {
    _userNotifSubscription?.cancel();
    _userNotifSubscription = null;
  }

  Future<void> showUserNotification({
    required int id,
    required String title,
    required String body,
    String payload = 'notifikasi',
    bool? isArticleOrTips,
  }) async {
    final bool mainEnabled = await isNotifAplikasiEnabled();
    if (!mainEnabled) {
      debugPrint('Notifikasi pop-up diblokir: Aktifkan Notifikasi OFF.');
      return;
    }

    final bool articleFlag =
        isArticleOrTips ?? _isArticleOrTipsNotification(title, body);
    if (articleFlag) {
      final bool tipsEnabled = await isTipsArtikelEnabled();
      if (!tipsEnabled) {
        debugPrint('Notifikasi pop-up diblokir: Tips & Artikel OFF.');
        return;
      }
    }

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'user_wa_alert_channel_v3',
      'Notifikasi Pengguna',
      channelDescription: 'Notifikasi pop-up dan suara masuk untuk pengguna',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      ticker: 'Notifikasi Baru',
    );

    const NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  Future<void> scheduleReminder({
    required int id,
    required String dokterNama,
    required DateTime waktuMulaiSesi,
  }) async {
    final bool mainEnabled = await isNotifAplikasiEnabled();
    if (!mainEnabled) return;

    final waktuPengingat = waktuMulaiSesi.subtract(const Duration(minutes: 5));

    if (waktuPengingat.isAfter(DateTime.now())) {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        'Pengingat Sesi Konsultasi 🩺',
        'Sesi konsultasi Anda dengan $dokterNama akan dimulai dalam 5 menit!',
        tz.TZDateTime.from(waktuPengingat, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'konsultasi_channel_v3',
            'Pengingat Konsultasi',
            channelDescription: 'Notifikasi pengingat sesi konsultasi dokter',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> cancelNotification(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id);
  }

  Future<void> showChatNotification({
    required int id,
    required String namaPasien,
    required String pesan,
    bool isScreeningSummary = false,
  }) async {
    final bool mainEnabled = await isNotifAplikasiEnabled();
    if (!mainEnabled) return;

    final String judul = isScreeningSummary
        ? '📥 Laporan Skrining Baru dari $namaPasien'
        : '💬 Pesan dari $namaPasien';

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'chat_dokter_channel_v3',
      'Chat Pasien',
      channelDescription: 'Notifikasi pesan masuk dari pasien secara real-time',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Pesan Baru',
      playSound: true,
      enableVibration: true,
    );

    const NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      id,
      judul,
      pesan,
      notificationDetails,
      payload: 'notifikasi',
    );
  }
}