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
  static const String _keyKnownRatingIds = 'admin_known_rating_ids';

  static const String _channelId = 'diora_admin_activity_channel';
  static const String _channelName = 'Aktivitas Pengguna Admin';
  static const String _channelDescription =
      'Notifikasi saat ada pendaftaran, skrining, rating, atau kritik dan saran baru di Diora';

  static const List<String> _ratingCollections = [
    'ratings',
    'rating',
    'ulasan',
    'app_ratings',
  ];

  final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();

  final StreamController<AdminInAppNotification> _inAppController =
  StreamController<AdminInAppNotification>.broadcast();

  Stream<AdminInAppNotification> get onInAppNotification =>
      _inAppController.stream;

  StreamSubscription<QuerySnapshot>? _usersSub;
  StreamSubscription<QuerySnapshot>? _screeningsSub;
  StreamSubscription<QuerySnapshot>? _feedbackSub;
  final List<StreamSubscription<QuerySnapshot>> _ratingSubs = [];

  bool _isLocalNotifInitialized = false;
  bool _aktifkanNotifikasi = true;
  bool _notifikasiAktivitasUser = true;

  Set<String> _knownUserIds = {};
  Set<String> _knownScreeningIds = {};
  Set<String> _knownFeedbackIds = {};
  Set<String> _knownRatingKeys = {};
  bool _hasLoadedKnownUsers = false;
  bool _hasLoadedKnownScreenings = false;
  bool _hasLoadedKnownFeedback = false;
  final Set<String> _initializedRatingCollections = {};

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

    final savedRatings = prefs.getStringList(_keyKnownRatingIds);
    if (savedRatings != null) {
      _knownRatingKeys = savedRatings.toSet();
    }
  }

  Future<void> _saveKnownIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyKnownUserIds, _knownUserIds.toList());
    await prefs.setStringList(
        _keyKnownScreeningIds, _knownScreeningIds.toList());
    await prefs.setStringList(_keyKnownFeedbackIds, _knownFeedbackIds.toList());
    await prefs.setStringList(_keyKnownRatingIds, _knownRatingKeys.toList());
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

  String _extractRatingText(Map<String, dynamic> data) {
    final raw = data['rating'] ??
        data['bintang'] ??
        data['stars'] ??
        data['star'] ??
        data['starRating'] ??
        data['nilaiRating'] ??
        data['nilai'] ??
        data['skor'];
    if (raw == null) return '';
    final str = raw.toString().trim();
    if (str.isEmpty || str == '0' || str == '0.0') return '';
    return str.toLowerCase().contains('bintang') ? str : '$str bintang';
  }

  Future<void> _saveNotificationToFirestore({
    required String type,
    required String sourceDocId,
    required String title,
    required String body,
    required int initialTabIndex,
    String? ratingText,
    dynamic createdAt,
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
        if (ratingText != null && ratingText.isNotEmpty) 'rating': ratingText,
        'initialTabIndex': initialTabIndex,
        'isRead': false,
        'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Gagal menyimpan notifikasi ke Firestore: $e');
    }
  }

  Future<void> _dispatchActivityEvent({
    required String type,
    required String sourceDocId,
    required String title,
    required String body,
    required int initialTabIndex,
    String? ratingText,
    dynamic createdAt,
    bool saveToFirestore = true,
  }) async {
    if (!_notifikasiAktivitasUser) return;

    if (saveToFirestore) {
      await _saveNotificationToFirestore(
        type: type,
        sourceDocId: sourceDocId,
        title: title,
        body: body,
        initialTabIndex: initialTabIndex,
        ratingText: ratingText,
        createdAt: createdAt,
      );
    }

    if (!_inAppController.isClosed) {
      _inAppController.add(
        AdminInAppNotification(
          title: title,
          body: body,
          initialTabIndex: initialTabIndex,
        ),
      );
    }

    if (_aktifkanNotifikasi) {
      await _showSystemNotification(title: title, body: body);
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

        final data = doc.data() as Map<String, dynamic>? ?? {};
        final role =
        (data['role'] ?? 'pengguna').toString().trim().toLowerCase();
        if (role == 'admin') continue;

        final nama = (data['nama'] ?? data['name'] ?? '').toString().trim();
        final email = (data['email'] ?? '').toString().trim();
        final displayUser = nama.isNotEmpty
            ? nama
            : (email.contains('@') ? email.split('@').first : 'Pengguna baru');

        await _dispatchActivityEvent(
          type: 'registration',
          sourceDocId: doc.id,
          title: 'Pendaftaran Baru',
          body: '$displayUser baru saja mendaftar di aplikasi Diora.',
          initialTabIndex: 0,
          createdAt: data['createdAt'],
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

        await _dispatchActivityEvent(
          type: 'screening',
          sourceDocId: doc.id,
          title: 'Skrining Diabetes Baru',
          body: '$displayUser telah menyelesaikan skrining$statusText.',
          initialTabIndex: 0,
          createdAt: data['createdAt'],
          saveToFirestore: true,
        );
      }

      if (hasNew) {
        await _saveKnownIds();
      }
    });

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
        final ratingText = _extractRatingText(data);
        final shortPesan =
        pesan.length > 60 ? '${pesan.substring(0, 60)}...' : pesan;

        final parts = <String>[
          if (kategori.isNotEmpty) '[$kategori]',
          if (ratingText.isNotEmpty) 'Rating: $ratingText',
        ];
        final metaText = parts.isNotEmpty ? ' (${parts.join(' · ')})' : '';

        await _dispatchActivityEvent(
          type: 'feedback',
          sourceDocId: doc.id,
          title: ratingText.isNotEmpty && pesan.isEmpty
              ? 'Rating Bintang Baru'
              : 'Kritik & Saran Baru',
          body: shortPesan.isNotEmpty
              ? '$displayUser$metaText: "$shortPesan"'
              : '$displayUser memberikan ${ratingText.isNotEmpty ? ratingText : 'kritik & saran baru'}.',
          initialTabIndex: 1,
          ratingText: ratingText,
          createdAt: data['createdAt'],
          saveToFirestore: true,
        );
      }

      if (hasNew) {
        await _saveKnownIds();
      }
    });

    if (_ratingSubs.isEmpty) {
      for (final colName in _ratingCollections) {
        final sub = FirebaseFirestore.instance
            .collection(colName)
            .snapshots()
            .listen((snapshot) async {
          if (!_initializedRatingCollections.contains(colName)) {
            for (final d in snapshot.docs) {
              _knownRatingKeys.add('${colName}_${d.id}');
            }
            _initializedRatingCollections.add(colName);
            await _saveKnownIds();
            return;
          }

          bool hasNew = false;
          for (final doc in snapshot.docs) {
            final key = '${colName}_${doc.id}';
            if (_knownRatingKeys.contains(key)) continue;

            _knownRatingKeys.add(key);
            hasNew = true;

            final data = doc.data() as Map<String, dynamic>? ?? {};
            final nama = (data['namaUser'] ??
                data['nama'] ??
                data['userName'] ??
                data['name'] ??
                '')
                .toString()
                .trim();
            final email =
            (data['userEmail'] ?? data['email'] ?? '').toString().trim();
            final displayUser = nama.isNotEmpty
                ? nama
                : (email.contains('@')
                ? email.split('@').first
                : 'Pengguna');

            final ratingText = _extractRatingText(data);
            final pesan = (data['ulasan'] ??
                data['komentar'] ??
                data['pesan'] ??
                data['review'] ??
                '')
                .toString()
                .trim();

            await _dispatchActivityEvent(
              type: 'rating',
              sourceDocId: '${colName}_${doc.id}',
              title: 'Rating Bintang Baru',
              body: pesan.isNotEmpty
                  ? '$displayUser (${ratingText.isNotEmpty ? ratingText : 'Rating'}): "$pesan"'
                  : '$displayUser memberikan ${ratingText.isNotEmpty ? ratingText : 'rating baru'}.',
              initialTabIndex: 1,
              ratingText: ratingText,
              createdAt: data['createdAt'],
              saveToFirestore: true,
            );
          }

          if (hasNew) {
            await _saveKnownIds();
          }
        });
        _ratingSubs.add(sub);
      }
    }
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
    for (final sub in _ratingSubs) {
      sub.cancel();
    }
    _ratingSubs.clear();
    _usersSub = null;
    _screeningsSub = null;
    _feedbackSub = null;
  }
}