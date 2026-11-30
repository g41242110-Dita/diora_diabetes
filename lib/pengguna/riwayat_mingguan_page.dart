import 'dart:math' as math;
import 'package:flutter/material.dart';

class RiwayatMingguanPage extends StatefulWidget {
  final List<bool> isCompletedToday;

  const RiwayatMingguanPage({
    super.key,
    required this.isCompletedToday,
  });

  @override
  State<RiwayatMingguanPage> createState() => _RiwayatMingguanPageState();
}

class _RiwayatMingguanPageState extends State<RiwayatMingguanPage>
    with TickerProviderStateMixin {
  bool isExpanded = true;
  int? _expandedPastWeekIndex;

  late final AnimationController _bgAnimController;
  late final AnimationController _waveLoopController;
  late final AnimationController _pulseController;
  late final AnimationController _entryController;
  late final Animation<double> _cardFadeAnim;
  late final Animation<Offset> _cardSlideAnim;

  final List<String> _namaBulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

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
      duration: const Duration(milliseconds: 550),
    );

    _cardFadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );

    _cardSlideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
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

  String _getRentangMinggu(int weeksAgo) {
    DateTime now = DateTime.now().subtract(Duration(days: weeksAgo * 7));
    DateTime senin = now.subtract(Duration(days: now.weekday - 1));
    DateTime minggu = senin.add(const Duration(days: 6));

    String tglAwal = senin.day.toString();
    String tglAkhir = minggu.day.toString();
    String bulanAkhir = _namaBulan[minggu.month - 1];

    if (senin.month != minggu.month) {
      String bulanAwal = _namaBulan[senin.month - 1];
      return '$tglAwal $bulanAwal - $tglAkhir $bulanAkhir';
    }
    return '$tglAwal-$tglAkhir $bulanAkhir';
  }

  int _hitungTotalMingguIni() {
    int total = 0;
    for (bool done in widget.isCompletedToday) {
      if (done) total++;
    }
    return total;
  }

  String _getEvaluasiMingguan(int totalSelesai) {
    if (totalSelesai == 0) {
      return 'Belum ada target yang ditandai minggu ini. Cobalah selesaikan minimal 2 kebiasaan sehat hari ini untuk menjaga kestabilan gula darah.';
    } else if (totalSelesai <= 2) {
      return 'Langkah awal yang baik! Pertahankan rutinitas harianmu dan tingkatkan konsistensi hingga minimal 5 hari dalam seminggu.';
    } else {
      return 'Performa mingguanmu sangat baik! Kebiasaan sehat seperti jalan kaki dan membatasi gula membantu menjaga sensitivitas insulin.';
    }
  }

  Widget _buildWaveHeader(
      double topPadding,
      int totalSelesai,
      int persentaseMingguan,
      ) {
    return Stack(
      children: [
        ClipPath(
          clipper: _RiwayatBackWaveClipper(),
          child: Container(
            height: topPadding + 186,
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
          clipper: _RiwayatFrontWaveClipper(),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(16, topPadding, 16, 46),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF3B0066),
                  Color(0xFF5B4AF4),
                  Color(0xFF388BFF),
                ],
                stops: [0.0, 0.52, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _RiwayatHeaderDecorPainter(),
                    ),
                  ),
                ),
                Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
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
                              size: 20,
                              color: Colors.white,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        const Expanded(
                          child: Column(
                            children: [
                              Text(
                                'Riwayat Mingguan',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Rekap Konsistensi & Kebiasaan Sehat',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.26),
                            ),
                          ),
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.88, end: 1.16)
                                .animate(_pulseController),
                            child: const Icon(
                              Icons.insights_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.26),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildHeaderStat(
                            label: 'Target Tercapai',
                            value: '$totalSelesai / 28',
                            icon: Icons.check_circle_outline_rounded,
                          ),
                          Container(
                            height: 36,
                            width: 1,
                            color: Colors.white.withValues(alpha: 0.30),
                          ),
                          _buildHeaderStat(
                            label: 'Konsistensi',
                            value: '$persentaseMingguan%',
                            icon: Icons.trending_up_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final double topPadding = media.padding.top + 12;
    final double screenW = media.size.width;
    final double screenH = media.size.height;

    final int totalSelesai = _hitungTotalMingguIni();
    final int persentaseMingguan = ((totalSelesai / 28) * 100).round();
    final int todayWeekday = DateTime.now().weekday;

    return Scaffold(
      backgroundColor: const Color(0xFFEEF2FF),
      body: Stack(
        children: [
          AnimatedBuilder(
            animation:
            Listenable.merge([_bgAnimController, _waveLoopController]),
            builder: (context, child) {
              final double t = _bgAnimController.value;
              final double loop = _waveLoopController.value;

              final double dy1 = math.sin(t * math.pi * 2) * 30;
              final double dx1 = math.cos(t * math.pi) * 32;
              final double dy2 = math.cos(t * math.pi * 2) * 28;
              final double pulse = 0.90 + (math.sin(t * math.pi) * 0.25);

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
                    top: screenH * 0.46 + dy2,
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
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _RiwayatBackgroundPainter(
                          pulseProgress: t,
                          flowProgress: loop,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          Column(
            children: [
              _buildWaveHeader(
                topPadding,
                totalSelesai,
                persentaseMingguan,
              ),
              Expanded(
                child: FadeTransition(
                  opacity: _cardFadeAnim,
                  child: SlideTransition(
                    position: _cardSlideAnim,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.92)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E1B4B)
                                      .withValues(alpha: 0.055),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Grafik Pencapaian Harian',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEEF2FF),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Maks. 4/hari',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF5B4AF4),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.spaceAround,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _buildBarItem(
                                        'Sen',
                                        1,
                                        todayWeekday == 1 ? totalSelesai : 0,
                                        todayWeekday == 1),
                                    _buildBarItem(
                                        'Sel',
                                        2,
                                        todayWeekday == 2 ? totalSelesai : 0,
                                        todayWeekday == 2),
                                    _buildBarItem(
                                        'Rab',
                                        3,
                                        todayWeekday == 3 ? totalSelesai : 0,
                                        todayWeekday == 3),
                                    _buildBarItem(
                                        'Kam',
                                        4,
                                        todayWeekday == 4 ? totalSelesai : 0,
                                        todayWeekday == 4),
                                    _buildBarItem(
                                        'Jum',
                                        5,
                                        todayWeekday == 5 ? totalSelesai : 0,
                                        todayWeekday == 5),
                                    _buildBarItem(
                                        'Sab',
                                        6,
                                        todayWeekday == 6 ? totalSelesai : 0,
                                        todayWeekday == 6),
                                    _buildBarItem(
                                        'Min',
                                        7,
                                        todayWeekday == 7 ? totalSelesai : 0,
                                        todayWeekday == 7),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Detail Rincian Mingguan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: const Color(0xFF5B4AF4)
                                      .withValues(alpha: 0.35)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E1B4B)
                                      .withValues(alpha: 0.055),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                        Icons.calendar_today_rounded,
                                        size: 18,
                                        color: Color(0xFF5B4AF4)),
                                  ),
                                  title: Row(
                                    children: [
                                      const Text(
                                        'Minggu Ini',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _getRentangMinggu(0),
                                          style: const TextStyle(
                                              color: Color(0xFF64748B),
                                              fontSize: 12),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: Icon(
                                    isExpanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    color: const Color(0xFF5B4AF4),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      isExpanded = !isExpanded;
                                    });
                                  },
                                ),
                                if (isExpanded) ...[
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      children: [
                                        _buildRingkasanItem(
                                          icon: Icons.directions_walk_rounded,
                                          title: 'Jalan Kaki 30 Menit',
                                          count: widget.isCompletedToday[0]
                                              ? 1
                                              : 0,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildRingkasanItem(
                                          icon: Icons.no_drinks_rounded,
                                          title: 'Kurangi Minuman Manis',
                                          count: widget.isCompletedToday[1]
                                              ? 1
                                              : 0,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildRingkasanItem(
                                          icon: Icons.bedtime_rounded,
                                          title: 'Tidur Cukup 7 Jam',
                                          count: widget.isCompletedToday[2]
                                              ? 1
                                              : 0,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildRingkasanItem(
                                          icon: Icons.restaurant_rounded,
                                          title: 'Makan Sayur 3x Sehari',
                                          count: widget.isCompletedToday[3]
                                              ? 1
                                              : 0,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildPastWeekCard(
                            index: 1,
                            label: 'Minggu Lalu',
                            dateRange: _getRentangMinggu(1),
                          ),
                          const SizedBox(height: 12),
                          _buildPastWeekCard(
                            index: 2,
                            label: '2 Minggu Lalu',
                            dateRange: _getRentangMinggu(2),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: const Color(0xFFC7D2FE)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E1B4B)
                                      .withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                      Icons.health_and_safety_rounded,
                                      color: Color(0xFF5B4AF4),
                                      size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Evaluasi Pola Hidup Minggu Ini',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: Color(0xFF1E1B4B),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _getEvaluasiMingguan(totalSelesai),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF3730A3),
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStat({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Row(
      children: [
        Icon(icon, color: Colors.white, size: 22),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBarItem(String dayLabel, int dayNum, int count, bool isToday) {
    const double maxBarHeight = 76.0;
    final double barHeight = count == 0 ? 10.0 : (count / 4.0) * maxBarHeight;

    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: isToday ? const Color(0xFF5B4AF4) : const Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 22,
          height: barHeight,
          decoration: BoxDecoration(
            color: count > 0
                ? const Color(0xFF5B4AF4)
                : (isToday
                ? const Color(0xFFDbe4FF)
                : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
            border: isToday && count == 0
                ? Border.all(color: const Color(0xFF5B4AF4), width: 1.2)
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          dayLabel,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
            color: isToday ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Widget _buildPastWeekCard({
    required int index,
    required String label,
    required String dateRange,
  }) {
    final bool opened = _expandedPastWeekIndex == index;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.history_rounded,
                  size: 18, color: Color(0xFF64748B)),
            ),
            title: Row(
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dateRange,
                    style:
                    const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            trailing: Icon(
              opened
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: const Color(0xFF64748B),
            ),
            onTap: () {
              setState(() {
                _expandedPastWeekIndex = opened ? null : index;
              });
            },
          ),
          if (opened) ...[
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 18, color: Color(0xFF94A3B8)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tidak ada catatan aktivitas yang tersimpan pada periode minggu ini.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRingkasanItem({
    required IconData icon,
    required String title,
    required int count,
  }) {
    double progress = count / 7;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFF5B4AF4)),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 4,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor:
              const AlwaysStoppedAnimation<Color>(Color(0xFF5B4AF4)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$count/7',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
      ],
    );
  }
}

class _RiwayatFrontWaveClipper extends CustomClipper<Path> {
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

class _RiwayatBackWaveClipper extends CustomClipper<Path> {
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

class _RiwayatHeaderDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final ecgPath = Path()
      ..moveTo(size.width * 0.50, size.height * 0.22)
      ..lineTo(size.width * 0.62, size.height * 0.22)
      ..lineTo(size.width * 0.66, size.height * 0.10)
      ..lineTo(size.width * 0.71, size.height * 0.32)
      ..lineTo(size.width * 0.76, size.height * 0.16)
      ..lineTo(size.width * 0.80, size.height * 0.22)
      ..lineTo(size.width * 0.95, size.height * 0.22);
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

    drawPlus(Offset(size.width * 0.18, size.height * 0.20), 6);
    drawPlus(Offset(size.width * 0.88, size.height * 0.40), 5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RiwayatBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _RiwayatBackgroundPainter({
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
      final y1 = size.height * 0.32 +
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
      (0.06, 0.29, 12.0, const Color(0xFF5B4AF4), 'ring'),
      (0.94, 0.27, 10.0, const Color(0xFF388BFF), 'plus'),
      (0.05, 0.52, 8.5, const Color(0xFF818CF8), 'dot'),
      (0.95, 0.56, 13.0, const Color(0xFF5B4AF4), 'ring'),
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
  bool shouldRepaint(covariant _RiwayatBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}