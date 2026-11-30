import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class HasilSkriningPage extends StatefulWidget {
  final String docId;
  final String nama;
  final String umur;
  final String jenisKelamin;
  final bool isPositif;
  final List<dynamic> tableData;

  const HasilSkriningPage({
    super.key,
    this.docId = '',
    this.nama = '',
    this.umur = '',
    this.jenisKelamin = '',
    this.isPositif = true,
    this.tableData = const [],
  });

  @override
  State<HasilSkriningPage> createState() => _HasilSkriningPageState();
}

class _HasilSkriningPageState extends State<HasilSkriningPage>
    with TickerProviderStateMixin {
  late List<dynamic> _finalTableData;
  late String _nama;
  late String _umur;
  late String _jenisKelamin;
  late bool _isPositif;
  late String _docId;
  bool _isLoadingFirestore = false;

  late AnimationController _bgAnimController;
  late AnimationController _waveLoopController;
  late AnimationController _pulseController;
  late AnimationController _entryController;
  late Animation<double> _cardFadeAnim;
  late Animation<Offset> _cardSlideAnim;

  @override
  void initState() {
    super.initState();
    _nama = widget.nama;
    _umur = widget.umur;
    _jenisKelamin = widget.jenisKelamin;
    _isPositif = widget.isPositif;
    _docId = widget.docId;
    _finalTableData = widget.tableData;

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

    if (_nama.isEmpty || _finalTableData.isEmpty) {
      _fetchLatestFromFirestore();
    }
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    _waveLoopController.dispose();
    _pulseController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  DateTime? _extractScreeningDateTime(Map<String, dynamic> data) {
    final raw = data['waktuSkrining'] ?? data['timestamp'] ?? data['created_at'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  Future<void> _fetchLatestFromFirestore() async {
    setState(() {
      _isLoadingFirestore = true;
    });

    try {
      if (_docId.isNotEmpty) {
        var docSnap = await FirebaseFirestore.instance
            .collection('screening_results')
            .doc(_docId)
            .get();
        if (docSnap.exists) {
          _populateDataFromDoc(docSnap.data() as Map<String, dynamic>);
          if (mounted) {
            setState(() {
              _isLoadingFirestore = false;
            });
          }
          return;
        }
      }

      final authUser = FirebaseAuth.instance.currentUser;
      final String? uid = authUser?.uid.trim();
      final String? email = authUser?.email?.trim().toLowerCase();

      final queryAll = await FirebaseFirestore.instance
          .collection('screening_results')
          .get();

      if (queryAll.docs.isNotEmpty) {
        final byAccount = queryAll.docs.where((doc) {
          final data = doc.data();
          final docUid =
          (data['userId'] ?? data['user_id'] ?? '').toString().trim();
          final docEmail = (data['email'] ?? '').toString().trim().toLowerCase();

          if (uid != null && uid.isNotEmpty && docUid == uid) {
            return true;
          }
          if (email != null && email.isNotEmpty && docEmail == email) {
            return true;
          }
          return false;
        }).toList();

        var candidateDocs = byAccount;
        if (candidateDocs.isEmpty) {
          candidateDocs = queryAll.docs.toList();
        }

        candidateDocs.sort((a, b) {
          final dtA = _extractScreeningDateTime(a.data());
          final dtB = _extractScreeningDateTime(b.data());
          if (dtA != null && dtB != null) {
            return dtB.compareTo(dtA);
          }
          if (dtA != null) return -1;
          if (dtB != null) return 1;
          return 0;
        });

        final latestDoc = candidateDocs.first;
        _docId = latestDoc.id;
        _populateDataFromDoc(latestDoc.data());
      }
    } catch (e) {
      debugPrint("Gagal load Firestore: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFirestore = false;
        });
      }
    }
  }

  void _populateDataFromDoc(Map<String, dynamic> data) {
    _nama = (data['nama'] ?? 'Pengguna').toString();
    _umur = (data['umur'] ?? data['usia'] ?? '22').toString();
    _jenisKelamin =
        (data['jenisKelamin'] ?? data['gender'] ?? 'Perempuan').toString();
    final String hasilStr = (data['hasilPrediksi'] ??
        data['hasilprediksi'] ??
        data['hasillprediksi'] ??
        data['statusEvaluasi'] ??
        '')
        .toString();
    _isPositif =
        hasilStr == 'Positif Diabetes' || hasilStr.toLowerCase().contains('tinggi');

    bool readBool(List<String> keys) {
      for (final k in keys) {
        if (data.containsKey(k)) {
          return data[k] == true;
        }
      }
      return false;
    }

    _finalTableData = [
      {
        'q': 'Apakah Anda sering merasa haus berlebihan (Polidipsia)?',
        'a': readBool(['seringHausBerlebihan', 'seringHaus']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering buang air kecil terutama di malam hari (Poliuria)?',
        'a': readBool(['seringBAKMalamHari', 'seringBAK']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering merasa cepat lapar meski sudah makan (Polifagia)?',
        'a': readBool(['cepatLapar', 'seringLapar']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda mengalami penurunan berat badan drastis tanpa alasan jelas?',
        'a': readBool(['penurunanBeratBadan', 'turunBeratBadan'])
            ? 'Ya'
            : 'Tidak'
      },
      {
        'q': 'Apakah Anda sering merasa lelah, lemas, dan kurang berenergi?',
        'a': readBool(['lemasKurangBerenergi', 'seringLemas']) ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah penglihatan Anda sering kabur atau berbayang?',
        'a': readBool(['penglihatanKabur']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah luka atau lecet pada tubuh Anda membutuhkan waktu sangat lama untuk sembuh?',
        'a': readBool(['lukaSulitSembuh']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering mengalami kesemutan, mati rasa, atau nyeri pada tangan/kaki?',
        'a': readBool(['kesemutanNyeri', 'kakuOtot']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda sering mengalami infeksi berulang (kulit, gusi, atau saluran kemih)?',
        'a': readBool(['infeksiBerulang', 'infeksiJamur']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah ada anggota keluarga kandung (orang tua/saudara) yang menderita diabetes?',
        'a': readBool(['riwayatKeluarga']) ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah Anda memiliki riwayat tekanan darah tinggi (Hipertensi)?',
        'a': readBool(['riwayatHipertensi']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda jarang melakukan aktivitas fisik atau olahraga (gaya hidup sedenter)?',
        'a': readBool(['jarangAktivitasFisik']) ? 'Ya' : 'Tidak'
      },
      {
        'q': 'Apakah usia Anda saat ini di atas 40 tahun?',
        'a': readBool(['usiaDiatas40']) ? 'Ya' : 'Tidak'
      },
      {
        'q':
        'Apakah Anda pernah terdiagnosa kadar kolesterol tinggi atau obesitas?',
        'a': readBool(['kolesterolTinggiObesitas', 'obesitas']) ? 'Ya' : 'Tidak'
      },
    ];
  }

  Future<Uint8List> _generatePdf() async {
    final pdf = pw.Document();
    final DateTime now = DateTime.now();
    final String tanggal =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final String jam =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final String cleanId = _docId.length > 8
        ? _docId.substring(0, 8).toUpperCase()
        : _docId.toUpperCase();
    final String noRekamMedis = _docId.isNotEmpty
        ? cleanId
        : 'SKR-${now.millisecondsSinceEpoch.toString().substring(5)}';

    final String statusStr =
    _isPositif ? 'RISIKO TINGGI (POSITIF)' : 'RISIKO RENDAH (NEGATIF)';

    final String ringkasanText = _isPositif
        ? 'Berdasarkan evaluasi indikator medis, Anda teridentifikasi memiliki potensi tinggi risiko diabetes. Disarankan segera berkonsultasi ke fasilitas kesehatan.'
        : 'Berdasarkan evaluasi indikator medis, Anda berada pada kategori risiko rendah diabetes. Tetap pertahankan pola hidup sehat.';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DIORA HEALTHCARE',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#6679F4'),
                      ),
                    ),
                    pw.Text(
                      'Layanan Skrining Mandiri & Edukasi Diabetes Digital',
                      style: const pw.TextStyle(
                          fontSize: 9, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('No. Dokumen: $noRekamMedis',
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Tanggal Cetak: $tanggal',
                        style: const pw.TextStyle(
                            fontSize: 8.5, color: PdfColors.grey700)),
                    pw.Text('Pukul: $jam WIB',
                        style: const pw.TextStyle(
                            fontSize: 8.5, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(thickness: 1.5, color: PdfColor.fromHex('#6679F4')),
            pw.SizedBox(height: 10),
            pw.Center(
              child: pw.Text(
                'LAPORAN RESMI HASIL SKRINING RISIKO DIABETES',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                      color: PdfColors.grey50,
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('DATA PASIEN / PENGGUNA',
                            style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
                        pw.SizedBox(height: 6),
                        pw.Text('Nama Lengkap : $_nama',
                            style: const pw.TextStyle(fontSize: 9)),
                        pw.Text('Usia Pasien   : $_umur Tahun',
                            style: const pw.TextStyle(fontSize: 9)),
                        pw.Text('Jenis Kelamin : $_jenisKelamin',
                            style: const pw.TextStyle(fontSize: 9)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                      color: PdfColors.grey50,
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('RINGKASAN EVALUASI',
                            style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
                        pw.SizedBox(height: 6),
                        pw.Text(ringkasanText,
                            style: const pw.TextStyle(
                                fontSize: 8.5, height: 1.3)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Container(
              width: double.infinity,
              padding:
              const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: pw.BoxDecoration(
                color: _isPositif
                    ? PdfColor.fromHex('#FFEBEE')
                    : PdfColor.fromHex('#E8F5E9'),
                border: pw.Border.all(
                  color: _isPositif ? PdfColors.red300 : PdfColors.green300,
                ),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Center(
                child: pw.Text(
                  'STATUS EVALUASI: $statusStr',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                    color: _isPositif ? PdfColors.red900 : PdfColors.green900,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Text('Detail Jawaban Indikator Skrining:',
                style:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.5),
                1: pw.FlexColumnWidth(3.8),
                2: pw.FlexColumnWidth(1.0),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('No',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold, fontSize: 9)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('Pertanyaan Skrining',
                          style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold, fontSize: 9)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('Jawaban',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold, fontSize: 9)),
                    ),
                  ],
                ),
                ..._finalTableData.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final item = entry.value;
                  final String qText = ((item is Map) ? (item['q'] ?? '') : '')
                      .toString()
                      .replaceAll(RegExp(r'^\d+\.\s*'), '');
                  final String ansText =
                  ((item is Map) ? (item['a'] ?? '') : '').toString();

                  return pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text('$idx',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 8.5)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(qText,
                            style: const pw.TextStyle(fontSize: 8.5)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          ansText,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: (ansText == 'Ya' || ansText == 'Iya')
                                ? PdfColors.red700
                                : PdfColors.green700,
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey50,
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Rekomendasi Medis:',
                            style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
                        pw.SizedBox(height: 4),
                        if (_isPositif) ...[
                          pw.Text(
                              '• Lakukan pemeriksaan kadar gula darah puasa & 2 jam PP',
                              style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                              '• Konsultasikan tes HbA1c dengan dokter spesialis',
                              style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                              '• Kurangi konsumsi glukosa dan lakukan diet sehat teratur',
                              style: const pw.TextStyle(fontSize: 8)),
                        ] else ...[
                          pw.Text(
                              '• Pertahankan pola makan gizi seimbang dan serat tinggi',
                              style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                              '• Rutin melakukan aktivitas fisik/olahraga minimal 30 menit/hari',
                              style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                              '• Lakukan pemeriksaan gula darah berkala 6 bulan sekali',
                              style: const pw.TextStyle(fontSize: 8)),
                        ]
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text('Terverifikasi Digital',
                            style: const pw.TextStyle(
                                fontSize: 8, color: PdfColors.grey700)),
                        pw.SizedBox(height: 16),
                        pw.Text('[ DIORA SYSTEM ]',
                            style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#6679F4'))),
                        pw.SizedBox(height: 4),
                        pw.Text('Validasi Otomatis',
                            style: const pw.TextStyle(
                                fontSize: 7.5, color: PdfColors.grey600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#ECEEFE'),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Catatan Penting: Hasil skrining ini dibuat secara otomatis oleh sistem Diora sebagai langkah deteksi awal. Laporan ini bukan merupakan bukti diagnosis medis mutlak. Harap konsultasikan ke fasilitas medis profesional.',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.black),
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  Future<void> _kirimPdfLangsung() async {
    try {
      final Uint8List pdfBytes = await _generatePdf();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'Laporan_Skrining_Diabetes_$_nama.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF: $e')),
        );
      }
    }
  }

  Widget _buildRealReportCard({
    required String title,
    List<String>? lines,
    String? bodyText,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFF8FAFC),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 9.5,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          if (lines != null)
            ...lines.map((l) => Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(l,
                  style: const TextStyle(
                      fontSize: 9, color: Color(0xFF334155))),
            )),
          if (bodyText != null)
            Text(
              bodyText,
              style: const TextStyle(
                fontSize: 8.5,
                height: 1.3,
                color: Color(0xFF334155),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRealTable(List<dynamic> tableData) {
    return Table(
      border: TableBorder.all(color: const Color(0xFFE2E8F0), width: 0.7),
      columnWidths: const {
        0: FlexColumnWidth(0.5),
        1: FlexColumnWidth(3.8),
        2: FlexColumnWidth(1.0),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Color(0xFFEEF2FF)),
          children: const [
            Padding(
              padding: EdgeInsets.all(6),
              child: Text(
                'No',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 9,
                  color: Color(0xFF1E1B4B),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(6),
              child: Text(
                'Pertanyaan Skrining',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 9,
                  color: Color(0xFF1E1B4B),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(6),
              child: Text(
                'Jawaban',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 9,
                  color: Color(0xFF1E1B4B),
                ),
              ),
            ),
          ],
        ),
        ...tableData.asMap().entries.map((entry) {
          final idx = entry.key + 1;
          final item = entry.value;
          final String qText = ((item is Map) ? (item['q'] ?? '') : '')
              .toString()
              .replaceAll(RegExp(r'^\d+\.\s*'), '');
          final String ansText =
          ((item is Map) ? (item['a'] ?? '') : '').toString();

          return TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text('$idx',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 8.5, color: Color(0xFF334155))),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(qText,
                    style: const TextStyle(
                        fontSize: 8.5, color: Color(0xFF334155))),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  ansText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: (ansText == 'Ya' || ansText == 'Iya')
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildWaveHeader(double topPadding) {
    return Stack(
      children: [
        ClipPath(
          clipper: _HasilBackWaveClipper(),
          child: Container(
            height: topPadding + 114,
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
          clipper: _HasilFrontWaveClipper(),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(16, topPadding, 16, 40),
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
                      painter: _HasilHeaderDecorPainter(),
                    ),
                  ),
                ),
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
                            'Laporan Hasil Skrining',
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
                            'Evaluasi Risiko Diabetes Diora',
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

    if (_isLoadingFirestore) {
      return Scaffold(
        backgroundColor: const Color(0xFFEEF2FF),
        body: Column(
          children: [
            _buildWaveHeader(topPadding),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF5B4AF4)),
              ),
            ),
          ],
        ),
      );
    }

    final DateTime now = DateTime.now();
    final String jamSkrining =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final String tanggalSkrining =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';

    final String displayDocId = _docId.length > 8
        ? _docId.substring(0, 8).toUpperCase()
        : _docId.toUpperCase();
    final String noDoc = _docId.isNotEmpty
        ? displayDocId
        : 'SKR-${now.millisecondsSinceEpoch.toString().substring(6)}';

    final Color statusColor =
    _isPositif ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4);
    final Color textColor =
    _isPositif ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
    final Color borderColor =
    _isPositif ? const Color(0xFFFCA5A5) : const Color(0xFF86EFAC);

    final String statusText =
    _isPositif ? 'RISIKO TINGGI (POSITIF)' : 'RISIKO RENDAH (NEGATIF)';

    final String ringkasanText = _isPositif
        ? 'Berdasarkan evaluasi indikator medis, Anda memiliki potensi tinggi mengalami risiko diabetes. Disarankan segera berkonsultasi ke dokter.'
        : 'Berdasarkan evaluasi indikator medis, Anda memiliki kemungkinan rendah mengalami diabetes. Tetap pertahankan pola hidup sehat.';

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
                        painter: _HasilBackgroundPainter(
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
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                  child: FadeTransition(
                    opacity: _cardFadeAnim,
                    child: SlideTransition(
                      position: _cardSlideAnim,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E1B4B)
                                      .withValues(alpha: 0.08),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.94),
                                width: 1.6,
                              ),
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
                                  padding:
                                  const EdgeInsets.fromLTRB(14, 18, 14, 20),
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                const EdgeInsets.all(7),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFEEF2FF),
                                                  borderRadius:
                                                  BorderRadius.circular(10),
                                                ),
                                                child: const Icon(
                                                    Icons.local_hospital_rounded,
                                                    color: Color(0xFF5B4AF4),
                                                    size: 22),
                                              ),
                                              const SizedBox(width: 8),
                                              const Column(
                                                crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'DIORA HEALTHCARE',
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                      FontWeight.w900,
                                                      color: Color(0xFF5B4AF4),
                                                      letterSpacing: 0.3,
                                                    ),
                                                  ),
                                                  Text(
                                                    'Layanan Skrining Digital',
                                                    style: TextStyle(
                                                        fontSize: 8.5,
                                                        color:
                                                        Color(0xFF64748B)),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Column(
                                              crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  'No: $noDoc',
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                      fontSize: 9,
                                                      fontWeight:
                                                      FontWeight.bold,
                                                      color: Color(0xFF1E293B)),
                                                ),
                                                Text(
                                                  tanggalSkrining,
                                                  style: const TextStyle(
                                                      fontSize: 8.5,
                                                      color: Color(0xFF64748B)),
                                                ),
                                                Text(
                                                  '$jamSkrining WIB',
                                                  style: const TextStyle(
                                                      fontSize: 8.5,
                                                      color: Color(0xFF64748B)),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Column(
                                        children: [
                                          Container(
                                              height: 2,
                                              color: const Color(0xFF5B4AF4)),
                                          const SizedBox(height: 2),
                                          Container(
                                              height: 0.8,
                                              color: const Color(0xFF94A3B8)),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      const Center(
                                        child: Text(
                                          'LAPORAN RESMI HASIL SKRINING DIABETES',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0F172A),
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Row(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: _buildRealReportCard(
                                              title: 'DATA PASIEN',
                                              lines: [
                                                'Nama   : $_nama',
                                                'Usia   : $_umur Tahun',
                                                'Gender : $_jenisKelamin',
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _buildRealReportCard(
                                              title: 'RINGKASAN EVALUASI',
                                              bodyText: ringkasanText,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10, horizontal: 14),
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          borderRadius:
                                          BorderRadius.circular(12),
                                          border: Border.all(
                                              color: borderColor, width: 1.2),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
                                          crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                          children: [
                                            Icon(
                                              _isPositif
                                                  ? Icons.warning_amber_rounded
                                                  : Icons.verified_rounded,
                                              color: textColor,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'STATUS EVALUASI: $statusText',
                                                textAlign: TextAlign.center,
                                                softWrap: true,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 10.5,
                                                  color: textColor,
                                                  letterSpacing: 0.1,
                                                  height: 1.25,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      const Text(
                                        'Detail Jawaban Indikator Skrining:',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF1E293B)),
                                      ),
                                      const SizedBox(height: 8),
                                      _buildRealTable(_finalTableData),
                                      const SizedBox(height: 16),
                                      Row(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF8FAFC),
                                                borderRadius:
                                                BorderRadius.circular(12),
                                                border: Border.all(
                                                    color:
                                                    const Color(0xFFE2E8F0)),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Rekomendasi Medis:',
                                                    style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                        FontWeight.bold,
                                                        color:
                                                        Color(0xFF0F172A)),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  if (_isPositif) ...const [
                                                    Text(
                                                        '• Cek gula darah puasa & 2 jam PP',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                    Text(
                                                        '• Tes HbA1c dengan dokter spesialis',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                    Text(
                                                        '• Kurangi glukosa & jaga pola makan',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                  ] else ...const [
                                                    Text(
                                                        '• Pertahankan gizi seimbang & serat',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                    Text(
                                                        '• Olahraga teratur 30 menit/hari',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                    Text(
                                                        '• Tes gula darah rutin berkala',
                                                        style: TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                                0xFF334155))),
                                                  ]
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            flex: 2,
                                            child: Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF8FAFC),
                                                borderRadius:
                                                BorderRadius.circular(12),
                                                border: Border.all(
                                                    color:
                                                    const Color(0xFFE2E8F0)),
                                              ),
                                              child: const Column(
                                                children: [
                                                  Text(
                                                    'Terverifikasi',
                                                    style: TextStyle(
                                                        fontSize: 8.5,
                                                        color:
                                                        Color(0xFF64748B)),
                                                  ),
                                                  SizedBox(height: 8),
                                                  Icon(Icons.verified_rounded,
                                                      color: Color(0xFF5B4AF4),
                                                      size: 20),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    '[ DIORA SYSTEM ]',
                                                    style: TextStyle(
                                                        fontSize: 8,
                                                        fontWeight:
                                                        FontWeight.bold,
                                                        color:
                                                        Color(0xFF5B4AF4)),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEEF2FF),
                                          borderRadius:
                                          BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Catatan: Laporan ini diterbitkan otomatis oleh sistem Diora sebagai langkah awal penilaian mandiri dan bukan pengganti rekam medis profesional.',
                                          style: TextStyle(
                                              fontSize: 8.5,
                                              color: Color(0xFF334155)),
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
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E1B4B).withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Container(
                  width: double.infinity,
                  height: 48,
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
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5B4AF4).withValues(alpha: 0.30),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _kirimPdfLangsung,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded,
                        color: Colors.white, size: 19),
                    label: const Text(
                      'Cetak / Simpan Laporan PDF',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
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
}

class _HasilFrontWaveClipper extends CustomClipper<Path> {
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

class _HasilBackWaveClipper extends CustomClipper<Path> {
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

class _HasilHeaderDecorPainter extends CustomPainter {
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

class _HasilBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _HasilBackgroundPainter({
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
  bool shouldRepaint(covariant _HasilBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}