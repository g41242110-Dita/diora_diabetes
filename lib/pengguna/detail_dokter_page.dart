import 'dart:math' as math;
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';
import 'booking_dokter_page.dart';
import '../widgets/universal_avatar_helper.dart';

class DetailDokterPage extends StatefulWidget {
  final Doctor doctor;
  final String namaUser;

  const DetailDokterPage({
    super.key,
    required this.doctor,
    this.namaUser = 'Pengguna',
  });

  @override
  State<DetailDokterPage> createState() => _DetailDokterPageState();
}

class _DetailDokterPageState extends State<DetailDokterPage>
    with TickerProviderStateMixin {
  late AnimationController _bgAnimController;
  late AnimationController _waveLoopController;
  late AnimationController _pulseController;
  late AnimationController _entryController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();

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

  String? _readTrimmed(Map<String, dynamic> data, List<String> keys) {
    final normalized = {
      for (final e in data.entries) e.key.trim(): e.value,
    };
    for (final k in keys) {
      final val = normalized[k.trim()];
      if (val != null) {
        final str = val.toString().trim();
        if (str.isNotEmpty) return str;
      }
    }
    return null;
  }

  bool _isShiftAktif(Doctor doc) {
    if (!doc.isShiftActiveToday ||
        (doc.jamMulai == 0 && doc.jamSelesai == 0)) {
      return false;
    }

    final currentHour = DateTime.now().hour;

    if (doc.jamMulai > doc.jamSelesai) {
      return (currentHour >= doc.jamMulai || currentHour < doc.jamSelesai);
    }
    return (currentHour >= doc.jamMulai && currentHour < doc.jamSelesai);
  }

  bool _canDoctorBeBooked(Doctor doc) {
    if (!doc.isShiftActiveToday) return false;
    if (doc.jamMulai == 0 && doc.jamSelesai == 0) return false;
    return true;
  }

  String _getShiftLabelText(Doctor doc) {
    if (!doc.isShiftActiveToday ||
        (doc.jamMulai == 0 && doc.jamSelesai == 0)) {
      return 'Dokter Sedang Libur Hari Ini';
    }

    final String startStr = doc.jamMulai.toString().padLeft(2, '0');
    final String endStr = doc.jamSelesai.toString().padLeft(2, '0');

    if (_isShiftAktif(doc)) {
      return 'Shift Aktif ($startStr.00 - $endStr.00 WIB)';
    } else if (doc.jamMulai == 23 || doc.jamMulai >= 18) {
      return 'Shift Malam Nanti ($startStr.00 - $endStr.00 WIB)';
    } else if (doc.jamMulai == 7) {
      return 'Shift Pagi ($startStr.00 - $endStr.00 WIB)';
    } else {
      return 'Shift Hari Ini ($startStr.00 - $endStr.00 WIB)';
    }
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
                  painter: _DetailBackgroundPainter(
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

  Widget _buildHeaderAndProfileCard({
    required double topPadding,
    required Doctor effectiveDoctor,
    required String? rawPhoto,
    required bool isAktif,
    required bool canBook,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipPath(
          clipper: _DetailBackWaveClipper(),
          child: Container(
            height: topPadding + 132,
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
          clipper: _DetailFrontWaveClipper(),
          child: Container(
            height: topPadding + 124,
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
                      painter: _DetailHeaderDecorPainter(),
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
                                'Detail Dokter',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  height: 1.15,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              SizedBox(height: 1),
                              Text(
                                'Profil & Jadwal Praktik Medis',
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
                                Icons.verified_user_rounded,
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
          padding: EdgeInsets.fromLTRB(16, topPadding + 52, 16, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.90),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E1B4B).withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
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
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Stack(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(2.4),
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
                                      rawPhoto: rawPhoto,
                                      fallbackLabel: effectiveDoctor.nama,
                                      radius: 26,
                                      backgroundColor:
                                      const Color(0xFFEEF2FF),
                                      accentColor: const Color(0xFF4F46E5),
                                    ),
                                  ),
                                  Positioned(
                                    right: 1,
                                    bottom: 1,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: canBook
                                            ? const Color(0xFF22C55E)
                                            : const Color(0xFF94A3B8),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.white, width: 2),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      effectiveDoctor.nama,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Color(0xFF0F172A),
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    Text(
                                      effectiveDoctor.spesialis,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF5B4AF4),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFFBEB),
                                            borderRadius:
                                            BorderRadius.circular(7),
                                            border: Border.all(
                                                color:
                                                const Color(0xFFFDE68A)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.star_rounded,
                                                  size: 13,
                                                  color: Color(0xFFF59E0B)),
                                              const SizedBox(width: 2.5),
                                              Text(
                                                effectiveDoctor.rating,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFFB45309),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '(${effectiveDoctor.ulasan} ulasan)',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: isAktif
                                                ? const Color(0xFFDCFCE7)
                                                : (canBook
                                                ? const Color(0xFFDBEAFE)
                                                : const Color(0xFFF1F5F9)),
                                            borderRadius:
                                            BorderRadius.circular(7),
                                          ),
                                          child: Text(
                                            isAktif
                                                ? 'Online'
                                                : (canBook
                                                ? 'Terjadwal'
                                                : 'Offline'),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: isAktif
                                                  ? const Color(0xFF15803D)
                                                  : (canBook
                                                  ? const Color(0xFF1D4ED8)
                                                  : const Color(
                                                  0xFF64748B)),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 11),
                          const Divider(height: 1, color: Color(0xFFE2E8F0)),
                          const SizedBox(height: 9),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMiniStat(
                                icon: Icons.timer_outlined,
                                label: '20 Menit / Sesi',
                              ),
                              Container(
                                width: 1,
                                height: 15,
                                color: const Color(0xFFE2E8F0),
                              ),
                              _buildMiniStat(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat Online',
                              ),
                              Container(
                                width: 1,
                                height: 15,
                                color: const Color(0xFFE2E8F0),
                              ),
                              _buildMiniStat(
                                icon: Icons.verified_outlined,
                                label: 'Terverifikasi',
                              ),
                            ],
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

  Widget _buildExpandedGlassCard({
    required int flex,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6.5),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFEEF2FF), Color(0xFFDBEAFE)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          icon,
                          size: 15.5,
                          color: const Color(0xFF5B4AF4),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseDoctor = widget.doctor;
    final media = MediaQuery.of(context);
    final double topPadding = media.padding.top + 10;
    final double screenW = media.size.width;
    final double screenH = media.size.height;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('doctors')
          .doc(baseDoctor.id)
          .snapshots(),
      builder: (context, snapshot) {
        final Map<String, dynamic> liveData =
        (snapshot.hasData && snapshot.data!.exists)
            ? (snapshot.data!.data() as Map<String, dynamic>? ?? {})
            : <String, dynamic>{};

        final Doctor effectiveDoctor = liveData.isNotEmpty
            ? Doctor.fromFirestore(liveData, baseDoctor.id)
            : baseDoctor;

        final String deskripsiText = _readTrimmed(
          liveData,
          ['deskripsi', 'tentangDokter'],
        ) ??
            effectiveDoctor.deskripsi;
        final String almamater =
            _readTrimmed(liveData, ['almamater', 'pendidikan']) ?? '';
        final String pengalaman =
            _readTrimmed(liveData, ['pengalaman', 'pengalamanTahun']) ?? '';
        final String klinikUtama =
            _readTrimmed(liveData, ['klinikUtama']) ?? '';
        final String sip = _readTrimmed(liveData, ['sip']) ?? '';
        final String str = _readTrimmed(liveData, ['str']) ?? '';

        final String? rawPhoto = liveData.isNotEmpty
            ? extractRawPhotoData(liveData)
            : baseDoctor.fotoUrl;

        final bool isAktif = _isShiftAktif(effectiveDoctor);
        final bool canBook = _canDoctorBeBooked(effectiveDoctor);
        final String shiftText = _getShiftLabelText(effectiveDoctor);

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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeaderAndProfileCard(
                        topPadding: topPadding,
                        effectiveDoctor: effectiveDoctor,
                        rawPhoto: rawPhoto,
                        isAktif: isAktif,
                        canBook: canBook,
                      ),
                      const SizedBox(height: 10),
                      _buildExpandedGlassCard(
                        flex: 20,
                        icon: Icons.access_time_filled_rounded,
                        title: 'Jadwal Shift Dokter',
                        child: Center(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: isAktif
                                  ? const Color(0xFFF0FDF4)
                                  : (canBook
                                  ? const Color(0xFFEFF6FF)
                                  : const Color(0xFFFEF2F2)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isAktif
                                    ? const Color(0xFFBBF7D0)
                                    : (canBook
                                    ? const Color(0xFFBFDBFE)
                                    : const Color(0xFFFECACA)),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isAktif
                                      ? Icons.check_circle_rounded
                                      : (canBook
                                      ? Icons.event_available_rounded
                                      : Icons.cancel_rounded),
                                  size: 16,
                                  color: isAktif
                                      ? const Color(0xFF16A34A)
                                      : (canBook
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFFB91C1C)),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    shiftText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isAktif
                                          ? const Color(0xFF15803D)
                                          : (canBook
                                          ? const Color(0xFF1D4ED8)
                                          : const Color(0xFFB91C1C)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildExpandedGlassCard(
                        flex: 38,
                        icon: Icons.medical_information_rounded,
                        title: 'Tentang Dokter',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Text(
                              deskripsiText.isNotEmpty
                                  ? deskripsiText
                                  : 'Spesialis berpengalaman dalam penanganan dan edukasi pasien diabetes secara menyeluruh.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.8,
                                color: Color(0xFF475569),
                                height: 1.38,
                              ),
                            ),
                            if (almamater.isNotEmpty ||
                                pengalaman.isNotEmpty ||
                                klinikUtama.isNotEmpty ||
                                sip.isNotEmpty ||
                                str.isNotEmpty) ...[
                              const Divider(
                                  height: 1, color: Color(0xFFE2E8F0)),
                              if (almamater.isNotEmpty)
                                _buildDetailMetaRow('Almamater', almamater),
                              if (pengalaman.isNotEmpty)
                                _buildDetailMetaRow(
                                    'Pengalaman', '$pengalaman Tahun'),
                              if (klinikUtama.isNotEmpty)
                                _buildDetailMetaRow(
                                    'Fasyankes Utama', klinikUtama),
                              if (sip.isNotEmpty)
                                _buildDetailMetaRow('No. SIP', sip),
                              if (str.isNotEmpty)
                                _buildDetailMetaRow('No. STR', str),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildExpandedGlassCard(
                        flex: 30,
                        icon: Icons.info_outline_rounded,
                        title: 'Alur Konsultasi',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildStepItem(
                              step: '1',
                              text:
                              'Pilih jam konsultasi yang tersedia sesuai jadwal dokter.',
                            ),
                            _buildStepItem(
                              step: '2',
                              text:
                              'Lampirkan hasil skrining mandiri Anda di ruang chat.',
                            ),
                            _buildStepItem(
                              step: '3',
                              text:
                              'Dapatkan saran medis & ringkasan hasil setelah sesi selesai.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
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
                gradient: canBook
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
                color: canBook ? null : const Color(0xFFE2E8F0),
                boxShadow: canBook
                    ? [
                  BoxShadow(
                    color: const Color(0xFF5B4AF4).withValues(alpha: 0.30),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
                    : [],
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: canBook
                    ? () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookingDokterPage(
                        doctor: effectiveDoctor,
                        namaUser: widget.namaUser,
                      ),
                    ),
                  );
                }
                    : null,
                icon: Icon(
                  canBook
                      ? (isAktif
                      ? Icons.chat_bubble_rounded
                      : Icons.calendar_month_rounded)
                      : Icons.block_rounded,
                  size: 17,
                  color: canBook ? Colors.white : const Color(0xFF64748B),
                ),
                label: Text(
                  canBook
                      ? (isAktif
                      ? 'Konsultasi Sekarang'
                      : 'Pilih Jadwal Konsultasi')
                      : 'Dokter Sedang Offline / Libur',
                  style: TextStyle(
                    color: canBook ? Colors.white : const Color(0xFF64748B),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailMetaRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        const Text(
          ': ',
          style: TextStyle(fontSize: 11.2, color: Color(0xFF64748B)),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStat({required IconData icon, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: const Color(0xFF5B4AF4)),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
      ],
    );
  }

  Widget _buildStepItem({required String step, required String text}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFEEF2FF), Color(0xFFDBEAFE)],
            ),
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF5B4AF4),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.3,
              color: Color(0xFF475569),
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailFrontWaveClipper extends CustomClipper<Path> {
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

class _DetailBackWaveClipper extends CustomClipper<Path> {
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

class _DetailHeaderDecorPainter extends CustomPainter {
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

class _DetailBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _DetailBackgroundPainter({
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
  bool shouldRepaint(covariant _DetailBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}