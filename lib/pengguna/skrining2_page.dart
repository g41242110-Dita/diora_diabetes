import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/diabetes_decision_tree.dart';
import 'hasil_skrining_page.dart';

class Skrining2Page extends StatefulWidget {
  final String nama;
  final String umur;
  final String jenisKelamin;

  const Skrining2Page({
    super.key,
    required this.nama,
    required this.umur,
    required this.jenisKelamin,
  });

  @override
  State<Skrining2Page> createState() => _Skrining2PageState();
}

class _Skrining2PageState extends State<Skrining2Page>
    with TickerProviderStateMixin {
  bool? seringHausBerlebihan;
  bool? seringBAKMalamHari;
  bool? cepatLapar;
  bool? penurunanBeratBadan;
  bool? lemasKurangBerenergi;
  bool? penglihatanKabur;
  bool? lukaSulitSembuh;
  bool? kesemutanNyeri;
  bool? infeksiBerulang;
  bool? riwayatKeluarga;
  bool? riwayatHipertensi;
  bool? jarangAktivitasFisik;
  bool? usiaDiatas40;
  bool? kolesterolTinggiObesitas;

  bool _isLoading = false;

  late AnimationController _bgAnimController;
  late AnimationController _waveLoopController;
  late AnimationController _pulseController;
  late AnimationController _entryController;
  late Animation<double> _cardFadeAnim;
  late Animation<Offset> _cardSlideAnim;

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

  int _answeredCount() {
    final answers = [
      seringHausBerlebihan,
      seringBAKMalamHari,
      cepatLapar,
      penurunanBeratBadan,
      lemasKurangBerenergi,
      penglihatanKabur,
      lukaSulitSembuh,
      kesemutanNyeri,
      infeksiBerulang,
      riwayatKeluarga,
      riwayatHipertensi,
      jarangAktivitasFisik,
      usiaDiatas40,
      kolesterolTinggiObesitas,
    ];
    return answers.where((e) => e != null).length;
  }

  Future<void> _showIncompleteWarningDialog(int answered, int total) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1E1B4B).withValues(alpha: 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 4.5,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF3B0066),
                        Color(0xFF5B4AF4),
                        Color(0xFF388BFF),
                      ],
                    ),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFFECACA),
                          ),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFDC2626),
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Pertanyaan Belum Lengkap',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mohon jawab semua 14 pertanyaan terlebih dahulu.\nBaru terjawab $answered dari $total pertanyaan.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF4F3CE8),
                                Color(0xFF5B4AF4),
                                Color(0xFF388BFF),
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text(
                              'Oke',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _prosesSkriningAI() async {
    final int answered = _answeredCount();
    if (answered < 14) {
      await _showIncompleteWarningDialog(answered, 14);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    int umurInt = int.tryParse(widget.umur) ?? 30;
    bool isMale = widget.jenisKelamin == 'Laki-laki';

    final hasilTree = await DiabetesDecisionTree.predictFromJson(
      umur: umurInt,
      isMale: isMale,
      seringBAK: seringBAKMalamHari!,
      seringHaus: seringHausBerlebihan!,
      turunBeratBadan: penurunanBeratBadan!,
      seringLemas: lemasKurangBerenergi!,
      seringLapar: cepatLapar!,
      infeksiJamur: infeksiBerulang!,
      penglihatanKabur: penglihatanKabur!,
      gatalGatal: false,
      mudahMarah: false,
      lukaSulitSembuh: lukaSulitSembuh!,
      kelemahanSebagianTubuh: false,
      kakuOtot: kesemutanNyeri!,
      rambutRontok: false,
      obesitas: kolesterolTinggiObesitas!,
    );

    final String hasilPrediksi = hasilTree.hasilPrediksi;
    final double akurasiModel = hasilTree.modelAccuracy;
    final double confidenceCabang = hasilTree.confidence;
    final bool isPositif = hasilPrediksi == "Positif Diabetes";

    String newDocId = '';
    final currentUser = FirebaseAuth.instance.currentUser;

    try {
      var docRef = await FirebaseFirestore.instance
          .collection('screening_results')
          .add({
        'userId': currentUser?.uid,
        'email': currentUser?.email,
        'nama': widget.nama,
        'umur': umurInt,
        'jenisKelamin': widget.jenisKelamin,
        'seringHausBerlebihan': seringHausBerlebihan,
        'seringBAKMalamHari': seringBAKMalamHari,
        'cepatLapar': cepatLapar,
        'penurunanBeratBadan': penurunanBeratBadan,
        'lemasKurangBerenergi': lemasKurangBerenergi,
        'penglihatanKabur': penglihatanKabur,
        'lukaSulitSembuh': lukaSulitSembuh,
        'kesemutanNyeri': kesemutanNyeri,
        'infeksiBerulang': infeksiBerulang,
        'riwayatKeluarga': riwayatKeluarga,
        'riwayatHipertensi': riwayatHipertensi,
        'jarangAktivitasFisik': jarangAktivitasFisik,
        'usiaDiatas40': usiaDiatas40,
        'kolesterolTinggiObesitas': kolesterolTinggiObesitas,
        'hasilPrediksi': hasilPrediksi,
        'akurasiModel': akurasiModel,
        'confidenceCabang': confidenceCabang,
        'metode': 'Decision Tree (JSON)',
        'waktuSkrining': FieldValue.serverTimestamp(),
      });
      newDocId = docRef.id;
    } catch (e) {
      debugPrint("Gagal simpan Firestore: $e");
    }

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    var answersTableData = [
      {
        'q': 'Apakah Anda sering merasa haus berlebihan (Polidipsia)?',
        'a': seringHausBerlebihan! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering buang air kecil terutama di malam hari (Poliuria)?',
        'a': seringBAKMalamHari! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering merasa cepat lapar meski sudah makan (Polifagia)?',
        'a': cepatLapar! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda mengalami penurunan berat badan drastis tanpa alasan jelas?',
        'a': penurunanBeratBadan! ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah Anda sering merasa lelah, lemas, dan kurang berenergi?',
        'a': lemasKurangBerenergi! ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah penglihatan Anda sering kabur atau berbayang?',
        'a': penglihatanKabur! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah luka atau lecet pada tubuh Anda membutuhkan waktu sangat lama untuk sembuh?',
        'a': lukaSulitSembuh! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering mengalami kesemutan, mati rasa, atau nyeri pada tangan/kaki?',
        'a': kesemutanNyeri! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering mengalami infeksi berulang (kulit, gusi, atau saluran kemih)?',
        'a': infeksiBerulang! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah ada anggota keluarga kandung (orang tua/saudara) yang menderita diabetes?',
        'a': riwayatKeluarga! ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah Anda memiliki riwayat tekanan darah tinggi (Hipertensi)?',
        'a': riwayatHipertensi! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda jarang melakukan aktivitas fisik atau olahraga (gaya hidup sedenter)?',
        'a': jarangAktivitasFisik! ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah usia Anda saat ini di atas 40 tahun?',
        'a': usiaDiatas40! ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda pernah terdiagnosa kadar kolesterol tinggi atau obesitas?',
        'a': kolesterolTinggiObesitas! ? 'Ya' : 'Tidak'
      },
    ];

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => HasilSkriningPage(
          docId: newDocId,
          nama: widget.nama,
          umur: widget.umur,
          jenisKelamin: widget.jenisKelamin,
          isPositif: isPositif,
          tableData: answersTableData,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final double topPadding = media.padding.top + 12;
    final double screenW = media.size.width;
    final double screenH = media.size.height;

    return Scaffold(
      backgroundColor: const Color(0xFFEEF2FF),
      body: Stack(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_bgAnimController, _waveLoopController]),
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
                              const Color(0xFF5B4AF4).withValues(alpha: 0.36),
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
                              const Color(0xFF388BFF).withValues(alpha: 0.36),
                              const Color(0xFF388BFF).withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: screenH * 0.02 - dy1 * 0.8,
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
                              const Color(0xFF8B5CF6).withValues(alpha: 0.28),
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
                        painter: _Skrining2BackgroundPainter(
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
              _buildWaveHeader(topPadding),
              Expanded(
                child: FadeTransition(
                  opacity: _cardFadeAnim,
                  child: SlideTransition(
                    position: _cardSlideAnim,
                    child: ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  width: 1.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF1E1B4B)
                                        .withValues(alpha: 0.07),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 4.5,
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
                                    padding: const EdgeInsets.fromLTRB(
                                        18, 16, 18, 16),
                                    child: Row(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        ScaleTransition(
                                          scale: Tween<double>(
                                              begin: 0.92, end: 1.08)
                                              .animate(
                                            CurvedAnimation(
                                              parent: _pulseController,
                                              curve: Curves.easeInOut,
                                            ),
                                          ),
                                          child: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0xFFEEF2FF),
                                                  Color(0xFFDBEAFE)
                                                ],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                              borderRadius:
                                              BorderRadius.circular(14),
                                              border: Border.all(
                                                color: const Color(0xFFC7D2FE),
                                                width: 1,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.fact_check_rounded,
                                              color: Color(0xFF5B4AF4),
                                              size: 22,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '14 Indikator Gejala & Faktor Risiko',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              const Text(
                                                'Jawablah seluruh 14 pertanyaan di bawah ini sesuai kondisi yang kamu rasakan.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF64748B),
                                                  height: 1.35,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Container(
                                                padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFEEF2FF),
                                                  borderRadius:
                                                  BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  'Terjawab: ${_answeredCount()}/14',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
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
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildQuestionCard(
                          number: 1,
                          question:
                          "Apakah Anda sering merasa haus berlebihan (Polidipsia)?",
                          value: seringHausBerlebihan,
                          onChanged: (val) =>
                              setState(() => seringHausBerlebihan = val),
                        ),
                        _buildQuestionCard(
                          number: 2,
                          question:
                          "Apakah Anda sering buang air kecil terutama di malam hari (Poliuria)?",
                          value: seringBAKMalamHari,
                          onChanged: (val) =>
                              setState(() => seringBAKMalamHari = val),
                        ),
                        _buildQuestionCard(
                          number: 3,
                          question:
                          "Apakah Anda sering merasa cepat lapar meski sudah makan (Polifagia)?",
                          value: cepatLapar,
                          onChanged: (val) => setState(() => cepatLapar = val),
                        ),
                        _buildQuestionCard(
                          number: 4,
                          question:
                          "Apakah Anda mengalami penurunan berat badan drastis tanpa alasan jelas?",
                          value: penurunanBeratBadan,
                          onChanged: (val) =>
                              setState(() => penurunanBeratBadan = val),
                        ),
                        _buildQuestionCard(
                          number: 5,
                          question:
                          "Apakah Anda sering merasa lelah, lemas, dan kurang berenergi?",
                          value: lemasKurangBerenergi,
                          onChanged: (val) =>
                              setState(() => lemasKurangBerenergi = val),
                        ),
                        _buildQuestionCard(
                          number: 6,
                          question:
                          "Apakah penglihatan Anda sering kabur atau berbayang?",
                          value: penglihatanKabur,
                          onChanged: (val) =>
                              setState(() => penglihatanKabur = val),
                        ),
                        _buildQuestionCard(
                          number: 7,
                          question:
                          "Apakah luka atau lecet pada tubuh Anda membutuhkan waktu sangat lama untuk sembuh?",
                          value: lukaSulitSembuh,
                          onChanged: (val) =>
                              setState(() => lukaSulitSembuh = val),
                        ),
                        _buildQuestionCard(
                          number: 8,
                          question:
                          "Apakah Anda sering mengalami kesemutan, mati rasa, atau nyeri pada tangan/kaki?",
                          value: kesemutanNyeri,
                          onChanged: (val) =>
                              setState(() => kesemutanNyeri = val),
                        ),
                        _buildQuestionCard(
                          number: 9,
                          question:
                          "Apakah Anda sering mengalami infeksi berulang (kulit, gusi, atau saluran kemih)?",
                          value: infeksiBerulang,
                          onChanged: (val) =>
                              setState(() => infeksiBerulang = val),
                        ),
                        _buildQuestionCard(
                          number: 10,
                          question:
                          "Apakah ada anggota keluarga kandung (orang tua/saudara) yang menderita diabetes?",
                          value: riwayatKeluarga,
                          onChanged: (val) =>
                              setState(() => riwayatKeluarga = val),
                        ),
                        _buildQuestionCard(
                          number: 11,
                          question:
                          "Apakah Anda memiliki riwayat tekanan darah tinggi (Hipertensi)?",
                          value: riwayatHipertensi,
                          onChanged: (val) =>
                              setState(() => riwayatHipertensi = val),
                        ),
                        _buildQuestionCard(
                          number: 12,
                          question:
                          "Apakah Anda jarang melakukan aktivitas fisik atau olahraga (gaya hidup sedenter)?",
                          value: jarangAktivitasFisik,
                          onChanged: (val) =>
                              setState(() => jarangAktivitasFisik = val),
                        ),
                        _buildQuestionCard(
                          number: 13,
                          question: "Apakah usia Anda saat ini di atas 40 tahun?",
                          value: usiaDiatas40,
                          onChanged: (val) =>
                              setState(() => usiaDiatas40 = val),
                        ),
                        _buildQuestionCard(
                          number: 14,
                          question:
                          "Apakah Anda pernah terdiagnosa kadar kolesterol tinggi atau obesitas?",
                          value: kolesterolTinggiObesitas,
                          onChanged: (val) =>
                              setState(() => kolesterolTinggiObesitas = val),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF4F3CE8),
                                Color(0xFF5B4AF4),
                                Color(0xFF388BFF),
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF5B4AF4)
                                    .withValues(alpha: 0.30),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            onPressed: _isLoading ? null : _prosesSkriningAI,
                            child: _isLoading
                                ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                                : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Cek Hasil Skrining',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildWaveHeader(double topPadding) {
    return Stack(
      children: [
        ClipPath(
          clipper: _Skrining2BackWaveClipper(),
          child: Container(
            height: topPadding + 134,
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
          clipper: _Skrining2FrontWaveClipper(),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(16, topPadding, 16, 48),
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
                      painter: _Skrining2HeaderDecorPainter(),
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
                                'Skrining Gejala Diabetes',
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
                                'Deteksi Dini Risiko Kesehatan',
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
                              Icons.monitor_heart_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.24),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.5),
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.check_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Data Diri',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: const LinearProgressIndicator(
                                value: 1.0,
                                minHeight: 5,
                                backgroundColor: Color(0x3DFFFFFF),
                                valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text(
                                '2',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF5B4AF4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Gejala',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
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

  Widget _buildQuestionCard({
    required int number,
    required String question,
    required bool? value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(
          color: value != null
              ? const Color(0xFF5B4AF4).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.90),
          width: 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF5B4AF4),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  question,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildAnswerChip(
                  label: 'Ya',
                  selected: value == true,
                  onTap: () => onChanged(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildAnswerChip(
                  label: 'Tidak',
                  selected: value == false,
                  onTap: () => onChanged(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
            colors: [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
              : null,
          color: selected ? null : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF5B4AF4) : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1.1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 17,
              color: selected
                  ? const Color(0xFF5B4AF4)
                  : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected
                    ? const Color(0xFF5B4AF4)
                    : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Skrining2FrontWaveClipper extends CustomClipper<Path> {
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

class _Skrining2BackWaveClipper extends CustomClipper<Path> {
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

class _Skrining2HeaderDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final ecgPath = Path()
      ..moveTo(size.width * 0.50, size.height * 0.30)
      ..lineTo(size.width * 0.62, size.height * 0.30)
      ..lineTo(size.width * 0.66, size.height * 0.14)
      ..lineTo(size.width * 0.71, size.height * 0.44)
      ..lineTo(size.width * 0.76, size.height * 0.22)
      ..lineTo(size.width * 0.80, size.height * 0.30)
      ..lineTo(size.width * 0.95, size.height * 0.30);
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

    drawPlus(Offset(size.width * 0.18, size.height * 0.28), 6);
    drawPlus(Offset(size.width * 0.88, size.height * 0.54), 5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Skrining2BackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _Skrining2BackgroundPainter({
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
  bool shouldRepaint(covariant _Skrining2BackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}