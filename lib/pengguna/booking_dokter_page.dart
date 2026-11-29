import 'dart:math' as math;
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';
import 'notification_service.dart';
import 'chat_konsultasi_page.dart';
import '../widgets/universal_avatar_helper.dart';

typedef BookingMap = Map<String, dynamic>;

class BookingDokterPage extends StatefulWidget {
  final Doctor doctor;
  final String namaUser;

  const BookingDokterPage({
    super.key,
    required this.doctor,
    this.namaUser = 'Pengguna',
  });

  @override
  State<BookingDokterPage> createState() => _BookingDokterPageState();
}

class _BookingDokterPageState extends State<BookingDokterPage>
    with TickerProviderStateMixin {
  String? _selectedSlot;
  bool _isLoading = false;

  int _weekOffset = 0;
  late DateTime _selectedDate;

  late AnimationController _bgAnimController;
  late AnimationController _waveLoopController;
  late AnimationController _pulseController;
  late AnimationController _entryController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  static const List<String> _hariPendek = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> _hariLengkap = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _bulanPendek = [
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

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);

    _bgAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat(reverse: true);

    _waveLoopController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
      ),
    );

    _entryController.forward();
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    _waveLoopController.dispose();
    _pulseController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  DateTime _startOfWeek(DateTime referenceDate) {
    final normalized =
    DateTime(referenceDate.year, referenceDate.month, referenceDate.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  List<DateTime> _getWeekDays(int weekOffset) {
    final baseMonday = _startOfWeek(DateTime.now()).add(
      Duration(days: weekOffset * 7),
    );
    return List.generate(
      7,
          (index) => DateTime(
        baseMonday.year,
        baseMonday.month,
        baseMonday.day + index,
      ),
    );
  }

  String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatTanggalIndonesia(DateTime date) {
    final hari = _hariLengkap[date.weekday - 1];
    final bulan = _bulanPendek[date.month - 1];
    return '$hari, ${date.day} $bulan ${date.year}';
  }

  String _formatRentangMinggu(List<DateTime> weekDays) {
    final first = weekDays.first;
    final last = weekDays.last;
    final bulanAwal = _bulanPendek[first.month - 1];
    final bulanAkhir = _bulanPendek[last.month - 1];

    if (first.year == last.year) {
      if (first.month == last.month) {
        return '${first.day} - ${last.day} $bulanAkhir ${last.year}';
      }
      return '${first.day} $bulanAwal - ${last.day} $bulanAkhir ${last.year}';
    }
    return '${first.day} $bulanAwal ${first.year} - ${last.day} $bulanAkhir ${last.year}';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isPastDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.isBefore(today);
  }

  String _formatJamMenit(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h.$m';
  }

  BookingMap? _getDayScheduleMap(
      DocumentSnapshot? doctorDoc,
      DateTime date,
      ) {
    if (doctorDoc == null || !doctorDoc.exists) return null;
    final rawData = doctorDoc.data() as BookingMap?;
    if (rawData == null) return null;

    final jadwalShift = rawData['jadwal_shift'];
    if (jadwalShift is BookingMap) {
      final normShift = {
        for (final e in jadwalShift.entries) e.key.trim(): e.value,
      };
      final hariKey = _hariLengkap[date.weekday - 1];
      final entry = normShift[hariKey];
      if (entry is BookingMap) {
        return {for (final e in entry.entries) e.key.trim(): e.value};
      }
    }

    final weekly = rawData['weeklySchedule'];
    if (weekly is BookingMap) {
      final entry = weekly[date.weekday.toString()];
      if (entry is BookingMap) {
        return {for (final e in entry.entries) e.key.trim(): e.value};
      }
    }
    return null;
  }

  bool _isShiftActiveOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    if (daySchedule != null) {
      return (daySchedule['isActive'] as bool?) ?? false;
    }
    return liveDoctor.isShiftActiveToday;
  }

  String _namaShiftOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    if (daySchedule != null) {
      final nama = (daySchedule['namaShift'] ?? '').toString().trim();
      if (nama.isNotEmpty) return nama;
    }
    if (liveDoctor.namaShiftHariIni.trim().isNotEmpty) {
      return liveDoctor.namaShiftHariIni.trim();
    }
    return 'Jadwal Praktik';
  }

  int _jamMulaiOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    if (daySchedule != null) {
      return (daySchedule['jamMulai'] as num?)?.toInt() ?? 0;
    }
    return liveDoctor.jamMulai;
  }

  int _jamSelesaiOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    if (daySchedule != null) {
      return (daySchedule['jamSelesai'] as num?)?.toInt() ?? 0;
    }
    return liveDoctor.jamSelesai;
  }

  String _breakTimeOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    if (daySchedule != null) {
      final bStart = (daySchedule['breakStart'] as num?)?.toInt();
      final bEnd = (daySchedule['breakEnd'] as num?)?.toInt();
      if (bStart != null && bEnd != null && bStart >= 0 && bEnd >= 0) {
        return '${bStart.toString().padLeft(2, '0')}.00 - ${bEnd.toString().padLeft(2, '0')}.00 WIB';
      }
      return 'Tidak ada';
    }
    try {
      return liveDoctor.breakTimeRange;
    } catch (_) {
      return '18.00 - 19.00 WIB';
    }
  }

  List<String> _slotsOnDate(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date, {
        int intervalMinutes = 20,
      }) {
    if (!_isShiftActiveOnDate(doctorDoc, liveDoctor, date)) return [];

    final int startHour = _jamMulaiOnDate(doctorDoc, liveDoctor, date);
    int endHour = _jamSelesaiOnDate(doctorDoc, liveDoctor, date);
    if (startHour == endHour) return [];

    if (endHour < startHour) {
      endHour += 24;
    }

    final daySchedule = _getDayScheduleMap(doctorDoc, date);
    final int? bStartHour = (daySchedule?['breakStart'] as num?)?.toInt();
    final int? bEndHour = (daySchedule?['breakEnd'] as num?)?.toInt();

    final bool hasCustomBreak =
        bStartHour != null && bEndHour != null && bStartHour >= 0 && bEndHour >= 0;
    final int breakStartMin = hasCustomBreak ? bStartHour * 60 : 18 * 60;
    final int breakEndMin = hasCustomBreak ? bEndHour * 60 : 19 * 60;
    final bool checkBreak = daySchedule != null ? hasCustomBreak : true;

    final int startTotalMin = startHour * 60;
    final int endTotalMin = endHour * 60;

    final List<String> slots = [];
    int currentMin = startTotalMin;

    while (currentMin + intervalMinutes <= endTotalMin) {
      final int nextMin = currentMin + intervalMinutes;
      final bool overlapsBreak = checkBreak &&
          (currentMin < breakEndMin) &&
          (nextMin > breakStartMin);

      if (!overlapsBreak) {
        final int sHour = (currentMin ~/ 60) % 24;
        final int sMin = currentMin % 60;
        final int eHour = (nextMin ~/ 60) % 24;
        final int eMin = nextMin % 60;

        slots.add(
          '${_formatJamMenit(sHour, sMin)} - ${_formatJamMenit(eHour, eMin)}',
        );
      }

      currentMin = nextMin;
    }

    return slots;
  }

  bool _isSlotExpiredForDate(
      String slotRange,
      DateTime targetDate,
      int jamMulai,
      int jamSelesai,
      ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected =
    DateTime(targetDate.year, targetDate.month, targetDate.day);

    if (selected.isBefore(today)) return true;
    if (selected.isAfter(today)) return false;

    try {
      final slotParts = slotRange.split('-');
      if (slotParts.isEmpty) return false;

      final startTimeStr = slotParts[0].trim().replaceAll(':', '.');
      final parts = startTimeStr.split('.');
      final int hour = int.parse(parts[0]);
      final int minute = parts.length > 1 ? int.parse(parts[1]) : 0;

      final bool isOvernightShift = jamMulai > jamSelesai;
      final DateTime slotStartDateTime = (isOvernightShift && hour < jamMulai)
          ? DateTime(
        selected.year,
        selected.month,
        selected.day + 1,
        hour,
        minute,
      )
          : DateTime(
        selected.year,
        selected.month,
        selected.day,
        hour,
        minute,
      );

      return slotStartDateTime.isBefore(now);
    } catch (_) {
      return false;
    }
  }

  String _formatShiftRange(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      DateTime date,
      ) {
    final isActive = _isShiftActiveOnDate(doctorDoc, liveDoctor, date);
    final startHour = _jamMulaiOnDate(doctorDoc, liveDoctor, date);
    final endHour = _jamSelesaiOnDate(doctorDoc, liveDoctor, date);

    if (!isActive || (startHour == 0 && endHour == 0)) {
      return 'Jadwal Tutup / Libur';
    }
    final start = startHour.toString().padLeft(2, '0');
    final end = endHour.toString().padLeft(2, '0');
    return '$start.00 - $end.00 WIB';
  }

  DateTime _buildSessionStartDateTime(DateTime date, String slotRange) {
    final slotParts = slotRange.split('-');
    final jamMulaiStr = slotParts[0].trim().replaceAll('.', ':');
    final startParts = jamMulaiStr.split(':');
    final int jamMulai = int.parse(startParts[0]);
    final int menitMulai = startParts.length > 1 ? int.parse(startParts[1]) : 0;

    return DateTime(
      date.year,
      date.month,
      date.day,
      jamMulai,
      menitMulai,
    );
  }

  Future<void> _prosesBooking(
      DocumentSnapshot? doctorDoc,
      Doctor liveDoctor,
      ) async {
    final isActive = _isShiftActiveOnDate(doctorDoc, liveDoctor, _selectedDate);
    if (!isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Maaf, jadwal shift dokter pada tanggal ini sedang dinonaktifkan.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih slot jam konsultasi terlebih dahulu!'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final String tanggalStr = _formatDateKey(_selectedDate);
    final DocumentReference slotRef = FirebaseFirestore.instance
        .collection('doctors')
        .doc(liveDoctor.id)
        .collection('booking_slots')
        .doc('${tanggalStr}_${_selectedSlot!}');

    try {
      final result =
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(slotRef);

        if (snapshot.exists) {
          final data = snapshot.data() as BookingMap?;
          if (data?['isBooked'] == true) {
            return false;
          }
        }

        transaction.set(slotRef, {
          'slotWaktu': _selectedSlot,
          'isBooked': true,
          'bookedByUserId': widget.namaUser,
          'doctorId': liveDoctor.id,
          'tanggal': tanggalStr,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (!mounted) return;

      if (result) {
        try {
          await FirebaseFirestore.instance
              .collection('consultation_bookings')
              .add({
            'doctor_id': liveDoctor.id,
            'doctorId': liveDoctor.id,
            'user_id': widget.namaUser,
            'booking_date': tanggalStr,
            'booking_time': _selectedSlot,
            'status': 'confirmed',
            'screening_result_id': 'ID_SCREENING_HASIL',
            'created_at': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          debugPrint('Gagal mencatat ke consultation_bookings: $e');
        }

        final slotParts = _selectedSlot!.split('-');
        final jamMulaiStr = slotParts[0].trim().replaceAll('.', ':');
        final jamSelesaiStr = slotParts.length > 1
            ? slotParts[1].trim().replaceAll('.', ':')
            : jamMulaiStr;

        final int jamMulai = int.parse(jamMulaiStr.split(':')[0]);
        final int jamSelesai = int.parse(jamSelesaiStr.split(':')[0]);

        final waktuMulaiSesi =
        _buildSessionStartDateTime(_selectedDate, _selectedSlot!);

        try {
          await NotificationService().scheduleReminder(
            id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            dokterNama: liveDoctor.nama,
            waktuMulaiSesi: waktuMulaiSesi,
          );
        } catch (e) {
          debugPrint('NotificationService belum siap: $e');
        }

        try {
          final currentUserId =
              FirebaseAuth.instance.currentUser?.uid ?? widget.namaUser;
          await FirebaseFirestore.instance.collection('notifications').add({
            'user_id': currentUserId,
            'title': 'Jadwal Konsultasi Dikonfirmasi',
            'body':
            'Konsultasi Anda dengan ${liveDoctor.nama} pada ${_formatTanggalIndonesia(_selectedDate)} pukul $_selectedSlot telah berhasil dijadwalkan.',
            'type': 'booking',
            'is_read': false,
            'created_at': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          debugPrint('Gagal menyimpan notifikasi ke database: $e');
        }

        if (!mounted) return;

        final String roomId =
            '${widget.namaUser}_${liveDoctor.id}_${tanggalStr}_${_selectedSlot!.replaceAll(' ', '')}';

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ChatKonsultasiPage(
              roomId: roomId,
              currentUserId: widget.namaUser,
              dokterNama: liveDoctor.nama,
              jamMulai: jamMulai,
              jamSelesai: jamSelesai,
              slotWaktu: _selectedSlot!,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Slot waktu ini baru saja dibooking oleh orang lain. Silakan pilih slot lain.',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _bukaKembaliChat(Doctor liveDoctor, String slotWaktu) {
    final slotParts = slotWaktu.split('-');
    final jamMulaiStr = slotParts[0].trim().replaceAll('.', ':');
    final jamSelesaiStr = slotParts.length > 1
        ? slotParts[1].trim().replaceAll('.', ':')
        : jamMulaiStr;

    final int jamMulai = int.parse(jamMulaiStr.split(':')[0]);
    final int jamSelesai = int.parse(jamSelesaiStr.split(':')[0]);
    final String tanggalStr = _formatDateKey(_selectedDate);

    final String roomId =
        '${widget.namaUser}_${liveDoctor.id}_${tanggalStr}_${slotWaktu.replaceAll(' ', '')}';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatKonsultasiPage(
          roomId: roomId,
          currentUserId: widget.namaUser,
          dokterNama: liveDoctor.nama,
          jamMulai: jamMulai,
          jamSelesai: jamSelesai,
          slotWaktu: slotWaktu,
        ),
      ),
    );
  }

  Widget _buildAnimatedBackground(double screenW, double screenH) {
    return AnimatedBuilder(
      animation: Listenable.merge([_bgAnimController, _waveLoopController]),
      builder: (context, child) {
        final double t = _bgAnimController.value;
        final double loop = _waveLoopController.value;

        final double dy1 = math.sin(t * math.pi * 2) * 28;
        final double dx1 = math.cos(t * math.pi) * 30;
        final double dy2 = math.cos(t * math.pi * 2) * 26;
        final double pulse = 0.90 + (math.sin(t * math.pi) * 0.24);

        return Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFFF3F5FF),
                      Color(0xFFEAF0FF),
                      Color(0xFFF5F3FF),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            Positioned(
              top: screenH * 0.20 + dy1,
              left: -screenW * 0.20 + dx1,
              child: Transform.scale(
                scale: pulse,
                child: Container(
                  width: screenW * 0.86,
                  height: screenW * 0.86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF5B4AF4).withValues(alpha: 0.34),
                        const Color(0xFF5B4AF4).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: screenH * 0.48 + dy2,
              right: -screenW * 0.24 - dx1 * 0.95,
              child: Transform.scale(
                scale: 2.0 - pulse,
                child: Container(
                  width: screenW * 0.90,
                  height: screenW * 0.90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF388BFF).withValues(alpha: 0.34),
                        const Color(0xFF388BFF).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: screenH * 0.03 - dy1 * 0.8,
              left: screenW * 0.08 - dx1 * 0.6,
              child: Transform.scale(
                scale: 0.94 + (t * 0.20),
                child: Container(
                  width: screenW * 0.76,
                  height: screenW * 0.76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF8B5CF6).withValues(alpha: 0.26),
                        const Color(0xFF8B5CF6).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BookingBackgroundPainter(
                    pulseProgress: t,
                    flowProgress: loop,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeaderAndDoctorCard({
    required double topPadding,
    required Doctor liveDoctor,
    required String? doctorPhoto,
    required bool isShiftActive,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipPath(
          clipper: _BookingBackWaveClipper(),
          child: Container(
            height: topPadding + 126,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF5B4AF4).withValues(alpha: 0.28),
                  const Color(0xFF388BFF).withValues(alpha: 0.28),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        ClipPath(
          clipper: _BookingFrontWaveClipper(),
          child: Container(
            height: topPadding + 118,
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(16, topPadding, 16, 0),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF3B0066),
                  Color(0xFF5B4AF4),
                  Color(0xFF388BFF),
                ],
                stops: [0.0, 0.5, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _BookingHeaderDecorPainter(),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: 44,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.26),
                              ),
                            ),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 44),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Booking Jadwal Dokter',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17.5,
                                  height: 1.15,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              SizedBox(height: 1),
                              Text(
                                'Pilih Tanggal & Sesi Konsultasi',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.26),
                              ),
                            ),
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.90, end: 1.14)
                                  .animate(_pulseController),
                              child: const Icon(
                                Icons.calendar_month_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPadding + 50, 16, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.90),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E1B4B).withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      height: 3.5,
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF3B0066),
                            Color(0xFF5B4AF4),
                            Color(0xFF388BFF),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.2),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF5B4AF4),
                                      Color(0xFF388BFF),
                                    ],
                                  ),
                                ),
                                child: buildUniversalCircleAvatar(
                                  rawPhoto: doctorPhoto,
                                  fallbackLabel: liveDoctor.nama,
                                  radius: 22,
                                  backgroundColor: const Color(0xFFEEF2FF),
                                  accentColor: const Color(0xFF4F46E5),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: isShiftActive
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFF94A3B8),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 1.8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  liveDoctor.nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  liveDoctor.spesialis,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF5B4AF4),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (liveDoctor.isPenggantiHariIni &&
                                    liveDoctor
                                        .menggantikanDokter.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: Colors.amber.shade200,
                                      ),
                                    ),
                                    child: Text(
                                      'Menggantikan ${liveDoctor.menggantikanDokter}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Text(
                              '20 Menit',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF5B4AF4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeeklyCalendarCard(List<DateTime> weekDays) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.88),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E1B4B).withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: _weekOffset > 0
                            ? () {
                          setState(() {
                            _weekOffset--;
                            _selectedSlot = null;
                            final newDays = _getWeekDays(_weekOffset);
                            _selectedDate = _isPastDay(newDays.first)
                                ? DateTime.now()
                                : newDays.first;
                          });
                        }
                            : null,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          size: 20,
                          color: _weekOffset > 0
                              ? const Color(0xFF5B4AF4)
                              : const Color(0xFFCBD5E1),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatRentangMinggu(weekDays),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: () {
                          setState(() {
                            _weekOffset++;
                            _selectedSlot = null;
                            final newDays = _getWeekDays(_weekOffset);
                            _selectedDate = newDays.first;
                          });
                        },
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: Color(0xFF5B4AF4),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEEF2FF), Color(0xFFDBEAFE)],
                      ),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      _weekOffset == 0
                          ? 'Minggu Ini'
                          : 'Minggu +$_weekOffset',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5B4AF4),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: weekDays.map((day) {
                  final bool isSelected = _isSameDay(day, _selectedDate);
                  final bool isPast = _isPastDay(day);
                  final String labelHari = _hariPendek[day.weekday - 1];

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: isPast
                            ? null
                            : () {
                          setState(() {
                            _selectedDate = DateTime(
                              day.year,
                              day.month,
                              day.day,
                            );
                            _selectedSlot = null;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                              colors: [
                                Color(0xFF5B4AF4),
                                Color(0xFF388BFF),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                                : null,
                            color: isSelected
                                ? null
                                : isPast
                                ? const Color(0xFFF8FAFC)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: isSelected
                                ? [
                              BoxShadow(
                                color: const Color(0xFF5B4AF4)
                                    .withValues(alpha: 0.25),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                                : [],
                          ),
                          child: Column(
                            children: [
                              Text(
                                labelHari,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white70
                                      : isPast
                                      ? const Color(0xFFCBD5E1)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${day.day}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? Colors.white
                                      : isPast
                                      ? const Color(0xFFCBD5E1)
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 7),
              Text(
                _formatTanggalIndonesia(_selectedDate),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF5B4AF4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String tanggalDipilihStr = _formatDateKey(_selectedDate);
    final media = MediaQuery.of(context);
    final double topPadding = media.padding.top + 10;
    final double screenW = media.size.width;
    final double screenH = media.size.height;
    final List<DateTime> weekDays = _getWeekDays(_weekOffset);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('doctors')
          .doc(widget.doctor.id)
          .snapshots(),
      builder: (context, doctorDocSnap) {
        final DocumentSnapshot? docSnap =
        (doctorDocSnap.hasData && doctorDocSnap.data!.exists)
            ? doctorDocSnap.data
            : null;

        final BookingMap? docMap =
        docSnap != null ? (docSnap.data() as BookingMap?) : null;
        final String? doctorPhoto = extractRawPhotoData(docMap);

        final Doctor liveDoctor = docMap != null
            ? Doctor.fromFirestore(docMap, docSnap!.id)
            : widget.doctor;

        final bool isShiftActive =
        _isShiftActiveOnDate(docSnap, liveDoctor, _selectedDate);
        final String namaShift =
        _namaShiftOnDate(docSnap, liveDoctor, _selectedDate);
        final int jamMulaiShift =
        _jamMulaiOnDate(docSnap, liveDoctor, _selectedDate);
        final int jamSelesaiShift =
        _jamSelesaiOnDate(docSnap, liveDoctor, _selectedDate);
        final String breakRange =
        _breakTimeOnDate(docSnap, liveDoctor, _selectedDate);
        final List<String> daftarSlot =
        _slotsOnDate(docSnap, liveDoctor, _selectedDate);

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('consultation_bookings')
              .where('doctor_id', isEqualTo: liveDoctor.id)
              .where('booking_date', isEqualTo: tanggalDipilihStr)
              .snapshots(),
          builder: (context, snapshot) {
            final Map<String, String> bookedSlotsWithUsers = {};

            if (snapshot.hasData) {
              for (var doc in snapshot.data!.docs) {
                final data = doc.data() as BookingMap;
                final slotName = (data['booking_time'] ?? '').toString();
                if (slotName.isNotEmpty) {
                  bookedSlotsWithUsers[slotName] =
                      (data['user_id'] ?? '').toString();
                }
              }
            }

            int activeAvailableSlots = 0;
            for (var slot in daftarSlot) {
              final bool isBooked = bookedSlotsWithUsers.containsKey(slot);
              final bool isExpired = _isSlotExpiredForDate(
                slot,
                _selectedDate,
                jamMulaiShift,
                jamSelesaiShift,
              );
              if (!isBooked && !isExpired) {
                activeAvailableSlots++;
              }
            }

            final String? selectedBookedBy = _selectedSlot != null
                ? bookedSlotsWithUsers[_selectedSlot]
                : null;
            final bool isSelectedBookedByMe =
                _selectedSlot != null && selectedBookedBy == widget.namaUser;

            final bool isButtonEnabled = !_isLoading &&
                isShiftActive &&
                (_selectedSlot != null || isSelectedBookedByMe);

            return Scaffold(
              backgroundColor: const Color(0xFFEEF2FF),
              body: Stack(
                children: [
                  _buildAnimatedBackground(screenW, screenH),
                  FadeTransition(
                    opacity: _fadeAnim,
                    child: SlideTransition(
                      position: _slideAnim,
                      child: Column(
                        children: [
                          _buildHeaderAndDoctorCard(
                            topPadding: topPadding,
                            liveDoctor: liveDoctor,
                            doctorPhoto: doctorPhoto,
                            isShiftActive: isShiftActive,
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildWeeklyCalendarCard(weekDays),
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 9.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: activeAvailableSlots > 0 &&
                                          isShiftActive
                                          ? const Color(0xFFF0FDF4)
                                          .withValues(alpha: 0.95)
                                          : const Color(0xFFFEF2F2)
                                          .withValues(alpha: 0.95),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: activeAvailableSlots > 0 &&
                                            isShiftActive
                                            ? const Color(0xFFBBF7D0)
                                            : const Color(0xFFFECACA),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: activeAvailableSlots > 0 &&
                                                isShiftActive
                                                ? const Color(0xFFDCFCE7)
                                                : const Color(0xFFFEE2E2),
                                            borderRadius:
                                            BorderRadius.circular(9),
                                          ),
                                          child: Icon(
                                            Icons.schedule_rounded,
                                            size: 18,
                                            color: activeAvailableSlots > 0 &&
                                                isShiftActive
                                                ? const Color(0xFF16A34A)
                                                : const Color(0xFFDC2626),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                !isShiftActive
                                                    ? 'Jadwal Dokter Tidak Aktif'
                                                    : 'Kuota Pasien ($namaShift)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                  color: activeAvailableSlots >
                                                      0 &&
                                                      isShiftActive
                                                      ? const Color(0xFF15803D)
                                                      : const Color(0xFFB91C1C),
                                                ),
                                              ),
                                              const SizedBox(height: 1.5),
                                              Text(
                                                !isShiftActive
                                                    ? 'Dokter tidak membuka praktik pada tanggal yang dipilih.'
                                                    : (activeAvailableSlots > 0
                                                    ? 'Tersedia $activeAvailableSlots slot waktu (Istirahat: $breakRange)'
                                                    : 'Semua slot waktu pada tanggal ini telah terisi / terlewat'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  color: activeAvailableSlots >
                                                      0 &&
                                                      isShiftActive
                                                      ? const Color(0xFF166534)
                                                      : const Color(0xFF991B1B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Pilih Sesi Konsultasi',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.90),
                                          borderRadius:
                                          BorderRadius.circular(8),
                                          border: Border.all(
                                            color: const Color(0xFFC7D2FE),
                                          ),
                                        ),
                                        child: Text(
                                          _formatShiftRange(docSnap, liveDoctor,
                                              _selectedDate),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF5B4AF4),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: daftarSlot.isEmpty
                                        ? Center(
                                      child: Container(
                                        padding: const EdgeInsets.all(20),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.94),
                                          borderRadius:
                                          BorderRadius.circular(18),
                                          border: Border.all(
                                            color:
                                            const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: const Text(
                                          'Tidak ada slot konsultasi tersedia untuk jadwal dokter pada tanggal ini.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: Color(0xFF64748B),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    )
                                        : StreamBuilder<QuerySnapshot>(
                                      stream: FirebaseFirestore.instance
                                          .collection('chats')
                                          .snapshots(),
                                      builder: (context, chatSnapshot) {
                                        final Set<String> endedRoomIds =
                                        {};
                                        if (chatSnapshot.hasData) {
                                          for (var doc in chatSnapshot
                                              .data!.docs) {
                                            final data =
                                            doc.data() as BookingMap;
                                            if (data['isEnded'] == true) {
                                              endedRoomIds.add(doc.id);
                                            }
                                          }
                                        }

                                        return GridView.builder(
                                          padding: const EdgeInsets.only(
                                              bottom: 4),
                                          physics:
                                          const BouncingScrollPhysics(),
                                          gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 3,
                                            childAspectRatio: 1.72,
                                            crossAxisSpacing: 9,
                                            mainAxisSpacing: 9,
                                          ),
                                          itemCount: daftarSlot.length,
                                          itemBuilder: (context, index) {
                                            final slot =
                                            daftarSlot[index];
                                            final bool isBooked =
                                            bookedSlotsWithUsers
                                                .containsKey(slot);
                                            final String bookedByUser =
                                                bookedSlotsWithUsers[
                                                slot] ??
                                                    '';
                                            final bool isDipesanOlehSaya =
                                                isBooked &&
                                                    (bookedByUser ==
                                                        widget.namaUser);

                                            final String roomId =
                                                '${widget.namaUser}_${liveDoctor.id}_${tanggalDipilihStr}_${slot.replaceAll(' ', '')}';
                                            final bool isChatEnded =
                                            endedRoomIds
                                                .contains(roomId);

                                            final bool isExpired =
                                            _isSlotExpiredForDate(
                                              slot,
                                              _selectedDate,
                                              jamMulaiShift,
                                              jamSelesaiShift,
                                            );

                                            final bool isTersedia =
                                                !isBooked && !isExpired;
                                            final bool isSelected =
                                                _selectedSlot == slot;

                                            String statusLabel =
                                                'Tersedia';
                                            Color statusColor =
                                            const Color(0xFF16A34A);
                                            Color textColor =
                                            const Color(0xFF0F172A);
                                            Color bgColor = Colors.white
                                                .withValues(alpha: 0.94);
                                            Color borderColor =
                                            const Color(0xFFE2E8F0);

                                            if (isSelected) {
                                              textColor = Colors.white;
                                              statusColor =
                                                  Colors.white70;
                                              borderColor =
                                              const Color(0xFF5B4AF4);
                                            } else if (isDipesanOlehSaya) {
                                              bgColor =
                                              const Color(0xFFEEF2FF);
                                              borderColor =
                                              const Color(0xFFC7D2FE);
                                              statusColor =
                                              const Color(0xFF5B4AF4);
                                              statusLabel = isChatEnded
                                                  ? 'Selesai'
                                                  : 'Jadwal Saya';
                                            } else if (isBooked) {
                                              bgColor = Colors.white
                                                  .withValues(alpha: 0.65);
                                              textColor =
                                              const Color(0xFF94A3B8);
                                              statusColor =
                                              const Color(0xFF94A3B8);
                                              statusLabel = 'Terisi';
                                            } else if (isExpired) {
                                              bgColor = Colors.white
                                                  .withValues(alpha: 0.65);
                                              textColor =
                                              const Color(0xFF94A3B8);
                                              statusColor =
                                              const Color(0xFF94A3B8);
                                              statusLabel = 'Terlewat';
                                            }

                                            return InkWell(
                                              borderRadius:
                                              BorderRadius.circular(
                                                  14),
                                              onTap: () {
                                                if (isDipesanOlehSaya) {
                                                  _bukaKembaliChat(
                                                      liveDoctor, slot);
                                                } else if (isTersedia) {
                                                  setState(() {
                                                    _selectedSlot = slot;
                                                  });
                                                }
                                              },
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                    milliseconds: 180),
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                  horizontal: 6,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  gradient: isSelected
                                                      ? const LinearGradient(
                                                    colors: [
                                                      Color(
                                                          0xFF5B4AF4),
                                                      Color(
                                                          0xFF388BFF),
                                                    ],
                                                    begin: Alignment
                                                        .topLeft,
                                                    end: Alignment
                                                        .bottomRight,
                                                  )
                                                      : null,
                                                  color: isSelected
                                                      ? null
                                                      : bgColor,
                                                  borderRadius:
                                                  BorderRadius
                                                      .circular(14),
                                                  border: Border.all(
                                                    color: borderColor,
                                                    width: isSelected
                                                        ? 1.5
                                                        : 1.1,
                                                  ),
                                                  boxShadow: isSelected
                                                      ? [
                                                    BoxShadow(
                                                      color: const Color(
                                                          0xFF5B4AF4)
                                                          .withValues(
                                                          alpha:
                                                          0.24),
                                                      blurRadius: 8,
                                                      offset:
                                                      const Offset(
                                                          0, 3),
                                                    ),
                                                  ]
                                                      : [],
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .center,
                                                  children: [
                                                    Text(
                                                      slot,
                                                      textAlign: TextAlign
                                                          .center,
                                                      maxLines: 1,
                                                      overflow:
                                                      TextOverflow
                                                          .ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11.2,
                                                        fontWeight:
                                                        FontWeight
                                                            .bold,
                                                        color: textColor,
                                                      ),
                                                    ),
                                                    const SizedBox(
                                                        height: 2.5),
                                                    Text(
                                                      statusLabel,
                                                      maxLines: 1,
                                                      overflow:
                                                      TextOverflow
                                                          .ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 9.8,
                                                        fontWeight:
                                                        FontWeight
                                                            .w600,
                                                        color:
                                                        statusColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: Container(
                padding: EdgeInsets.fromLTRB(
                    16, 10, 16, MediaQuery.of(context).padding.bottom + 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E1B4B).withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: isButtonEnabled
                        ? const LinearGradient(
                      colors: [
                        Color(0xFF4F3CE8),
                        Color(0xFF5B4AF4),
                        Color(0xFF388BFF),
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    )
                        : null,
                    color: isButtonEnabled ? null : const Color(0xFFE2E8F0),
                    boxShadow: isButtonEnabled
                        ? [
                      BoxShadow(
                        color: const Color(0xFF5B4AF4)
                            .withValues(alpha: 0.30),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                        : [],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: !isButtonEnabled
                        ? null
                        : (isSelectedBookedByMe && _selectedSlot != null)
                        ? () =>
                        _bukaKembaliChat(liveDoctor, _selectedSlot!)
                        : () => _prosesBooking(docSnap, liveDoctor),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      disabledBackgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: _isLoading
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                        : Icon(
                      !isShiftActive
                          ? Icons.block_rounded
                          : _selectedSlot == null
                          ? Icons.touch_app_rounded
                          : isSelectedBookedByMe
                          ? Icons.chat_bubble_rounded
                          : Icons.check_circle_rounded,
                      size: 17,
                      color: isButtonEnabled
                          ? Colors.white
                          : const Color(0xFF64748B),
                    ),
                    label: Text(
                      !isShiftActive
                          ? 'Jadwal Tidak Aktif'
                          : _selectedSlot == null
                          ? 'Pilih Sesi Jam Terlebih Dahulu'
                          : isSelectedBookedByMe
                          ? 'Buka Ruang Konsultasi ($_selectedSlot)'
                          : 'Konfirmasi Booking ($_selectedSlot)',
                      style: TextStyle(
                        color: isButtonEnabled
                            ? Colors.white
                            : const Color(0xFF64748B),
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _BookingFrontWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 34);

    path.quadraticBezierTo(
      size.width * 0.28,
      size.height,
      size.width * 0.56,
      size.height - 24,
    );

    path.quadraticBezierTo(
      size.width * 0.80,
      size.height - 44,
      size.width,
      size.height - 16,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _BookingBackWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 18);

    path.quadraticBezierTo(
      size.width * 0.34,
      size.height - 42,
      size.width * 0.65,
      size.height - 14,
    );

    path.quadraticBezierTo(
      size.width * 0.86,
      size.height,
      size.width,
      size.height - 22,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _BookingHeaderDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final ecgPath = Path()
      ..moveTo(size.width * 0.48, size.height * 0.32)
      ..lineTo(size.width * 0.60, size.height * 0.32)
      ..lineTo(size.width * 0.64, size.height * 0.16)
      ..lineTo(size.width * 0.69, size.height * 0.46)
      ..lineTo(size.width * 0.74, size.height * 0.24)
      ..lineTo(size.width * 0.78, size.height * 0.32)
      ..lineTo(size.width * 0.94, size.height * 0.32);
    canvas.drawPath(ecgPath, strokePaint);

    void drawPlus(Offset center, double arm) {
      canvas.drawLine(
        Offset(center.dx - arm, center.dy),
        Offset(center.dx + arm, center.dy),
        strokePaint,
      );
      canvas.drawLine(
        Offset(center.dx, center.dy - arm),
        Offset(center.dx, center.dy + arm),
        strokePaint,
      );
    }

    drawPlus(Offset(size.width * 0.16, size.height * 0.28), 6);
    drawPlus(Offset(size.width * 0.88, size.height * 0.54), 5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BookingBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _BookingBackgroundPainter({
    required this.pulseProgress,
    required this.flowProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint1 = Paint()
      ..color = const Color(0xFF5B4AF4).withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    final wavePaint2 = Paint()
      ..color = const Color(0xFF388BFF).withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final path1 = Path();
    final path2 = Path();
    final double shift1 = flowProgress * math.pi * 2;
    final double shift2 = -flowProgress * math.pi * 2;

    for (double x = 0; x <= size.width; x += 6) {
      final y1 = size.height * 0.34 +
          math.sin((x / size.width) * math.pi * 2 + shift1) * 20;
      final y2 = size.height * 0.78 +
          math.cos((x / size.width) * math.pi * 2.2 + shift2) * 22;

      if (x == 0) {
        path1.moveTo(x, y1);
        path2.moveTo(x, y2);
      } else {
        path1.lineTo(x, y1);
        path2.lineTo(x, y2);
      }
    }
    canvas.drawPath(path1, wavePaint1);
    canvas.drawPath(path2, wavePaint2);

    final items = [
      (0.06, 0.30, 12.0, const Color(0xFF5B4AF4), 'ring'),
      (0.94, 0.28, 10.0, const Color(0xFF388BFF), 'plus'),
      (0.05, 0.54, 8.5, const Color(0xFF818CF8), 'dot'),
      (0.95, 0.58, 13.0, const Color(0xFF5B4AF4), 'ring'),
      (0.07, 0.80, 10.0, const Color(0xFF388BFF), 'plus'),
      (0.93, 0.83, 9.0, const Color(0xFF818CF8), 'dot'),
      (0.26, 0.94, 8.0, const Color(0xFF5B4AF4), 'dot'),
      (0.74, 0.93, 11.0, const Color(0xFF388BFF), 'ring'),
    ];

    for (var i = 0; i < items.length; i++) {
      final (dxFactor, dyFactor, radius, color, type) = items[i];
      final phase = (flowProgress + i * 0.13) % 1.0;
      final floatY = math.sin(phase * math.pi * 2) * 16;
      final floatX = math.cos(phase * math.pi * 2) * 8;
      final alpha = 0.25 + (math.sin(pulseProgress * math.pi + i) * 0.20);

      final center = Offset(
        size.width * dxFactor + floatX,
        size.height * dyFactor + floatY,
      );

      if (type == 'ring') {
        final ringPaint = Paint()
          ..color = color.withValues(alpha: alpha.clamp(0.20, 0.50))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawCircle(center, radius, ringPaint);
      } else if (type == 'plus') {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(phase * math.pi);
        final plusPaint = Paint()
          ..color = color.withValues(alpha: alpha.clamp(0.22, 0.55))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(-radius * 0.8, 0),
          Offset(radius * 0.8, 0),
          plusPaint,
        );
        canvas.drawLine(
          Offset(0, -radius * 0.8),
          Offset(0, radius * 0.8),
          plusPaint,
        );
        canvas.restore();
      } else {
        final dotPaint = Paint()
          ..color = color.withValues(alpha: alpha.clamp(0.22, 0.50))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, radius * 0.60, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BookingBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}