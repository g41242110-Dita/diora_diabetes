import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'dokter_curved_nav_bar.dart';
import 'dokter_skrining_page.dart';
import 'dokter_konsultasi_page.dart';
import 'dokter_lokasi_page.dart';
import 'dokter_profil_page.dart';
import 'dokter_room_chat_page.dart';
import 'dokter_jadwal_praktik_page.dart';
import 'dokter_notifikasi_page.dart';
import '../widgets/universal_avatar_helper.dart';

typedef BerandaMap = Map<String, dynamic>;

class DokterBerandaPage extends StatefulWidget {
  final String? doctorId;

  const DokterBerandaPage({super.key, this.doctorId});

  @override
  State<DokterBerandaPage> createState() => DokterBerandaPageState();
}

class DokterBerandaPageState extends State<DokterBerandaPage> {
  int currentIndex = 0;
  bool hasUnreadNotif = false;
  bool _isInitialBookingLoad = true;
  bool _isInitialChatLoad = true;
  bool _isInitialShiftNotifLoad = true;

  final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _dioraAlertChannel =
  AndroidNotificationChannel(
    'diora_dokter_alerts_v1',
    'Notifikasi Pasien & Chat Dokter',
    description: 'Pemberitahuan booking konsultasi, pesan pasien, dan shift',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    showBadge: true,
  );

  String get _activeDoctorId =>
      (widget.doctorId != null && widget.doctorId!.trim().isNotEmpty)
          ? widget.doctorId!.trim()
          : '';

  @override
  void initState() {
    super.initState();
    _initLocalNotification();
    if (_activeDoctorId.isNotEmpty) {
      _dengarkanBookingMasuk();
      _dengarkanPesanChatMasuk();
      _dengarkanNotifikasiShift();
    }
  }

  Future<void> _initLocalNotification() async {
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {}

    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings =
    InitializationSettings(android: initializationSettingsAndroid);

    await _localNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationTap,
      onDidReceiveBackgroundNotificationResponse: _handleBackgroundNotificationTap,
    );

