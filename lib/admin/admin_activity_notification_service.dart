import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdminInAppNotification {
  final String title;
  final String body;
  final int initialTabIndex;

  const AdminInAppNotification({
    required this.title,
    required this.body,
    required this.initialTabIndex,
  });
}

class AdminActivityNotificationService {
  AdminActivityNotificationService._();
  static final AdminActivityNotificationService instance =
  AdminActivityNotificationService._();

  static const String _keyMasterNotif = 'admin_aktifkan_notifikasi';
  static const String _keyUserActivityNotif = 'admin_notifikasi_aktivitas_user';
  static const String _keyKnownUserIds = 'admin_known_user_ids';
  static const String _keyKnownScreeningIds = 'admin_known_screening_ids';
  static const String _keyKnownFeedbackIds = 'admin_known_feedback_ids';

  static const String _channelId = 'diora_admin_activity_channel';
  static const String _channelName = 'Aktivitas Pengguna Admin';
  static const String _channelDescription =
      'Notifikasi saat ada pendaftaran, skrining, atau kritik dan saran baru di Diora';

  final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();

  final StreamController<AdminInAppNotification> _inAppController =
  StreamController<AdminInAppNotification>.broadcast();

  Stream<AdminInAppNotification> get onInAppNotification =>
      _inAppController.stream;

  StreamSubscription<QuerySnapshot>? _usersSub;
  StreamSubscription<QuerySnapshot>? _screeningsSub;
  StreamSubscription<QuerySnapshot>? _feedbackSub;

  bool _isLocalNotifInitialized = false;
  bool _aktifkanNotifikasi = true;
  bool _notifikasiAktivitasUser = true;

  Set<String> _knownUserIds = {};
  Set<String> _knownScreeningIds = {};
  Set<String> _knownFeedbackIds = {};
  bool _hasLoadedKnownUsers = false;
  bool _hasLoadedKnownScreenings = false;
  bool _hasLoadedKnownFeedback = false;

  int _notificationIdCounter = 1000;

  bool get aktifkanNotifikasi => _aktifkanNotifikasi;
  bool get notifikasiAktivitasUser => _notifikasiAktivitasUser;

  Future<void> _initLocalNotifications() async {
    if (_isLocalNotifInitialized) return;

    const androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _localNotifications.initialize(initSettings);

    final androidPlugin =
    _localNotifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );
    await androidPlugin?.createNotificationChannel(channel);

