import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';
import 'konsultasi_selesai_page.dart';
import '../widgets/universal_avatar_helper.dart';

class ChatKonsultasiPage extends StatefulWidget {
  final String roomId;
  final String currentUserId;
  final String dokterNama;
  final int jamMulai;
  final int jamSelesai;
  final String slotWaktu;

  const ChatKonsultasiPage({
    super.key,
    required this.roomId,
    required this.currentUserId,
    required this.dokterNama,
    this.jamMulai = 0,
    this.jamSelesai = 24,
    this.slotWaktu = '20.00 - 20.20',
  });

  @override
  State<ChatKonsultasiPage> createState() => _ChatKonsultasiPageState();
}

class _ChatKonsultasiPageState extends State<ChatKonsultasiPage>
    with WidgetsBindingObserver {
  final TextEditingController _messageController = TextEditingController();
  bool _isLoadingSkrining = true;
  bool _sudahSkrining = false;
  bool _isMarkingRead = false;

  String? _editingMessageId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cekStatusSkrining();
    _tandaiPesanMasukTerbaca();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tandaiPesanMasukTerbaca();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _tandaiPesanMasukTerbaca() async {
    if (_isMarkingRead || widget.roomId.trim().isEmpty) return;
    _isMarkingRead = true;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.roomId)
          .collection('messages')
          .get();

      final batch = FirebaseFirestore.instance.batch();
      int pendingUpdates = 0;

      for (final doc in snap.docs) {
        final data = doc.data();
        final String senderId = (data['senderId'] ?? '').toString().trim();
        final bool isRead = data['isRead'] == true;

        if (senderId.isNotEmpty &&
            senderId != widget.currentUserId.trim() &&
            !isRead) {
          batch.update(doc.reference, {
            'isRead': true,
            'readAt': FieldValue.serverTimestamp(),
          });
          pendingUpdates++;
        }
      }

      if (pendingUpdates > 0) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Gagal menandai pesan terbaca: $e');
    } finally {
      _isMarkingRead = false;
    }
  }

  String _extractDoctorIdFromRoom() {
    final parts = widget.roomId.split('_');
    if (parts.length >= 2 && parts[1].trim().isNotEmpty) {
      return parts[1].trim();
    }
    return '';
  }

  Future<String> _resolveActualDoctorId() async {
    final String extractedId = _extractDoctorIdFromRoom();
    if (extractedId.isNotEmpty) {
      final docSnap = await FirebaseFirestore.instance
          .collection('doctors')
          .doc(extractedId)
          .get();
      if (docSnap.exists) {
        return docSnap.id;
      }
    }

    final queryByName = await FirebaseFirestore.instance
        .collection('doctors')
        .where('nama', isEqualTo: widget.dokterNama.trim())
        .limit(1)
        .get();

    if (queryByName.docs.isNotEmpty) {
      return queryByName.docs.first.id;
    }

    return extractedId.isNotEmpty ? extractedId : widget.dokterNama.trim();
  }

  Future<void> _navigateToKonsultasiSelesai() async {
    final String actualDoctorId = await _resolveActualDoctorId();

    final doctorObj = Doctor(
      id: actualDoctorId,
      nama: widget.dokterNama,
      spesialis: 'Dokter Spesialis',
      jamMulai: widget.jamMulai,
      jamSelesai: widget.jamSelesai,
      isOnline: true,
      isBusyInChat: false,
      rating: '0.0',
      ulasan: '0',
      deskripsi: '',
    );

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => KonsultasiSelesaiPage(
          doctor: doctorObj,
          namaUser: widget.currentUserId,
          roomId: widget.roomId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  Future<List<dynamic>> _ambilDataSkriningUser() async {
    var hasilList = [];

    try {
      var queryAll = await FirebaseFirestore.instance
          .collection('screening_results')
          .get();

      if (queryAll.docs.isNotEmpty) {
        final targetRaw = widget.currentUserId.trim().toLowerCase();
        final targetParts = targetRaw.split(' ');

        var filteredDocs = queryAll.docs.where((doc) {
          final data = doc.data();
          final dbName = (data['nama'] ?? '').toString().trim().toLowerCase();
          if (dbName.isEmpty) return false;
          return dbName == targetRaw ||
              targetParts.any((part) => part.length > 2 && dbName.contains(part));
        }).toList();

        if (filteredDocs.isEmpty) {
          filteredDocs = queryAll.docs;
        }

        for (var doc in filteredDocs) {
          hasilList.add(doc.data());
        }
      }

      if (hasilList.isNotEmpty) {
        hasilList.sort((a, b) {
          final tsA = a['created_at'] ?? a['timestamp'] ?? a['waktuSkrining'];
          final tsB = b['created_at'] ?? b['timestamp'] ?? b['waktuSkrining'];
          if (tsA is Timestamp && tsB is Timestamp) {
            return tsA.compareTo(tsB);
          }
          return 0;
        });
      }
    } catch (e) {
      debugPrint('Error ambil data skrining user: $e');
    }

    return hasilList;
  }

  Future<void> _cekStatusSkrining() async {
    try {
      final listData = await _ambilDataSkriningUser();
      if (!mounted) return;
      setState(() {
        _sudahSkrining = listData.isNotEmpty;
        _isLoadingSkrining = false;
      });
    } catch (e) {
      debugPrint('Gagal mengecek status skrining: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingSkrining = false;
        _sudahSkrining = true;
      });
    }
  }

  Future<void> _tarikDanKirimHasilSkriningViaPenjepit() async {
    if (_isSessionBelumMulai()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Sesi belum dimulai. Lampiran baru bisa dikirim pada jam ${widget.slotWaktu}.'),
        ),
      );
      return;
    }

    try {
      final chatRef = FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.roomId)
          .collection('messages');

      final existingSummary =
      await chatRef.where('isScreeningSummary', isEqualTo: true).get();

      if (existingSummary.docs.isNotEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dokumen PDF hasil skrining sudah dikirim sebelumnya.'),
          ),
        );
        return;
      }

      final listData = await _ambilDataSkriningUser();
      if (listData.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada data hasil skrining untuk akun Anda.'),
          ),
        );
        return;
      }

      final dataSkrining = listData.last as Map<String, dynamic>;
      final String nama =
      (dataSkrining['nama'] ?? widget.currentUserId).toString();
      final String umur =
      (dataSkrining['umur'] ?? dataSkrining['usia'] ?? '-').toString();
      final String jenisKelamin =
      (dataSkrining['jenisKelamin'] ?? dataSkrining['gender'] ?? '-')
          .toString();
      final String hasilPrediksi = (dataSkrining['hasilPrediksi'] ??
          dataSkrining['hasilprediksi'] ??
          dataSkrining['hasillprediksi'] ??
          dataSkrining['statusEvaluasi'] ??
          'Risiko Rendah')
          .toString();

      String fmtBool(List<String> keys) {
        for (final k in keys) {
          if (dataSkrining.containsKey(k)) {
            return dataSkrining[k] == true ? 'Ya' : 'Tidak';
          }
        }
        return 'Tidak';
      }

      final String ringkasanDetail = [
        'LAPORAN HASIL SKRINING MANDIRI',
        '',
        '• Nama: $nama',
        '• Usia: $umur Tahun',
        '• Jenis Kelamin: $jenisKelamin',
        '• Status Evaluasi: $hasilPrediksi',
        '',
        'Detail Jawaban Indikator:',
        '1. Haus berlebihan (Polidipsia): ${fmtBool(['seringHausBerlebihan', 'seringHaus'])}',
        '2. Sering BAK / malam hari: ${fmtBool(['seringBAKMalamHari', 'seringBAK'])}',
        '3. Cepat lapar: ${fmtBool(['cepatLapar'])}',
        '4. Penurunan BB drastis: ${fmtBool(['penurunanBeratBadan'])}',
        '5. Lemas / kurang berenergi: ${fmtBool(['lemasKurangBerenergi', 'seringLemas'])}',
        '6. Penglihatan kabur: ${fmtBool(['penglihatanKabur'])}',
        '7. Luka sulit sembuh: ${fmtBool(['lukaSulitSembuh'])}',
        '8. Kesemutan / nyeri tangan-kaki: ${fmtBool(['kesemutanNyeri', 'kakuOtot'])}',
        '9. Infeksi berulang: ${fmtBool(['infeksiBerulang'])}',
        '10. Riwayat keluarga diabetes: ${fmtBool(['riwayatKeluarga'])}',
        '11. Riwayat hipertensi: ${fmtBool(['riwayatHipertensi'])}',
        '12. Jarang aktivitas fisik: ${fmtBool(['jarangAktivitasFisik'])}',
        '13. Usia di atas 40 tahun: ${fmtBool(['usiaDiatas40'])}',
        '14. Kolesterol tinggi / obesitas: ${fmtBool(['kolesterolTinggiObesitas', 'obesitas'])}',
      ].join('\n');

      final String fileNamePdf =
          'Hasil_Skrining_Diabetes_${nama.replaceAll(' ', '_')}.pdf';

      await chatRef.add({
        'senderId': widget.currentUserId,
        'doctor_id': await _resolveActualDoctorId(),
        'namaPasien': nama,
        'text': ringkasanDetail,
        'tingkatRisiko': hasilPrediksi,
        'fileName': fileNamePdf,
        'type': 'pdf',
        'message_type': 'screening_attachment',
        'timestamp': FieldValue.serverTimestamp(),
        'isScreeningSummary': true,
        'isVerified': false,
        'isRead': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dokumen $fileNamePdf berhasil dikirim ke dokter!'),
          backgroundColor: const Color(0xFF059669),
        ),
      );
    } catch (e) {
      debugPrint('Gagal mengirim hasil skrining: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal melampirkan skrining: $e')),
      );
    }
  }

  void _bukaPreviewPdfSkrining(Map<String, dynamic> data) {
    final String fileName =
    (data['fileName'] ?? 'Hasil_Skrining_Diabetes.pdf').toString();
    final String tingkatRisiko =
    (data['tingkatRisiko'] ?? 'Hasil Skrining').toString();
    final String isiLaporan = (data['text'] ?? '').toString();

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(18),
          constraints: const BoxConstraints(maxHeight: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: Colors.redAccent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tingkatRisiko,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF5B4AF4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 18),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    isiLaporan,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF334155),
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return _getJamSekarang();
    final date = timestamp.toDate();
    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');
    return '$jam.$menit';
  }

  String _getJamSekarang() {
    final now = DateTime.now();
    final jam = now.hour.toString().padLeft(2, '0');
    final menit = now.minute.toString().padLeft(2, '0');
    return '$jam.$menit';
  }

  bool _isSessionBelumMulai() {
    final now = DateTime.now();
    try {
      final parts = widget.slotWaktu.split('-');
      if (parts.isEmpty) return false;

      final String startStr = parts[0].trim().replaceAll('.', ':');
      final startParts = startStr.split(':');
      final int startHour = int.parse(startParts[0]);
      final int startMinute =
      startParts.length > 1 ? int.parse(startParts[1]) : 0;

      DateTime baseDate = DateTime(now.year, now.month, now.day);
      final dateMatch =
      RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(widget.roomId);
      if (dateMatch != null) {
        baseDate = DateTime(
          int.parse(dateMatch.group(1)!),
          int.parse(dateMatch.group(2)!),
          int.parse(dateMatch.group(3)!),
        );
      }

      final bool isOvernightSlot = (widget.jamMulai > widget.jamSelesai &&
          startHour < widget.jamMulai) ||
          (startHour < 7 && now.hour >= 7);

      final DateTime startSession = isOvernightSlot
          ? DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day + 1,
        startHour,
        startMinute,
      )
          : DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        startHour,
        startMinute,
      );

      return now.isBefore(startSession);
    } catch (_) {
      return false;
    }
  }

  Future<void> _sendMessage() async {
    if (_isSessionBelumMulai()) return;

    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final chatRef = FirebaseFirestore.instance
        .collection('chats')
        .doc(widget.roomId)
        .collection('messages');

    if (_editingMessageId != null) {
      await chatRef.doc(_editingMessageId).update({
        'text': text,
        'isEdited': true,
      });
      if (!mounted) return;
      setState(() {
        _editingMessageId = null;
      });
    } else {
      await chatRef.add({
        'senderId': widget.currentUserId,
        'text': text,
        'timestamp': FieldValue.serverTimestamp(),
        'isScreeningSummary': false,
        'isEdited': false,
        'isRead': false,
      });
    }

    _messageController.clear();
  }

  Widget _buildReadReceiptIcon(bool isRead, {bool onLightBubble = false}) {
    final Color color = isRead
        ? const Color(0xFF38BDF8)
        : (onLightBubble ? const Color(0xFF94A3B8) : Colors.white60);
    return Icon(
      Icons.done_all_rounded,
      size: 14,
      color: color,
    );
  }

  void _tampilkanDialogAkhiriKonsultasi() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Akhiri Konsultasi?',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          content: const Text(
            'Sesi percakapan dengan dokter akan diakhiri.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal',
                  style: TextStyle(
                      color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5B4AF4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  await FirebaseFirestore.instance
                      .collection('chats')
                      .doc(widget.roomId)
                      .set({
                    'isEnded': true,
                    'endedAt': FieldValue.serverTimestamp(),
                  }, SetOptions(merge: true));
                } catch (e) {
                  debugPrint('Gagal update status chat: $e');
                }

                await _navigateToKonsultasiSelesai();
              },
              child: const Text('Ya, Akhiri',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDoctorHeaderAvatar() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('doctors').snapshots(),
      builder: (context, docSnap) {
        String? resolvedPhoto;
        final String targetId = _extractDoctorIdFromRoom().trim().toLowerCase();
        final String targetName = widget.dokterNama.trim().toLowerCase();

        if (docSnap.hasData) {
          for (final d in docSnap.data!.docs) {
            final map = d.data() as Map<String, dynamic>? ?? {};
            final String docIdLower = d.id.trim().toLowerCase();
            final String namaDb =
            (map['nama'] ?? '').toString().trim().toLowerCase();

            if ((targetId.isNotEmpty && docIdLower == targetId) ||
                (targetName.isNotEmpty && namaDb == targetName)) {
              resolvedPhoto = extractRawPhotoData(map);
              if (resolvedPhoto != null) break;
            }
          }
        }

        return Container(
          padding: const EdgeInsets.all(1.5),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: buildUniversalCircleAvatar(
            rawPhoto: resolvedPhoto,
            fallbackLabel: widget.dokterNama,
            radius: 18,
            backgroundColor: const Color(0xFFEEF2FF),
            accentColor: const Color(0xFF5B4AF4),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double topPadding = MediaQuery.of(context).padding.top + 10;

    if (_isLoadingSkrining) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF5B4AF4)),
        ),
      );
    }

    if (!_sudahSkrining) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('Konsultasi Dokter',
              style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded,
                color: Color(0xFF5B4AF4), size: 22),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.warning_amber_rounded,
                      size: 46, color: Colors.orange),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Anda Harus Melakukan Skrining Terlebih Dahulu',
                  style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sesi konsultasi dikunci. Silakan selesaikan tes skrining risiko terlebih dahulu agar hasil Anda dapat dikirimkan ke dokter.',
                  style: TextStyle(
                      fontSize: 13, color: Color(0xFF64748B), height: 1.45),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5B4AF4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(23)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Silakan buka menu skrining untuk mengisi data.')),
                      );
                    },
                    child: const Text('Lakukan Skrining Sekarang',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bool belumMulai = _isSessionBelumMulai();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.roomId)
          .snapshots(),
      builder: (context, roomSnapshot) {
        bool isEnded = false;
        if (roomSnapshot.hasData && roomSnapshot.data!.exists) {
          final roomData = roomSnapshot.data!.data() as Map<String, dynamic>?;
          isEnded = roomData?['isEnded'] == true;
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: Column(
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(16, topPadding, 16, 14),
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
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(22),
                    bottomRight: Radius.circular(22),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 22),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    _buildDoctorHeaderAvatar(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.dokterNama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isEnded
                                      ? Colors.white54
                                      : const Color(0xFF4ADE80),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isEnded ? 'Sesi Selesai' : 'Online',
                                style: TextStyle(
                                  color: isEnded
                                      ? Colors.white70
                                      : const Color(0xFFDCFCE7),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                padding:
                const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
                decoration: BoxDecoration(
                  color: isEnded
                      ? const Color(0xFFF1F5F9)
                      : (belumMulai
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFEEF2FF)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isEnded
                        ? const Color(0xFFE2E8F0)
                        : (belumMulai
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFC7D2FE)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isEnded
                          ? Icons.check_circle_rounded
                          : (belumMulai
                          ? Icons.lock_clock_rounded
                          : Icons.access_time_filled_rounded),
                      size: 16,
                      color: isEnded
                          ? const Color(0xFF64748B)
                          : (belumMulai
                          ? const Color(0xFFD97706)
                          : const Color(0xFF4F46E5)),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isEnded
                            ? 'Sesi Konsultasi Telah Berakhir'
                            : (belumMulai
                            ? 'Belum Waktunya (Jadwal: ${widget.slotWaktu})'
                            : 'Jadwal Konsultasi Aktif: ${widget.slotWaktu}'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isEnded
                              ? const Color(0xFF64748B)
                              : (belumMulai
                              ? const Color(0xFFB45309)
                              : const Color(0xFF3730A3)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('chats')
                      .doc(widget.roomId)
                      .collection('messages')
                      .orderBy('timestamp', descending: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF5B4AF4)));
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2FF),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: const Color(0xFFE0E7FF), width: 2),
                                ),
                                child: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: Color(0xFF5B4AF4),
                                    size: 32),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Belum ada percakapan',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                belumMulai
                                    ? 'Ruang chat akan otomatis terbuka saat memasuki jadwal konsultasi (${widget.slotWaktu}).'
                                    : 'Tekan ikon penjepit (📎) di bawah untuk mengirim dokumen PDF hasil skrining Anda ke dokter.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                  height: 1.45,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final docs = snapshot.data!.docs;
                    final bool hasUnreadIncoming = docs.any((d) {
                      final m = d.data() as Map<String, dynamic>;
                      final sid = (m['senderId'] ?? '').toString().trim();
                      return sid.isNotEmpty &&
                          sid != widget.currentUserId.trim() &&
                          m['isRead'] != true;
                    });
                    if (hasUnreadIncoming) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _tandaiPesanMasukTerbaca();
                      });
                    }

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        final bool isMe = data['senderId']
                            .toString()
                            .trim() ==
                            widget.currentUserId.trim();
                        final bool isRead = data['isRead'] == true;
                        final bool isSummary =
                            data['isScreeningSummary'] == true ||
                                data['type'] == 'pdf';
                        final bool isEdited = data['isEdited'] == true;
                        final String jamFormatted =
                        _formatTimestamp(data['timestamp'] as Timestamp?);

                        if (isSummary) {
                          final String tingkatRisiko =
                          (data['tingkatRisiko'] ?? 'Risiko').toString();
                          final String fileName = (data['fileName'] ??
                              'Hasil_Skrining_Diabetes.pdf')
                              .toString();

                          return Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: GestureDetector(
                              onTap: () => _bukaPreviewPdfSkrining(data),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                constraints: BoxConstraints(
                                  maxWidth:
                                  MediaQuery.of(context).size.width * 0.80,
                                ),
                                decoration: BoxDecoration(
                                  gradient: isMe
                                      ? const LinearGradient(
                                    colors: [
                                      Color(0xFF5B4AF4),
                                      Color(0xFF4F46E5),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                      : null,
                                  color: isMe ? null : Colors.white,
                                  border: isMe
                                      ? null
                                      : Border.all(
                                      color: const Color(0xFFE2E8F0)),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(18),
                                    topRight: const Radius.circular(18),
                                    bottomLeft: isMe
                                        ? const Radius.circular(18)
                                        : const Radius.circular(4),
                                    bottomRight: isMe
                                        ? const Radius.circular(4)
                                        : const Radius.circular(18),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                      Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isMe
                                            ? Colors.white
                                            .withValues(alpha: 0.14)
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                              BorderRadius.circular(10),
                                            ),
                                            child: const Icon(
                                              Icons.picture_as_pdf_rounded,
                                              size: 22,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  fileName,
                                                  maxLines: 1,
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: isMe
                                                        ? Colors.white
                                                        : const Color(
                                                        0xFF0F172A),
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Dokumen PDF • $tingkatRisiko',
                                                  maxLines: 1,
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: isMe
                                                        ? Colors.white70
                                                        : const Color(
                                                        0xFFE11D48),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Ketuk untuk buka dokumen PDF',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: isMe
                                                ? Colors.white
                                                .withValues(alpha: 0.9)
                                                : const Color(0xFF5B4AF4),
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              jamFormatted,
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                color: isMe
                                                    ? Colors.white70
                                                    : const Color(0xFF94A3B8),
                                              ),
                                            ),
                                            if (isMe) ...[
                                              const SizedBox(width: 4),
                                              _buildReadReceiptIcon(isRead,
                                                  onLightBubble: false),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        return GestureDetector(
                          onLongPress: () {
                            if (isMe && !isEnded && !belumMulai) {
                              setState(() {
                                _editingMessageId = doc.id;
                                _messageController.text = data['text'] ?? '';
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Mode edit pesan aktif. Ubah di kolom bawah.')),
                              );
                            }
                          },
                          child: Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              constraints: BoxConstraints(
                                maxWidth:
                                MediaQuery.of(context).size.width * 0.78,
                              ),
                              decoration: BoxDecoration(
                                gradient: isMe
                                    ? const LinearGradient(
                                  colors: [
                                    Color(0xFF5B4AF4),
                                    Color(0xFF4F46E5)
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                                    : null,
                                color: isMe ? null : Colors.white,
                                border: isMe
                                    ? null
                                    : Border.all(
                                    color: const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: isMe
                                      ? const Radius.circular(16)
                                      : const Radius.circular(4),
                                  bottomRight: isMe
                                      ? const Radius.circular(4)
                                      : const Radius.circular(16),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: isMe
                                    ? CrossAxisAlignment.end
                                    : CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['text'] ?? '',
                                    style: TextStyle(
                                      color: isMe
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isEdited)
                                        Text(
                                          '(diedit) • ',
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            color: isMe
                                                ? Colors.white70
                                                : const Color(0xFF94A3B8),
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      Text(
                                        jamFormatted,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: isMe
                                              ? Colors.white70
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 4),
                                        _buildReadReceiptIcon(isRead,
                                            onLightBubble: false),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                    16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: isEnded
                    ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Sesi konsultasi telah berakhir. Chat ditutup.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B4AF4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _navigateToKonsultasiSelesai,
                        child: const Text(
                          'Lihat Ringkasan & Beri Rating',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
                    : belumMulai
                    ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(14),
                    border:
                    Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_outline_rounded,
                          size: 16, color: Color(0xFFD97706)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Chat dikunci. Sesi dibuka pada jam ${widget.slotWaktu}.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
                    : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_editingMessageId != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: const Color(0xFFC7D2FE)),
                        ),
                        child: Row(
                          mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Edit Pesan Aktif',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF5B4AF4)),
                            ),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _editingMessageId = null;
                                  _messageController.clear();
                                });
                              },
                              child: const Icon(Icons.close_rounded,
                                  size: 16, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.attach_file_rounded,
                              color: Color(0xFF5B4AF4), size: 22),
                          tooltip:
                          'Kirim Dokumen PDF Hasil Skrining',
                          onPressed:
                          _tarikDanKirimHasilSkriningViaPenjepit,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: TextField(
                              controller: _messageController,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: _editingMessageId != null
                                    ? 'Edit pesan Anda...'
                                    : 'Tulis pesan...',
                                hintStyle: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF94A3B8)),
                                border: InputBorder.none,
                                contentPadding:
                                const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 11),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _sendMessage,
                          borderRadius: BorderRadius.circular(20),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: _editingMessageId != null
                                ? Colors.orange
                                : const Color(0xFF5B4AF4),
                            child: Icon(
                              _editingMessageId != null
                                  ? Icons.check_rounded
                                  : Icons.send_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B4AF4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _tampilkanDialogAkhiriKonsultasi,
                        child: const Text(
                          'Akhiri Konsultasi',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}