    final androidImplementation =
    _localNotificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(_dioraAlertChannel);
      await androidImplementation.requestNotificationsPermission();
    }

    final NotificationAppLaunchDetails? launchDetails =
    await _localNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchDetails?.notificationResponse != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleNotificationTap(launchDetails!.notificationResponse!);
      });
    }
  }

  @pragma('vm:entry-point')
  static void _handleBackgroundNotificationTap(
      NotificationResponse response) {}

  void _handleNotificationTap(NotificationResponse response) {
    if (!mounted || _activeDoctorId.isEmpty) return;

    if (hasUnreadNotif) {
      setState(() => hasUnreadNotif = false);
    }

    final String rawPayload = (response.payload ?? '').trim();
    if (rawPayload.isEmpty) {
      _bukaHalamanNotifikasi(context);
      return;
    }

    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        final String type = (decoded['type'] ?? '').toString();
        if (type == 'chat') {
          final String roomId = (decoded['roomId'] ?? '').toString();
          final String namaPasien =
          (decoded['namaPasien'] ?? 'Pasien').toString();
          final String jamSesi =
          (decoded['jamSesi'] ?? '07.00 - 07.20').toString();
          final String? tanggalBooking =
          (decoded['tanggalBooking'] ?? '').toString().trim().isEmpty
              ? null
              : (decoded['tanggalBooking'] ?? '').toString().trim();

          if (roomId.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DokterRoomChatPage(
                  roomId: roomId,
                  doctorId: _activeDoctorId,
                  namaPasien: namaPasien,
                  genderAge: 'Pasien Terdaftar',
                  jamSesi: jamSesi,
                  tanggalBooking: tanggalBooking,
                ),
              ),
            );
            return;
          }
        } else if (type == 'screening') {
          setState(() => currentIndex = 1);
          return;
        } else if (type == 'booking') {
          setState(() => currentIndex = 2);
          return;
        }
      }
    } catch (_) {}

    _bukaHalamanNotifikasi(context);
  }

  Future<void> _showHeadsUpNotification({
    required String judul,
    required String pesan,
    String? payload,
  }) async {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      _dioraAlertChannel.id,
      _dioraAlertChannel.name,
      channelDescription: _dioraAlertChannel.description,
      importance: Importance.max,
      priority: Priority.high,
      ticker: judul,
      playSound: true,
      enableVibration: true,
      visibility: NotificationVisibility.public,
    );

    final NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await _localNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      judul,
      pesan,
      notificationDetails,
      payload: payload,
    );
  }

  bool _isPesanMasukUntukDokter(DocumentSnapshot doc) {
    final String docId = _activeDoctorId.trim();
    if (docId.isEmpty) return false;

    final data = doc.data() as BerandaMap? ?? {};

    final String senderId =
    (data['senderId'] ?? data['sender_id'] ?? '').toString().trim();
    final String senderRole =
    (data['senderRole'] ?? data['role'] ?? '').toString().toLowerCase();
    if (senderId == docId || senderRole == 'dokter' || senderRole == 'doctor') {
      return false;
    }

    final String fieldDocId = (data['doctor_id'] ??
        data['doctorId'] ??
        data['recipientId'] ??
        data['targetDoctorId'] ??
        '')
        .toString()
        .trim();
    if (fieldDocId.isNotEmpty) {
      return fieldDocId == docId;
    }

    final String roomPath = doc.reference.parent.parent?.id ?? '';
    if (roomPath.isNotEmpty) {
      final parts = roomPath.split('_');
      return parts.contains(docId);
    }

    return false;
  }

  void _dengarkanBookingMasuk() {
    FirebaseFirestore.instance
        .collection('consultation_bookings')
        .where('doctor_id', isEqualTo: _activeDoctorId)
        .snapshots()
        .listen((snapshot) {
      if (_isInitialBookingLoad) {
        _isInitialBookingLoad = false;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data() as BerandaMap? ?? {};
          final namaPasien = (data['user_id'] ??
              data['bookedByUserId'] ??
              data['patient_name'] ??
              'Pasien')
              .toString();
          final jamSesi =
          (data['booking_time'] ?? data['jam_sesi'] ?? '').toString();
          final tanggal =
          (data['booking_date'] ?? data['tanggal'] ?? '').toString();

          if (!mounted) return;
          setState(() => hasUnreadNotif = true);

          final detailWaktu = [
            if (tanggal.isNotEmpty) tanggal,
            if (jamSesi.isNotEmpty) '$jamSesi WIB',
          ].join(' • ');

          _showHeadsUpNotification(
            judul: 'Booking Konsultasi Baru',
            pesan: detailWaktu.isNotEmpty
                ? '$namaPasien menjadwalkan konsultasi ($detailWaktu).'
                : '$namaPasien menjadwalkan konsultasi baru.',
            payload: jsonEncode({
              'type': 'booking',
              'namaPasien': namaPasien,
              'jamSesi': jamSesi,
              'tanggalBooking': tanggal,
            }),
          );
        }
      }
    });
  }

  void _dengarkanPesanChatMasuk() {
    FirebaseFirestore.instance
        .collectionGroup('messages')
        .snapshots()
        .listen((snapshot) {
      if (_isInitialChatLoad) {
        _isInitialChatLoad = false;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          if (!_isPesanMasukUntukDokter(change.doc)) continue;

          final data = change.doc.data() as BerandaMap? ?? {};
          final String pesanTeks =
          (data['text'] ?? data['message'] ?? 'Mengirim pesan baru...')
              .toString();
          final bool isSummary = data['isScreeningSummary'] == true;
          final String roomId = change.doc.reference.parent.parent?.id ?? '';
          final String namaPasien = (data['namaPasien'] ??
              data['patientName'] ??
              data['senderId'] ??
              data['sender_id'] ??
              (roomId.contains('_') ? roomId.split('_').first : 'Pasien'))
              .toString();
          final String jamSesi =
          (data['booking_time'] ?? data['jam_sesi'] ?? 'Sesi Aktif')
              .toString();
          final String tanggalBooking =
          (data['booking_date'] ?? data['tanggal'] ?? '').toString();

          if (!mounted) return;
          setState(() => hasUnreadNotif = true);

          _showHeadsUpNotification(
            judul: isSummary
                ? 'Laporan Skrining PDF dari Pasien'
                : 'Pesan Baru dari Pasien',
            pesan: pesanTeks,
            payload: jsonEncode({
              'type': 'chat',
              'roomId': roomId,
              'namaPasien': namaPasien,
              'jamSesi': jamSesi,
              'tanggalBooking': tanggalBooking,
            }),
          );
        }
      }
    });
  }

  void _dengarkanNotifikasiShift() {
    FirebaseFirestore.instance
        .collection('notifications')
        .where('recipient_id', isEqualTo: _activeDoctorId)
        .snapshots()
        .listen((snapshot) {
      final bool adaYangBelumDibaca = snapshot.docs.any((doc) {
        final data = doc.data() as BerandaMap?;
        return data?['is_read'] == false;
      });

      if (adaYangBelumDibaca && mounted && !hasUnreadNotif) {
        setState(() => hasUnreadNotif = true);
      }

      if (_isInitialShiftNotifLoad) {
        _isInitialShiftNotifLoad = false;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data() as BerandaMap?;
          if (data == null) continue;
          final String judul =
          (data['title'] ?? 'Pemberitahuan Shift').toString();
          final String pesan =
          (data['message'] ?? 'Jadwal shift Anda telah digantikan.')
              .toString();

          if (!mounted) return;
          setState(() => hasUnreadNotif = true);

          _showHeadsUpNotification(
            judul: judul,
            pesan: pesan,
            payload: jsonEncode({'type': 'shift'}),
          );
        }
      }
    });
  }

  void _bukaHalamanNotifikasi(BuildContext context) {
    if (hasUnreadNotif) {
      setState(() => hasUnreadNotif = false);
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DokterNotifikasiPage(
          doctorId: _activeDoctorId,
          onNavigateToTab: (index) {
            setState(() {
              currentIndex = index;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_activeDoctorId.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 48,
                  color: Colors.amber,
                ),
                SizedBox(height: 12),
                Text(
                  'ID Dokter belum terhubung pada akun ini. '
                      'Pastikan field doctorId sudah diisi di Firestore users.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final List<Widget> pages = [
      _DokterDashboardContentView(
        doctorId: _activeDoctorId,
        hasUnreadNotif: hasUnreadNotif,
        onNotificationTap: () => _bukaHalamanNotifikasi(context),
      ),
      DokterSkriningPage(
        doctorId: _activeDoctorId,
        onBackToHome: () => setState(() => currentIndex = 0),
      ),
      DokterKonsultasiPage(
        doctorId: _activeDoctorId,
        onBackToHome: () => setState(() => currentIndex = 0),
      ),
      DokterLokasiPage(
        doctorId: _activeDoctorId,
        onBackToHome: () => setState(() => currentIndex = 0),
      ),
      DokterProfilPage(doctorId: _activeDoctorId),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;

        final bool? keluar = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text(
              'Keluar Aplikasi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
            content: const Text(
              'Apakah Anda yakin ingin keluar dari aplikasi Diora?',
              style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(
                  'Tidak',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text(
                  'Ya, Keluar',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );

        if (keluar == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        body: IndexedStack(
          index: currentIndex,
          children: pages,
        ),
        bottomNavigationBar: DokterCurvedNavBar(
          selectedIndex: currentIndex,
          onItemTapped: (index) {
            setState(() {
              currentIndex = index;
            });
          },
        ),
      ),
    );
  }
}

class _DokterDashboardContentView extends StatelessWidget {
  final String doctorId;
  final bool hasUnreadNotif;
  final VoidCallback onNotificationTap;

  const _DokterDashboardContentView({
    required this.doctorId,
    required this.hasUnreadNotif,
    required this.onNotificationTap,
  });

  Widget _buildAntreanPasienAvatar(String namaPasien) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, userSnap) {
        String? pasienPhoto;
        final String targetNama = namaPasien.trim().toLowerCase();

        if (userSnap.hasData && targetNama.isNotEmpty) {
          for (final doc in userSnap.data!.docs) {
            final map = doc.data() as BerandaMap? ?? {};
            final String dbNama =
            (map['nama'] ?? map['name'] ?? map['fullName'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
            if (dbNama == targetNama || dbNama.contains(targetNama)) {
              final candidate = extractRawPhotoData(map);
              if (candidate != null &&
                  (candidate.startsWith('http://') ||
                      candidate.startsWith('https://') ||
                      decodeBase64PhotoSafe(candidate) != null)) {
                pasienPhoto = candidate;
                break;
              }
            }
          }
        }

        return buildUniversalCircleAvatar(
          rawPhoto: pasienPhoto,
          fallbackLabel: namaPasien,
          radius: 22,
          backgroundColor: const Color(0xFFEEF2FF),
          accentColor: const Color(0xFF6366F1),
        );
      },
    );
  }

  bool _isDokumenPdfSkriningData(BerandaMap msgData) {
    final bool isSummary = msgData['isScreeningSummary'] == true;
    final String messageType =
    (msgData['message_type'] ?? '').toString().toLowerCase();
    final String type = (msgData['type'] ?? '').toString().toLowerCase();
    final String fileType =
    (msgData['fileType'] ?? '').toString().toLowerCase();
    final String text =
    (msgData['text'] ?? msgData['message'] ?? '').toString().toLowerCase();
    final String fileName = (msgData['fileName'] ??
        msgData['namaFile'] ??
        msgData['pdfName'] ??
        '')
        .toString()
        .toLowerCase();
    final String fileUrl = (msgData['fileUrl'] ??
        msgData['pdfUrl'] ??
        msgData['attachmentUrl'] ??
        '')
        .toString()
        .toLowerCase();

    return isSummary ||
        messageType == 'screening_attachment' ||
        messageType == 'pdf' ||
        type == 'pdf' ||
        fileType == 'pdf' ||
        fileName.endsWith('.pdf') ||
        fileUrl.endsWith('.pdf') ||
        text.contains('.pdf') ||
        text.contains('hasil skrining') ||
        text.contains('screening');
  }

  bool _isDokumenHariIni(
      DocumentSnapshot doc,
      BerandaMap msgData,
      String tanggalHariIniIso,
      ) {
    final String explicitDate = (msgData['booking_date'] ??
        msgData['tanggal'] ??
        msgData['date'] ??
        '')
        .toString()
        .trim();
    if (explicitDate.isNotEmpty) {
      return explicitDate.startsWith(tanggalHariIniIso);
    }

    final String roomPath = doc.reference.parent.parent?.id ?? '';
    if (roomPath.isNotEmpty) {
      final dateMatch = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(roomPath);
      if (dateMatch != null) {
        return dateMatch.group(0) == tanggalHariIniIso;
      }
    }

    final dynamic rawTs =
        msgData['timestamp'] ?? msgData['created_at'] ?? msgData['createdAt'];
    if (rawTs is Timestamp) {
      return _formatDateIso(rawTs.toDate()) == tanggalHariIniIso;
    }

    return true;
  }

  bool _isPesanMilikDokter(DocumentSnapshot doc) {
    final String docId = doctorId.trim();
    if (docId.isEmpty) return false;

    final data = doc.data() as BerandaMap? ?? {};
    final String fieldDoctorId =
    (data['doctor_id'] ?? data['doctorId'] ?? '').toString().trim();
    if (fieldDoctorId.isNotEmpty) {
      return fieldDoctorId == docId;
    }

    final String roomPath = doc.reference.parent.parent?.id ?? '';
    if (roomPath.isEmpty || !roomPath.contains('_')) return true;
    return roomPath.split('_').contains(docId);
  }

  String _namaHari(int weekday) {
    const hariMap = {
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };
    return hariMap[weekday] ?? 'Senin';
  }

  String _formatDateIso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatTanggalIndonesia(DateTime date) {
    const bulanList = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${_namaHari(date.weekday)}, ${date.day} ${bulanList[date.month]} ${date.year}';
  }

  /// Mengecek shift yang sedang berlangsung saat ini, termasuk shift malam
  /// dari kemarin (misal Sabtu 23.00 - Minggu 07.00) saat pukul 00.00 - 06.59.
  BerandaMap? _getOngoingNightOrTodayShift(BerandaMap jadwalShift) {
    final now = DateTime.now();
    final int jamSekarang = now.hour;

    // 1. Cek shift malam kemarin yang masih berjalan lewat tengah malam
    if (jamSekarang < 7) {
      final kemarin = now.subtract(const Duration(days: 1));
      final String hariKemarin = _namaHari(kemarin.weekday);
      final shiftKemarin = jadwalShift[hariKemarin] as BerandaMap?;
      if (shiftKemarin != null && (shiftKemarin['isActive'] == true)) {
        final int mulai = (shiftKemarin['jamMulai'] as num?)?.toInt() ?? 0;
        final int selesai = (shiftKemarin['jamSelesai'] as num?)?.toInt() ?? 0;
        if (mulai > selesai && jamSekarang < selesai) {
          return shiftKemarin;
        }
      }
    }

    // 2. Cek shift hari ini yang aktif
    final String hariIni = _namaHari(now.weekday);
    final shiftHariIni = jadwalShift[hariIni] as BerandaMap?;
    if (shiftHariIni != null && (shiftHariIni['isActive'] == true)) {
      return shiftHariIni;
    }

    return null;
  }

  bool _cekSedangPraktik(BerandaMap jadwalShift) {
    final now = DateTime.now();
    final int jamSekarang = now.hour;

    if (jamSekarang < 7) {
      final kemarin = now.subtract(const Duration(days: 1));
      final String hariKemarin = _namaHari(kemarin.weekday);
      final shiftKemarin = jadwalShift[hariKemarin] as BerandaMap?;
      if (shiftKemarin != null && (shiftKemarin['isActive'] == true)) {
        final int mulai = (shiftKemarin['jamMulai'] as num?)?.toInt() ?? 0;
        final int selesai = (shiftKemarin['jamSelesai'] as num?)?.toInt() ?? 0;
        if (mulai > selesai && jamSekarang < selesai) return true;
      }
    }

    final String hariIni = _namaHari(now.weekday);
    final shiftHariIni = jadwalShift[hariIni] as BerandaMap?;
    if (shiftHariIni != null && (shiftHariIni['isActive'] == true)) {
      final int mulai = (shiftHariIni['jamMulai'] as num?)?.toInt() ?? 7;
      final int selesai = (shiftHariIni['jamSelesai'] as num?)?.toInt() ?? 15;
      if (mulai < selesai) {
        if (jamSekarang >= mulai && jamSekarang < selesai) return true;
      } else {
        if (jamSekarang >= mulai || jamSekarang < selesai) return true;
      }
    }

    return false;
  }

  String _getKodeJamShiftHariIni(BerandaMap jadwalShift) {
    final activeShift = _getOngoingNightOrTodayShift(jadwalShift);
    if (activeShift != null) {
      final int mulai = (activeShift['jamMulai'] as num?)?.toInt() ?? 7;
      final int selesai = (activeShift['jamSelesai'] as num?)?.toInt() ?? 15;
      return '${mulai.toString().padLeft(2, '0')}-${selesai.toString().padLeft(2, '0')}';
    }
    return 'OFF';
  }

  String _getSubtitelShiftHariIni(BerandaMap jadwalShift) {
    final activeShift = _getOngoingNightOrTodayShift(jadwalShift);
    if (activeShift != null) {
      return '${activeShift['namaShift'] ?? 'Shift Aktif'} • WIB';
    }
    return 'Hari Ini Tidak Praktik';
  }

  @override
  Widget build(BuildContext context) {
    final DateTime sekarang = DateTime.now();
    final String tanggalHariIniIso = _formatDateIso(sekarang);
    final String tanggalKemarinIso =
    _formatDateIso(sekarang.subtract(const Duration(days: 1)));
    final String tanggalLengkap = _formatTanggalIndonesia(sekarang);

    // Jika sedang shift malam dini hari (00.00 - 06.59), tanggal booking shift
    // tercatat di tanggal hari mulainya (kemarin).
    final List<String> activeBookingDates = sekarang.hour < 7
        ? [tanggalHariIniIso, tanggalKemarinIso]
        : [tanggalHariIniIso];

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .snapshots(),
      builder: (context, doctorSnapshot) {
        String namaDokter = 'dr. Spesialis';
        String spesialisasi = 'Dokter Spesialis Penyakit Dalam';
        bool sedangPraktik = false;
        BerandaMap jadwalShift = {};
        String? doctorRawPhoto;

        if (doctorSnapshot.hasData && doctorSnapshot.data!.exists) {
          final docData = doctorSnapshot.data!.data() as BerandaMap;
          namaDokter = docData['nama'] ?? namaDokter;
          spesialisasi = docData['spesialis'] ?? spesialisasi;
          jadwalShift = (docData['jadwal_shift'] as BerandaMap?) ?? {};
          sedangPraktik = _cekSedangPraktik(jadwalShift);
          doctorRawPhoto = extractRawPhotoData(docData);
        }

        final String kodeJamShift = _getKodeJamShiftHariIni(jadwalShift);
        final String subtitelShift = _getSubtitelShiftHariIni(jadwalShift);

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('consultation_bookings')
              .where('doctor_id', isEqualTo: doctorId)
              .where('booking_date', whereIn: activeBookingDates)
              .snapshots(),
          builder: (context, bookingSnapshot) {
            final bookingDocs = bookingSnapshot.data?.docs ?? [];
            final int totalKonsulHariIni = bookingDocs.length;

            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collectionGroup('messages')
                  .snapshots(),
              builder: (context, messageSnapshot) {
                int totalPdfSkriningHariIni = 0;

                if (messageSnapshot.hasData) {
                  for (final doc in messageSnapshot.data!.docs) {
                    if (!_isPesanMilikDokter(doc)) continue;
                    final msgData = doc.data() as BerandaMap;
                    if (_isDokumenPdfSkriningData(msgData) &&
                        (_isDokumenHariIni(doc, msgData, tanggalHariIniIso) ||
                            (sekarang.hour < 7 &&
                                _isDokumenHariIni(
                                    doc, msgData, tanggalKemarinIso)))) {
                      totalPdfSkriningHariIni++;
                    }
                  }
                }

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(
                            top: 50.0, left: 20.0, right: 20.0, bottom: 32.0),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF4338CA),
                              Color(0xFF6366F1),
                              Color(0xFF818CF8),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(32),
                            bottomRight: Radius.circular(32),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.1),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                      child: buildUniversalCircleAvatar(
                                        rawPhoto: doctorRawPhoto,
                                        fallbackLabel: namaDokter,
                                        radius: 22,
                                        backgroundColor:
                                        const Color(0xFFEEF2FF),
                                        accentColor: const Color(0xFF6366F1),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Selamat Datang,',
                                          style: TextStyle(
                                            color: Color(0xFFE0E7FF),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        SizedBox(
                                          width: MediaQuery.of(context)
                                              .size
                                              .width *
                                              0.55,
                                          child: Text(
                                            namaDokter,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: IconButton(
                                        onPressed: onNotificationTap,
                                        constraints: const BoxConstraints(),
                                        padding: const EdgeInsets.all(8),
                                        icon: const Icon(
                                          Icons.notifications_active_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    if (hasUnreadNotif)
                                      Positioned(
                                        top: 5,
                                        right: 5,
                                        child: Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEF4444),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color:
                                      Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.verified_rounded,
                                            color: Colors.amberAccent,
                                            size: 13),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            spesialisasi,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: sedangPraktik
                                        ? const Color(0xFF059669)
                                        : const Color(0xFF475569),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        sedangPraktik
                                            ? Icons.access_time_rounded
                                            : Icons.bedtime_rounded,
                                        color: Colors.white,
                                        size: 12,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        sedangPraktik
                                            ? 'Siap Praktik'
                                            : 'Di Luar Jam Shift',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6366F1)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(Icons.event_note_rounded,
                                    color: Color(0xFF818CF8), size: 26),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Ringkasan Praktik',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                            BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            tanggalLengkap,
                                            style: const TextStyle(
                                              color: Color(0xFFC7D2FE),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      totalKonsulHariIni > 0
                                          ? 'Terdapat $totalKonsulHariIni jadwal konsultasi pasien aktif dan $totalPdfSkriningHariIni laporan PDF masuk.'
                                          : 'Belum ada jadwal pasien masuk hari ini. Terdapat $totalPdfSkriningHariIni laporan PDF skrining hari ini.',
                                      style: const TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Menu Utama & Layanan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 10),
                            GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 1.32,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    final berandaState =
                                    context.findAncestorStateOfType<
                                        DokterBerandaPageState>();
                                    if (berandaState != null) {
                                      berandaState.setState(() {
                                        berandaState.currentIndex = 2;
                                      });
                                    }
                                  },
                                  child: _buildMetricCard(
                                    icon: Icons.chat_bubble_rounded,
                                    primaryColor: const Color(0xFF6366F1),
                                    bgCardColor: const Color(0xFFEEF2FF),
                                    metricValue: '$totalKonsulHariIni',
                                    title: 'Konsultasi Aktif',
                                    subtitle: totalKonsulHariIni > 0
                                        ? '$totalKonsulHariIni Pasien Aktif'
                                        : 'Belum Ada Antrean',
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    final berandaState =
                                    context.findAncestorStateOfType<
                                        DokterBerandaPageState>();
                                    if (berandaState != null) {
                                      berandaState.setState(() {
                                        berandaState.currentIndex = 1;
                                      });
                                    }
                                  },
                                  child: _buildMetricCard(
                                    icon: Icons.picture_as_pdf_rounded,
                                    primaryColor: const Color(0xFF8B5CF6),
                                    bgCardColor: const Color(0xFFF3E8FF),
                                    metricValue: '$totalPdfSkriningHariIni',
                                    title: 'Verifikasi Medis',
                                    subtitle: totalPdfSkriningHariIni > 0
                                        ? '$totalPdfSkriningHariIni PDF Hari Ini'
                                        : 'Belum Ada PDF Hari Ini',
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    final berandaState =
                                    context.findAncestorStateOfType<
                                        DokterBerandaPageState>();
                                    if (berandaState != null) {
                                      berandaState.setState(() {
                                        berandaState.currentIndex = 3;
                                      });
                                    }
                                  },
                                  child: _buildMetricCard(
                                    icon: Icons.local_hospital_rounded,
                                    primaryColor: const Color(0xFF0EA5E9),
                                    bgCardColor: const Color(0xFFE0F2FE),
                                    metricValue: '3',
                                    title: 'Fasyankes',
                                    subtitle: '3 Fasyankes Mitra',
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            DokterJadwalPraktikPage(
                                                doctorId: doctorId),
                                      ),
                                    );
                                  },
                                  child: _buildMetricCard(
                                    icon: Icons.calendar_month_rounded,
                                    primaryColor: const Color(0xFFEC4899),
                                    bgCardColor: const Color(0xFFFCE7F3),
                                    metricValue: kodeJamShift,
                                    title: 'Jadwal Praktik',
                                    subtitle: subtitelShift,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Antrean Pasien (${sekarang.day}/${sekarang.month}/${sekarang.year})',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const Text(
                              'Live Cloud',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF6366F1),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (bookingDocs.isEmpty)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.event_busy_rounded,
                                  size: 36, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              const Text(
                                'Belum ada pasien yang booking konsultasi hari ini.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF64748B),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: bookingDocs.length,
                          itemBuilder: (context, index) {
                            final data =
                            bookingDocs[index].data() as BerandaMap;
                            final namaPasien = (data['user_id'] ??
                                data['bookedByUserId'] ??
                                'Pasien')
                                .toString();
                            final jamSesi =
                            (data['booking_time'] ?? '07.00 - 07.20')
                                .toString();
                            final tanggal =
                            (data['booking_date'] ?? tanggalHariIniIso)
                                .toString();

                            return InkWell(
                              onTap: () {
                                final String roomId =
                                    '${namaPasien.trim()}_${doctorId}_${tanggal}_${jamSesi.replaceAll(' ', '')}';
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => DokterRoomChatPage(
                                      roomId: roomId,
                                      doctorId: doctorId,
                                      namaPasien: namaPasien.trim(),
                                      genderAge: 'Pasien Terdaftar',
                                      jamSesi: jamSesi,
                                      tanggalBooking: tanggal,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 5),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                      Colors.black.withValues(alpha: 0.03),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                  border: Border.all(
                                      color: const Color(0xFFF1F5F9)),
                                ),
                                child: Row(
                                  children: [
                                    _buildAntreanPasienAvatar(namaPasien),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  namaPasien,
                                                  maxLines: 1,
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: Color(0xFF0F172A),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3),
                                                decoration: BoxDecoration(
                                                  color:
                                                  const Color(0xFFEEF2FF),
                                                  borderRadius:
                                                  BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  jamSesi,
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    color: Color(0xFF6366F1),
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Row(
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: const BoxDecoration(
                                                  color: Colors.green,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              const Text(
                                                'Terkonfirmasi',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.green,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '• $tanggal',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      color: Color(0xFF94A3B8),
                                      size: 14,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required Color primaryColor,
    required Color bgCardColor,
    required String metricValue,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgCardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.18),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: primaryColor, size: 20),
              ),
              Text(
                metricValue,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}