    _isLocalNotifInitialized = true;
  }

  Future<void> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _aktifkanNotifikasi = prefs.getBool(_keyMasterNotif) ?? true;
    _notifikasiAktivitasUser = prefs.getBool(_keyUserActivityNotif) ?? true;

    final savedUsers = prefs.getStringList(_keyKnownUserIds);
    if (savedUsers != null) {
      _knownUserIds = savedUsers.toSet();
      _hasLoadedKnownUsers = true;
    }

    final savedScreenings = prefs.getStringList(_keyKnownScreeningIds);
    if (savedScreenings != null) {
      _knownScreeningIds = savedScreenings.toSet();
      _hasLoadedKnownScreenings = true;
    }

    final savedFeedback = prefs.getStringList(_keyKnownFeedbackIds);
    if (savedFeedback != null) {
      _knownFeedbackIds = savedFeedback.toSet();
      _hasLoadedKnownFeedback = true;
    }
  }

  Future<void> _saveKnownIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyKnownUserIds, _knownUserIds.toList());
    await prefs.setStringList(
        _keyKnownScreeningIds, _knownScreeningIds.toList());
    await prefs.setStringList(_keyKnownFeedbackIds, _knownFeedbackIds.toList());
  }

  Future<void> setPreferences({
    required bool aktifkanNotifikasi,
    required bool notifikasiAktivitasUser,
  }) async {
    _aktifkanNotifikasi = aktifkanNotifikasi;
    _notifikasiAktivitasUser = notifikasiAktivitasUser;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMasterNotif, aktifkanNotifikasi);
    await prefs.setBool(_keyUserActivityNotif, notifikasiAktivitasUser);
  }

  void attachContext(BuildContext context) {}

  Future<void> _saveNotificationToFirestore({
    required String type,
    required String sourceDocId,
    required String title,
    required String body,
    required int initialTabIndex,
  }) async {
    try {
      final docId = '${type}_$sourceDocId';
      final docRef =
      FirebaseFirestore.instance.collection('notifications').doc(docId);
      final existing = await docRef.get();
      if (existing.exists) return;

      await docRef.set({
        'targetRole': 'admin',
        'type': type,
        'sourceDocId': sourceDocId,
        'title': title,
        'body': body,
        'initialTabIndex': initialTabIndex,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Gagal menyimpan notifikasi ke Firestore: $e');
    }
  }

  Future<void> _notifyBoth({
    required String type,
    required String sourceDocId,
    required String title,
    required String body,
    required int initialTabIndex,
    bool saveToFirestore = true,
  }) async {
    if (saveToFirestore) {
      await _saveNotificationToFirestore(
        type: type,
        sourceDocId: sourceDocId,
        title: title,
        body: body,
        initialTabIndex: initialTabIndex,
      );
    }

    await _showSystemNotification(title: title, body: body);

    if (!_inAppController.isClosed) {
      _inAppController.add(
        AdminInAppNotification(
          title: title,
          body: body,
          initialTabIndex: initialTabIndex,
        ),
      );
    }
  }

  void startListening() async {
    await _initLocalNotifications();
    await loadPreferences();

    _usersSub ??= FirebaseFirestore.instance
        .collection('users')
        .snapshots()
        .listen((snapshot) async {
      if (!_hasLoadedKnownUsers) {
        _knownUserIds = snapshot.docs.map((d) => d.id).toSet();
        _hasLoadedKnownUsers = true;
        await _saveKnownIds();
        return;
      }

      bool hasNew = false;
      for (final doc in snapshot.docs) {
        if (_knownUserIds.contains(doc.id)) continue;

        _knownUserIds.add(doc.id);
        hasNew = true;

        if (!_aktifkanNotifikasi || !_notifikasiAktivitasUser) continue;

        final data = doc.data() as Map<String, dynamic>? ?? {};
        final role =
        (data['role'] ?? 'pengguna').toString().trim().toLowerCase();
        if (role == 'admin') continue;

        final nama = (data['nama'] ?? data['name'] ?? '').toString().trim();
        final email = (data['email'] ?? '').toString().trim();
        final displayUser = nama.isNotEmpty
            ? nama
            : (email.contains('@') ? email.split('@').first : 'Pengguna baru');

        await _notifyBoth(
          type: 'registration',
          sourceDocId: doc.id,
          title: 'Pendaftaran Baru',
          body: '$displayUser baru saja mendaftar di aplikasi Diora.',
          initialTabIndex: 0,
          saveToFirestore: true,
        );
      }

      if (hasNew) {
        await _saveKnownIds();
      }
    });

    _screeningsSub ??= FirebaseFirestore.instance
        .collection('screening_results')
        .snapshots()
        .listen((snapshot) async {
      if (!_hasLoadedKnownScreenings) {
        _knownScreeningIds = snapshot.docs.map((d) => d.id).toSet();
        _hasLoadedKnownScreenings = true;
        await _saveKnownIds();
        return;
      }

      bool hasNew = false;
      for (final doc in snapshot.docs) {
        if (_knownScreeningIds.contains(doc.id)) continue;

        _knownScreeningIds.add(doc.id);
        hasNew = true;

        if (!_aktifkanNotifikasi || !_notifikasiAktivitasUser) continue;

        final data = doc.data() as Map<String, dynamic>? ?? {};
        final nama = (data['nama'] ??
            data['userName'] ??
            data['patientName'] ??
            data['name'] ??
            '')
            .toString()
            .trim();
        final email =
        (data['email'] ?? data['userEmail'] ?? '').toString().trim();
        final displayUser = nama.isNotEmpty
            ? nama
            : (email.contains('@') ? email.split('@').first : 'Pengguna');

        final hasil =
        (data['hasilPrediksi'] ?? data['status'] ?? data['hasil'] ?? '')
            .toString()
            .trim();

        final statusText = hasil.isNotEmpty ? ' ($hasil)' : '';

        await _notifyBoth(
          type: 'screening',
          sourceDocId: doc.id,
          title: 'Skrining Diabetes Baru',
          body: '$displayUser telah menyelesaikan skrining$statusText.',
          initialTabIndex: 0,
          saveToFirestore: true,
        );
      }

      if (hasNew) {
        await _saveKnownIds();
      }
    });

    // Untuk feedback: Firestore `notifications` sudah ditulis langsung oleh KritikDanSaranPage,
    // sehingga di sini cukup memicu pop-up sistem agar tidak terjadi penulisan ganda.
    _feedbackSub ??= FirebaseFirestore.instance
        .collection('feedback')
        .snapshots()
        .listen((snapshot) async {
      if (!_hasLoadedKnownFeedback) {
        _knownFeedbackIds = snapshot.docs.map((d) => d.id).toSet();
        _hasLoadedKnownFeedback = true;
        await _saveKnownIds();
        return;
      }

      bool hasNew = false;
      for (final doc in snapshot.docs) {
        if (_knownFeedbackIds.contains(doc.id)) continue;

        _knownFeedbackIds.add(doc.id);
        hasNew = true;

        if (!_aktifkanNotifikasi || !_notifikasiAktivitasUser) continue;

        final data = doc.data() as Map<String, dynamic>? ?? {};
        final nama =
        (data['namaUser'] ?? data['nama'] ?? '').toString().trim();
        final email =
        (data['userEmail'] ?? data['email'] ?? '').toString().trim();
        final displayUser = nama.isNotEmpty
            ? nama
            : (email.contains('@') ? email.split('@').first : 'Pengguna');

        final kategori = (data['kategori'] ?? '').toString().trim();
        final pesan = (data['pesan'] ?? '').toString().trim();
        final shortPesan =
        pesan.length > 60 ? '${pesan.substring(0, 60)}...' : pesan;
        final kategoriText = kategori.isNotEmpty ? ' [$kategori]' : '';

        await _notifyBoth(
          type: 'feedback',
          sourceDocId: doc.id,
          title: 'Kritik & Saran Baru',
          body: shortPesan.isNotEmpty
              ? '$displayUser$kategoriText: "$shortPesan"'
              : '$displayUser mengirimkan kritik dan saran baru.',
          initialTabIndex: 1,
          saveToFirestore: false,
        );
      }

      if (hasNew) {
        await _saveKnownIds();
      }
    });
  }

  Future<void> _showSystemNotification({
    required String title,
    required String body,
  }) async {
    await _initLocalNotifications();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      ticker: 'Notifikasi Admin Diora',
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    _notificationIdCounter++;
    await _localNotifications.show(
      _notificationIdCounter,
      title,
      body,
      details,
    );
  }

  void dispose() {
    _usersSub?.cancel();
    _screeningsSub?.cancel();
    _feedbackSub?.cancel();
    _usersSub = null;
    _screeningsSub = null;
    _feedbackSub = null;
  }
}