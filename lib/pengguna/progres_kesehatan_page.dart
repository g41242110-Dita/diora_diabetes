import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'riwayat_mingguan_page.dart';

class ProgresKesehatanPage extends StatefulWidget {
  final String username;

  const ProgresKesehatanPage({
    super.key,
    required this.username,
  });

  @override
  State<ProgresKesehatanPage> createState() => _ProgresKesehatanPageState();
}

class _ProgresKesehatanPageState extends State<ProgresKesehatanPage>
    with TickerProviderStateMixin {
  bool _jalanKakiSelesai = false;
  bool _kurangiManisSelesai = false;
  bool _tidurCukupSelesai = false;
  bool _makanSayurSelesai = false;

  int? _gulaDarahHariIni;
  String _waktuCekGula = 'Puasa';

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

  final List<String> _namaHari = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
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
    _loadDataProgres();
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    _waveLoopController.dispose();
    _pulseController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProgresKesehatanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) {
      _loadDataProgres();
    }
  }

  String _getKey(String item) => '${widget.username}_$item';

  String _getTanggalId() {
    DateTime now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String _getUserId() {
    return FirebaseAuth.instance.currentUser?.uid ?? widget.username;
  }

  Future<void> _loadDataProgres() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _jalanKakiSelesai = prefs.getBool(_getKey('jalan_kaki')) ?? false;
      _kurangiManisSelesai = prefs.getBool(_getKey('kurangi_manis')) ?? false;
      _tidurCukupSelesai = prefs.getBool(_getKey('tidur_cukup')) ?? false;
      _makanSayurSelesai = prefs.getBool(_getKey('makan_sayur')) ?? false;

      final savedGula = prefs.getInt(_getKey('gula_darah'));
      _gulaDarahHariIni = (savedGula != null && savedGula > 0) ? savedGula : null;
      _waktuCekGula = prefs.getString(_getKey('waktu_cek_gula')) ?? 'Puasa';
    });

    try {
      final docId = '${_getUserId()}_${_getTanggalId()}';
      final doc = await FirebaseFirestore.instance
          .collection('health_progress')
          .doc(docId)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        setState(() {
          _jalanKakiSelesai = data['jalan_kaki'] ?? _jalanKakiSelesai;
          _kurangiManisSelesai = data['kurangi_manis'] ?? _kurangiManisSelesai;
          _tidurCukupSelesai = data['tidur_cukup'] ?? _tidurCukupSelesai;
          _makanSayurSelesai = data['makan_sayur'] ?? _makanSayurSelesai;
          if (data['gula_darah'] != null) {
            _gulaDarahHariIni = data['gula_darah'];
            _waktuCekGula = data['waktu_cek_gula'] ?? 'Puasa';
          }
        });
      }
    } catch (e) {
      debugPrint('Gagal memuat progres dari Firestore: $e');
    }
  }

  Future<void> _simpanDanSinkronkanKeCloud({
    bool? jalanKaki,
    bool? kurangiManis,
    bool? tidurCukup,
    bool? makanSayur,
    int? gulaDarah,
    String? waktuCek,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (jalanKaki != null) {
      _jalanKakiSelesai = jalanKaki;
      await prefs.setBool(_getKey('jalan_kaki'), jalanKaki);
    }
    if (kurangiManis != null) {
      _kurangiManisSelesai = kurangiManis;
      await prefs.setBool(_getKey('kurangi_manis'), kurangiManis);
    }
    if (tidurCukup != null) {
      _tidurCukupSelesai = tidurCukup;
      await prefs.setBool(_getKey('tidur_cukup'), tidurCukup);
    }
    if (makanSayur != null) {
      _makanSayurSelesai = makanSayur;
      await prefs.setBool(_getKey('makan_sayur'), makanSayur);
    }
    if (gulaDarah != null) {
      _gulaDarahHariIni = gulaDarah;
      await prefs.setInt(_getKey('gula_darah'), gulaDarah);
    }
    if (waktuCek != null) {
      _waktuCekGula = waktuCek;
      await prefs.setString(_getKey('waktu_cek_gula'), waktuCek);
    }

    setState(() {});

    try {
      final docId = '${_getUserId()}_${_getTanggalId()}';
      await FirebaseFirestore.instance.collection('health_progress').doc(docId).set({
        'user_id': _getUserId(),
        'username': widget.username,
        'tanggal': _getTanggalId(),
        'jalan_kaki': _jalanKakiSelesai,
        'kurangi_manis': _kurangiManisSelesai,
        'tidur_cukup': _tidurCukupSelesai,
        'makan_sayur': _makanSayurSelesai,
        'gula_darah': _gulaDarahHariIni,
        'waktu_cek_gula': _waktuCekGula,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Gagal menyimpan progres ke Firestore: $e');
    }
  }

  Future<void> _toggleStatus(String itemKey, bool currentValue) async {
    bool newValue = !currentValue;
    if (itemKey == 'jalan_kaki') {
      await _simpanDanSinkronkanKeCloud(jalanKaki: newValue);
    } else if (itemKey == 'kurangi_manis') {
      await _simpanDanSinkronkanKeCloud(kurangiManis: newValue);
    } else if (itemKey == 'tidur_cukup') {
      await _simpanDanSinkronkanKeCloud(tidurCukup: newValue);
    } else if (itemKey == 'makan_sayur') {
      await _simpanDanSinkronkanKeCloud(makanSayur: newValue);
    }
  }

  Future<void> _simpanGulaDarah(int nilai, String waktuCek) async {
    await _simpanDanSinkronkanKeCloud(gulaDarah: nilai, waktuCek: waktuCek);
  }

  int _hitungTotalTargetSelesai() {
    int total = 0;
    if (_jalanKakiSelesai) total++;
    if (_kurangiManisSelesai) total++;
    if (_tidurCukupSelesai) total++;
    if (_makanSayurSelesai) total++;
    return total;
  }

  String _getTanggalHariIni() {
    DateTime now = DateTime.now();
    String hari = _namaHari[now.weekday - 1];
    String tgl = now.day.toString().padLeft(2, '0');
    String bulan = _namaBulan[now.month - 1];

    return '$hari, $tgl $bulan';
  }

  String _getPesanMotivasi(int total) {
    if (total == 0) return 'Mulai 1 langkah sehat pertamamu hari ini!';
    if (total == 1) return 'Awal yang bagus! Teruskan kebiasaan baikmu.';
    if (total == 2) return 'Setengah jalan tercapai, tetap konsisten!';
    if (total == 3) return 'Tinggal 1 target lagi untuk hari yang sempurna!';
    return 'Luar biasa! Semua target sehat hari ini tercapai 🎉';
  }

  Map<String, dynamic> _getStatusGulaDarah(int nilai, String waktu) {
    if (waktu == 'Puasa') {
      if (nilai < 100) {
        return {'label': 'Normal', 'color': const Color(0xFF16A34A), 'bg': const Color(0xFFDCFCE7)};
      } else if (nilai <= 125) {
        return {'label': 'Prediabetes / Waspada', 'color': const Color(0xFFD97706), 'bg': const Color(0xFFFEF3C7)};
      } else {
        return {'label': 'Tinggi', 'color': const Color(0xFFDC2626), 'bg': const Color(0xFFFEE2E2)};
      }
    } else {
      if (nilai < 140) {
        return {'label': 'Normal', 'color': const Color(0xFF16A34A), 'bg': const Color(0xFFDCFCE7)};
      } else if (nilai <= 199) {
        return {'label': 'Waspada', 'color': const Color(0xFFD97706), 'bg': const Color(0xFFFEF3C7)};
      } else {
        return {'label': 'Tinggi', 'color': const Color(0xFFDC2626), 'bg': const Color(0xFFFEE2E2)};
      }
    }
  }

  void _tampilkanDialogInputGulaDarah() {
    final TextEditingController gulaController = TextEditingController(
      text: _gulaDarahHariIni != null ? _gulaDarahHariIni.toString() : '',
    );
    String selectedWaktu = _waktuCekGula;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text(
                'Catat Gula Darah',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Waktu Pengukuran:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Puasa', 'Sewaktu', '2 Jam PP'].map((waktu) {
                      final isSelected = selectedWaktu == waktu;
                      return ChoiceChip(
                        label: Text(
                          waktu,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : const Color(0xFF475569),
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: const Color(0xFF5B4AF4),
                        backgroundColor: const Color(0xFFF1F5F9),
                        onSelected: (_) {
                          setDialogState(() => selectedWaktu = waktu);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: gulaController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Kadar Gula Darah (mg/dL)',
                      hintText: 'Contoh: 98',
                      suffixText: 'mg/dL',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5B4AF4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    final parsed = int.tryParse(gulaController.text.trim());
                    if (parsed != null && parsed > 20 && parsed < 900) {
                      _simpanGulaDarah(parsed, selectedWaktu);
                      Navigator.pop(ctx);
                    }
                  },
                  child: const Text('Simpan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _navigateToRiwayatMingguan(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RiwayatMingguanPage(
          isCompletedToday: [
            _jalanKakiSelesai,
            _kurangiManisSelesai,
            _tidurCukupSelesai,
            _makanSayurSelesai,
          ],
        ),
      ),
    );
  }

  Widget _buildWaveHeader(
      double topPadding,
      int totalSelesai,
      double progressValue,
      int persenSelesai,
      ) {
    return Stack(
      children: [
        ClipPath(
          clipper: _ProgresBackWaveClipper(),
          child: Container(
            height: topPadding + 196,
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
          clipper: _ProgresFrontWaveClipper(),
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
                      painter: _ProgresHeaderDecorPainter(),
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
                                'Progres Kesehatan',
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
                                'Pantau Target Sehat Harianmu',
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
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Riwayat Mingguan',
                            icon: ScaleTransition(
                              scale: Tween<double>(begin: 0.88, end: 1.16)
                                  .animate(_pulseController),
                              child: const Icon(
                                Icons.bar_chart_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                            onPressed: () => _navigateToRiwayatMingguan(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.26),
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 60,
                            height: 60,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CircularProgressIndicator(
                                  value: progressValue,
                                  strokeWidth: 6.5,
                                  backgroundColor:
                                  Colors.white.withValues(alpha: 0.25),
                                  valueColor:
                                  const AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                                Center(
                                  child: Text(
                                    '$persenSelesai%',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$totalSelesai dari 4 Target Selesai',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _getTanggalHariIni(),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _getPesanMotivasi(totalSelesai),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white,
                                    height: 1.3,
                                  ),
                                ),
                              ],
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

    int totalSelesai = _hitungTotalTargetSelesai();
    double progressValue = totalSelesai / 4.0;
    int persenSelesai = (progressValue * 100).round();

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
                        painter: _ProgresBackgroundPainter(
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
                progressValue,
                persenSelesai,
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
                          _buildGulaDarahCard(),
                          const SizedBox(height: 18),
                          const Text(
                            'Target Kebiasaan Sehat Harian',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTargetCard(
                            iconData: Icons.directions_walk_rounded,
                            title: 'Jalan Kaki 30 Menit',
                            subtitle:
                            'Meningkatkan sensitivitas insulin & menstabilkan gula darah',
                            countText:
                            _jalanKakiSelesai ? '1/7 hari' : '0/7 hari',
                            isDone: _jalanKakiSelesai,
                            onTap: () =>
                                _toggleStatus('jalan_kaki', _jalanKakiSelesai),
                          ),
                          const SizedBox(height: 14),
                          _buildTargetCard(
                            iconData: Icons.no_drinks_rounded,
                            title: 'Kurangi Minuman Manis',
                            subtitle:
                            'Mencegah lonjakan glukosa darah secara drastis',
                            countText:
                            _kurangiManisSelesai ? '1/7 hari' : '0/7 hari',
                            isDone: _kurangiManisSelesai,
                            onTap: () => _toggleStatus(
                                'kurangi_manis', _kurangiManisSelesai),
                          ),
                          const SizedBox(height: 14),
                          _buildTargetCard(
                            iconData: Icons.bedtime_rounded,
                            title: 'Tidur Cukup 7 Jam',
                            subtitle:
                            'Menjaga keseimbangan hormon metabolisme tubuh',
                            countText:
                            _tidurCukupSelesai ? '1/7 hari' : '0/7 hari',
                            isDone: _tidurCukupSelesai,
                            onTap: () => _toggleStatus(
                                'tidur_cukup', _tidurCukupSelesai),
                          ),
                          const SizedBox(height: 14),
                          _buildTargetCard(
                            iconData: Icons.restaurant_rounded,
                            title: 'Makan Sayur 3x Sehari',
                            subtitle:
                            'Serat memperlambat penyerapan gula ke dalam darah',
                            countText:
                            _makanSayurSelesai ? '1/7 hari' : '0/7 hari',
                            isDone: _makanSayurSelesai,
                            onTap: () => _toggleStatus(
                                'makan_sayur', _makanSayurSelesai),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF8E1),
                              borderRadius: BorderRadius.circular(18),
                              border:
                              Border.all(color: const Color(0xFFFFECB3)),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.lightbulb_rounded,
                                    color: Color(0xFFF59E0B), size: 22),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tahukah Kamu?',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Berjalan kaki santai 10–15 menit setelah makan membantu otot menyerap glukosa lebih cepat.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF78350F),
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          InkWell(
                            onTap: () => _navigateToRiwayatMingguan(context),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 15),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.92)),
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
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                        Icons.calendar_month_rounded,
                                        size: 20,
                                        color: Color(0xFF5B4AF4)),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Riwayat & Evaluasi Mingguan',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        Text(
                                          'Lihat rekap pencapaian 7 hari terakhir',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded,
                                      color: Color(0xFF64748B)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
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

  Widget _buildGulaDarahCard() {
    final statusInfo = _gulaDarahHariIni != null
        ? _getStatusGulaDarah(_gulaDarahHariIni!, _waktuCekGula)
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.055),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.water_drop_rounded,
                color: Color(0xFFEF4444), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Catatan Gula Darah',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                if (_gulaDarahHariIni == null)
                  const Text(
                    'Belum ada catatan kadar gula hari ini',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  )
                else
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        '$_gulaDarahHariIni mg/dL',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        '($_waktuCekGula)',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusInfo!['bg'],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          statusInfo['label'],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: statusInfo['color'],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEEF2FF),
              foregroundColor: const Color(0xFF5B4AF4),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _tampilkanDialogInputGulaDarah,
            child: Text(
              _gulaDarahHariIni == null ? '+ Catat' : 'Ubah',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetCard({
    required IconData iconData,
    required String title,
    required String subtitle,
    required String countText,
    required bool isDone,
    required VoidCallback onTap,
  }) {
    int currentWeekday = DateTime.now().weekday;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.055),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDone
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  iconData,
                  color: isDone
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF5B4AF4),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  countText,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildDayItem('Senin',
                  isDone: currentWeekday == DateTime.monday && isDone,
                  isToday: currentWeekday == DateTime.monday),
              _buildDayItem('Selasa',
                  isDone: currentWeekday == DateTime.tuesday && isDone,
                  isToday: currentWeekday == DateTime.tuesday),
              _buildDayItem('Rabu',
                  isDone: currentWeekday == DateTime.wednesday && isDone,
                  isToday: currentWeekday == DateTime.wednesday),
              _buildDayItem('Kamis',
                  isDone: currentWeekday == DateTime.thursday && isDone,
                  isToday: currentWeekday == DateTime.thursday),
              _buildDayItem('Jumat',
                  isDone: currentWeekday == DateTime.friday && isDone,
                  isToday: currentWeekday == DateTime.friday),
              _buildDayItem('Sabtu',
                  isDone: currentWeekday == DateTime.saturday && isDone,
                  isToday: currentWeekday == DateTime.saturday),
              _buildDayItem('Minggu',
                  isDone: currentWeekday == DateTime.sunday && isDone,
                  isToday: currentWeekday == DateTime.sunday),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isDone
                    ? const Color(0xFF22C55E)
                    : const Color(0xFF5B4AF4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              onPressed: onTap,
              icon: Icon(
                  isDone
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: Colors.white,
                  size: 18),
              label: Text(
                isDone ? 'Selesai Hari Ini' : 'Tandai Selesai Hari Ini',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayItem(String day,
      {required bool isDone, bool isToday = false}) {
    return Column(
      children: [
        Text(
          day,
          style: TextStyle(
            fontSize: 11,
            color: isToday ? const Color(0xFF0F172A) : Colors.grey,
            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone
                ? const Color(0xFF5B4AF4)
                : (isToday ? const Color(0xFFEEF2FF) : Colors.grey.shade100),
            border: Border.all(
              color: isDone
                  ? const Color(0xFF5B4AF4)
                  : (isToday ? const Color(0xFF5B4AF4) : Colors.grey.shade300),
              width: 1.5,
            ),
          ),
          child: isDone
              ? const Icon(Icons.check, color: Colors.white, size: 16)
              : null,
        ),
      ],
    );
  }
}

class _ProgresFrontWaveClipper extends CustomClipper<Path> {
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

class _ProgresBackWaveClipper extends CustomClipper<Path> {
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

class _ProgresHeaderDecorPainter extends CustomPainter {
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

class _ProgresBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _ProgresBackgroundPainter({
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
  bool shouldRepaint(covariant _ProgresBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}