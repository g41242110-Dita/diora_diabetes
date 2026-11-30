import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/universal_avatar_helper.dart';

typedef ChatDocMap = Map<String, dynamic>;
typedef IndicatorItemMap = Map<String, String>;

// Ubah teks saran untuk hasil POSITIF dan NEGATIF di sini:
const String _saranChatJikaPositif =
    'Berdasarkan hasil skrining mandiri, ditemukan beberapa faktor risiko dan gejala yang mengarah pada diabetes melitus. Disarankan segera melakukan pemeriksaan Gula Darah Puasa (GDP) dan HbA1c di fasyankes terdekat, kurangi konsumsi makanan/minuman manis, serta jadwalkan pemeriksaan langsung dengan dokter.';

const String _saranChatJikaNegatif =
    'Hasil skrining mandiri Anda saat ini menunjukkan risiko rendah (negatif) diabetes melitus. Pertahankan pola makan gizi seimbang dengan membatasi konsumsi gula dan minuman manis, lakukan aktivitas fisik rutin minimal 30 menit per hari, serta jaga berat badan ideal. Lakukan skrining ulang secara berkala.';

class DokterRoomChatPage extends StatefulWidget {
  final String roomId;
  final String doctorId;
  final String namaPasien;
  final String genderAge;
  final String jamSesi;
  final String? tanggalBooking;

  const DokterRoomChatPage({
    super.key,
    required this.roomId,
    required this.doctorId,
    required this.namaPasien,
    required this.genderAge,
    required this.jamSesi,
    this.tanggalBooking,
  });

  @override
  State<DokterRoomChatPage> createState() => _DokterRoomChatPageState();
}

class _DokterRoomChatPageState extends State<DokterRoomChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _catatanDokterController =
  TextEditingController();
  final TextEditingController _resepController = TextEditingController();
  final Set<String> _markedReadIds = {};
  late String _resolvedRoomId;

  final List<String> _quickReplies = const [
    'Halo, ada keluhan yang sedang dirasakan?',
    'Mohon kirimkan hasil skrining Anda ya.',
    'Kapan terakhir kali cek kadar gula darah?',
    'Apakah ada riwayat obat rutin yang dikonsumsi?',
  ];

  @override
  void initState() {
    super.initState();
    _resolvedRoomId = _buildInitialRoomId();
    _resolveExistingRoomIdFromFirestore();
  }

  String _buildInitialRoomId() {
    final cleanJam = widget.jamSesi.replaceAll(' ', '');
    final tgl = (widget.tanggalBooking ?? '').trim();
    if (tgl.isNotEmpty && !widget.roomId.contains(tgl)) {
      return '${widget.namaPasien.trim()}_${widget.doctorId.trim()}_${tgl}_$cleanJam';
    }
    return widget.roomId.trim();
  }

  Future<void> _resolveExistingRoomIdFromFirestore() async {
    final String pasien = widget.namaPasien.trim();
    final String docId = widget.doctorId.trim();
    final String cleanJam = widget.jamSesi.replaceAll(' ', '');
    final String tgl = (widget.tanggalBooking ?? '').trim();

    final List<String> candidates = <String>[
      widget.roomId.trim(),
      if (tgl.isNotEmpty) '${pasien}_${docId}_${tgl}_$cleanJam',
      '${pasien}_${docId}_$cleanJam',
    ].where((e) => e.isNotEmpty).toSet().toList();

    try {
      for (final candidate in candidates) {
        final snap = await FirebaseFirestore.instance
            .collection('chats')
            .doc(candidate)
            .collection('messages')
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          if (mounted && _resolvedRoomId != candidate) {
            setState(() => _resolvedRoomId = candidate);
          }
          return;
        }
      }

      final allRooms =
      await FirebaseFirestore.instance.collection('chats').limit(50).get();
      for (final d in allRooms.docs) {
        final id = d.id;
        final bool matchPasien = pasien.isEmpty ||
            id.toLowerCase().startsWith(pasien.toLowerCase());
        final bool matchDokter = id.split('_').contains(docId);
        final bool matchJam = cleanJam.isEmpty || id.contains(cleanJam);
        final bool matchTanggal = tgl.isEmpty || id.contains(tgl);
        if (matchPasien && matchDokter && matchJam && matchTanggal) {
          if (mounted && _resolvedRoomId != id) {
            setState(() => _resolvedRoomId = id);
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('Gagal mencocokkan roomId chat: $e');
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _catatanDokterController.dispose();
    _resepController.dispose();
    super.dispose();
  }

  String _formatjam(Timestamp? timestamp) {
    if (timestamp == null) {
      final now = DateTime.now();
      return '${now.hour.toString().padLeft(2, '0')}.${now.minute.toString().padLeft(2, '0')}';
    }
    final date = timestamp.toDate();
    return '${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}';
  }

  bool _isPesanDariDokter(ChatDocMap data) {
    final String sender =
    (data['senderId'] ?? data['sender_id'] ?? '').toString().trim();
    final String role =
    (data['senderRole'] ?? data['role'] ?? '').toString().toLowerCase();
    return sender == widget.doctorId.trim() ||
        role == 'dokter' ||
        role == 'doctor';
  }

  Future<void> _tandaiPesanPasienDibaca(List<QueryDocumentSnapshot> docs) async {
    for (final doc in docs) {
      if (_markedReadIds.contains(doc.id)) continue;
      final data = doc.data() as ChatDocMap? ?? {};
      final bool isRead = data['isRead'] == true;
      if (!_isPesanDariDokter(data) && !isRead) {
        _markedReadIds.add(doc.id);
        try {
          await doc.reference.set({'isRead': true}, SetOptions(merge: true));
        } catch (_) {
          _markedReadIds.remove(doc.id);
        }
      }
    }
  }

  Future<void> _kirimPesanTeks(
      String text, {
        bool isEnded = false,
        String type = 'text',
      }) async {
    if (isEnded) return;
    final clean = text.trim();
    if (clean.isEmpty) return;

    try {
      await FirebaseFirestore.instance
          .collection('chats')
          .doc(_resolvedRoomId)
          .collection('messages')
          .add({
        'senderId': widget.doctorId,
        'sender_id': widget.doctorId,
        'senderRole': 'dokter',
        'doctorId': widget.doctorId,
        'doctor_id': widget.doctorId,
        'namaPasien': widget.namaPasien,
        'type': type,
        'text': clean,
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Gagal mengirim pesan: $e');
    }
  }

  void _sendMessage(bool isEnded) async {
    if (isEnded) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();
    await _kirimPesanTeks(text, isEnded: isEnded);
  }

  void _bukaHalamanLaporanPenuh(
      DocumentReference messageRef,
      ChatDocMap data,
      String timeFormatted,
      bool isEnded,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _LaporanSkriningChatFullPage(
          namaPasien: widget.namaPasien,
          timeFormatted: timeFormatted,
          data: data,
          isEnded: isEnded,
          onKirimSaranKeChat: (saran, isPositif) async {
            final String labelStatus = isPositif ? 'Positif' : 'Negatif';
            await _kirimPesanTeks(
              '📋 Evaluasi Hasil Skrining ($labelStatus):\n$saran',
              isEnded: isEnded,
              type: 'screening_advice',
            );

            try {
              await messageRef.set({
                'isVerified': true,
                'saranDokter': saran,
                'catatanVerifikasi': saran,
                'verifiedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
            } catch (_) {}

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Saran tindak lanjut dikirim ke ruang chat.'),
                backgroundColor: Color(0xFF059669),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
      ),
    );
  }

  void _showAkhiriKonsultasiDialog({
    String initialDiagnosa = '',
    String initialResep = '',
    bool alreadyEnded = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RingkasanMedisDokterPage(
          roomId: _resolvedRoomId,
          namaPasien: widget.namaPasien,
          jamSesi: widget.jamSesi,
          initialDiagnosa: initialDiagnosa.isNotEmpty
              ? initialDiagnosa
              : _catatanDokterController.text,
          initialResep: initialResep.isNotEmpty
              ? initialResep
              : _resepController.text,
          alreadyEnded: alreadyEnded,
          onSavedSuccess: () {
            _showKonfirmasiSelesaiDialog();
          },
        ),
      ),
    );
  }

  void _showKonfirmasiSelesaiDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFFECFDF5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: Color(0xFF059669), size: 36),
              ),
              const SizedBox(height: 10),
              const Text(
                'Konsultasi Selesai',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
            ],
          ),
          content: const Text(
            'Ringkasan medis telah disimpan dan otomatis dikirim ke halaman pasien.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Kembali ke Beranda',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPasienAvatarRealTime({
    required String namaPasien,
    double radius = 19,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, userSnap) {
        String? pasienPhoto;
        final String targetNama = namaPasien.trim().toLowerCase();

        if (userSnap.hasData && targetNama.isNotEmpty) {
          for (final doc in userSnap.data!.docs) {
            final map = doc.data() as ChatDocMap? ?? {};
            final String dbNama =
            (map['nama'] ?? map['name'] ?? map['fullName'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
            if (dbNama == targetNama || dbNama.contains(targetNama)) {
              pasienPhoto = extractRawPhotoData(map);
              if (pasienPhoto != null) break;
            }
          }
        }

        return buildUniversalCircleAvatar(
          rawPhoto: pasienPhoto,
          fallbackLabel: namaPasien,
          radius: radius,
          backgroundColor: Colors.white,
          accentColor: const Color(0xFF4F46E5),
        );
      },
    );
  }

  Widget _buildReadCheckIcon({
    required bool isDokter,
    required bool isRead,
    required bool isCardLight,
  }) {
    if (!isDokter) return const SizedBox.shrink();
    final Color checkColor = isRead
        ? (isCardLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8))
        : (isCardLight ? const Color(0xFF94A3B8) : Colors.white70);

    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Icon(
        Icons.done_all_rounded,
        size: 14,
        color: checkColor,
      ),
    );
  }

  Widget _buildPdfScreeningBubble(
      DocumentReference messageRef,
      ChatDocMap data,
      bool isDokter,
      String timeFormatted,
      bool isEnded,
      ) {
    final String textContent = (data['text'] ?? '').toString();
    final String tingkatRisiko = (data['tingkatRisiko'] ??
        data['hasilPrediksi'] ??
        data['hasilprediksi'] ??
        data['hasillprediksi'] ??
        'Laporan Skrining')
        .toString();
    final bool isPositif = tingkatRisiko.toLowerCase().contains('positif') ||
        tingkatRisiko.toLowerCase().contains('tinggi') ||
        (textContent.toLowerCase().contains('positif') &&
            !textContent.toLowerCase().contains('negatif'));
    final bool isRead = data['isRead'] == true;
    final bool isVerified = data['isVerified'] == true;
    final String fileName = (data['fileName'] ??
        'Hasil_Skrining_Diabetes_${widget.namaPasien.split(' ').first}.pdf')
        .toString();

    return Align(
      alignment: isDokter ? Alignment.centerRight : Alignment.centerLeft,
      child: InkWell(
        onTap: () => _bukaHalamanLaporanPenuh(
            messageRef, data, timeFormatted, isEnded),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isDokter ? 18 : 4),
          bottomRight: Radius.circular(isDokter ? 4 : 18),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isDokter ? 18 : 4),
              bottomRight: Radius.circular(isDokter ? 4 : 18),
            ),
            border: Border.all(
              color: isPositif
                  ? const Color(0xFFFECACA)
                  : const Color(0xFFCBD5E1),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: isPositif
                      ? const Color(0xFFFEF2F2)
                      : const Color(0xFFEEF2FF),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(17),
                    topRight: Radius.circular(17),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Color(0xFFEF4444),
                        size: 21,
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
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dokumen PDF • $tingkatRisiko',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isPositif
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF4F46E5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (textContent.isNotEmpty)
                      Text(
                        textContent,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF334155),
                          height: 1.4,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            isVerified
                                ? '✓ Sudah diberi saran'
                                : 'Ketuk untuk buka & kirim saran',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isVerified
                                  ? const Color(0xFF059669)
                                  : const Color(0xFF4F46E5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              timeFormatted,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            _buildReadCheckIcon(
                              isDokter: isDokter,
                              isRead: isRead,
                              isCardLight: true,
                            ),
                          ],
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
    );
  }

  Widget _buildGradientHeader({
    required bool isEnded,
    required bool hasSummary,
    required String diagnosa,
    required String resep,
  }) {
    final double topPadding = MediaQuery.of(context).padding.top + 8;

    return Container(
      padding: EdgeInsets.fromLTRB(12, topPadding, 14, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF311068),
            Color(0xFF5B4AF4),
            Color(0xFF388BFF),
          ],
          stops: [0.0, 0.55, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x264F46E5),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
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
          const SizedBox(width: 10),
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white54, width: 1.5),
                ),
                child: _buildPasienAvatarRealTime(
                  namaPasien: widget.namaPasien,
                  radius: 19,
                ),
              ),
              Positioned(
                right: 1,
                bottom: 1,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isEnded
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF4ADE80),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.namaPasien,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      isEnded
                          ? Icons.lock_clock_rounded
                          : Icons.schedule_rounded,
                      size: 12,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        isEnded
                            ? 'Sesi Selesai • ${widget.jamSesi}'
                            : 'Sesi ${widget.jamSesi} WIB',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!isEnded)
            InkWell(
              onTap: () => _showAkhiriKonsultasiDialog(),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline_rounded,
                        color: Colors.white, size: 15),
                    SizedBox(width: 4),
                    Text(
                      'Akhiri',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            InkWell(
              onTap: () => _showAkhiriKonsultasiDialog(
                initialDiagnosa: diagnosa,
                initialResep: resep,
                alreadyEnded: true,
              ),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.edit_note_rounded,
                        color: Color(0xFF4F46E5), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      hasSummary ? 'Edit Ringkasan' : 'Isi Ringkasan',
                      style: const TextStyle(
                        color: Color(0xFF4F46E5),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSessionInfoBanner(bool isEnded, bool hasSummary) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isEnded
            ? (hasSummary
            ? const Color(0xFFECFDF5)
            : const Color(0xFFFFFBEB))
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isEnded
              ? (hasSummary
              ? const Color(0xFFA7F3D0)
              : const Color(0xFFFDE68A))
              : const Color(0xFFE0E7FF),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isEnded
                  ? (hasSummary
                  ? const Color(0xFFD1FAE5)
                  : const Color(0xFFFEF3C7))
                  : const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              isEnded
                  ? (hasSummary
                  ? Icons.verified_rounded
                  : Icons.pending_actions_rounded)
                  : Icons.health_and_safety_rounded,
              size: 16,
              color: isEnded
                  ? (hasSummary
                  ? const Color(0xFF059669)
                  : const Color(0xFFD97706))
                  : const Color(0xFF4F46E5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEnded
                      ? (hasSummary
                      ? 'Konsultasi Selesai • Ringkasan Terkirim'
                      : 'Sesi Diakhiri • Menunggu Ringkasan Dokter')
                      : 'Ruang Konsultasi Medis Aktif',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isEnded
                        ? (hasSummary
                        ? const Color(0xFF065F46)
                        : const Color(0xFF92400E))
                        : const Color(0xFF1E1B4B),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  isEnded
                      ? (hasSummary
                      ? 'Pasien dapat melihat catatan diagnosa & resep Anda secara real-time.'
                      : 'Tekan tombol Isi Ringkasan untuk mengirim diagnosa akhir ke pasien.')
                      : 'Pasien dapat melampirkan PDF hasil skrining di sesi ini.',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChatState(bool isEnded) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF2FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  size: 34,
                  color: Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Sesi Konsultasi dengan ${widget.namaPasien}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isEnded
                    ? 'Tidak ada riwayat pesan pada sesi konsultasi ini.'
                    : 'Belum ada pesan masuk. Anda dapat menyapa pasien lebih dulu atau meminta pasien melampirkan PDF hasil skrining.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: Color(0xFF64748B),
                ),
              ),
              if (!isEnded) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _kirimPesanTeks(
                      'Halo ${widget.namaPasien}, saya dokter yang menangani sesi konsultasi Anda. Ada keluhan yang ingin disampaikan?',
                    ),
                    icon: const Icon(Icons.waving_hand_rounded,
                        size: 16, color: Colors.white),
                    label: const Text(
                      'Kirim Sapaan Pembuka',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(_resolvedRoomId)
          .snapshots(),
      builder: (context, roomSnapshot) {
        final ChatDocMap roomData =
        (roomSnapshot.hasData && roomSnapshot.data!.exists)
            ? (roomSnapshot.data!.data() as ChatDocMap? ?? {})
            : <String, dynamic>{};

        final bool isEnded = roomData['isEnded'] == true;
        final String diagnosa =
        (roomData['diagnosa'] ?? '').toString().trim();
        final String resep = (roomData['resep'] ?? '').toString().trim();
        final bool hasSummary =
            roomData['hasSummary'] == true || diagnosa.isNotEmpty;

        return Scaffold(
          backgroundColor: const Color(0xFFF1F5F9),
          body: Column(
            children: [
              _buildGradientHeader(
                isEnded: isEnded,
                hasSummary: hasSummary,
                diagnosa: diagnosa,
                resep: resep,
              ),
              _buildSessionInfoBanner(isEnded, hasSummary),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('chats')
                      .doc(_resolvedRoomId)
                      .collection('messages')
                      .orderBy('timestamp', descending: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFF4F46E5)),
                      );
                    }
                    final docs = snapshot.data!.docs;
                    if (docs.isEmpty) {
                      return _buildEmptyChatState(isEnded);
                    }

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _tandaiPesanPasienDibaca(docs);
                    });

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final docSnap = docs[index];
                        final data = docSnap.data() as ChatDocMap;
                        final bool isDokter = _isPesanDariDokter(data);
                        final bool isRead = data['isRead'] == true;
                        final timeFormatted =
                        _formatjam(data['timestamp'] as Timestamp?);

                        final bool isPdfLaporan =
                            data['isScreeningSummary'] == true ||
                                data['type'] == 'pdf';

                        if (isPdfLaporan) {
                          return _buildPdfScreeningBubble(
                            docSnap.reference,
                            data,
                            isDokter,
                            timeFormatted,
                            isEnded,
                          );
                        }

                        return Align(
                          alignment: isDokter
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            constraints: BoxConstraints(
                              maxWidth:
                              MediaQuery.of(context).size.width * 0.78,
                            ),
                            decoration: BoxDecoration(
                              gradient: isDokter
                                  ? const LinearGradient(
                                colors: [
                                  Color(0xFF5B4AF4),
                                  Color(0xFF4338CA),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                                  : null,
                              color: isDokter ? null : Colors.white,
                              border: isDokter
                                  ? null
                                  : Border.all(
                                  color: const Color(0xFFE2E8F0), width: 1),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft: Radius.circular(isDokter ? 18 : 3),
                                bottomRight: Radius.circular(isDokter ? 3 : 18),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isDokter
                                      ? const Color(0xFF4F46E5)
                                      .withValues(alpha: 0.18)
                                      : const Color(0xFF0F172A)
                                      .withValues(alpha: 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: isDokter
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (data['text'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.38,
                                    color: isDokter
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      timeFormatted,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isDokter
                                            ? Colors.white70
                                            : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                    _buildReadCheckIcon(
                                      isDokter: isDokter,
                                      isRead: isRead,
                                      isCardLight: false,
                                    ),
                                  ],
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
              Container(
                padding: EdgeInsets.fromLTRB(
                    12, 8, 12, MediaQuery.of(context).padding.bottom + 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(22),
                    topRight: Radius.circular(22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.06),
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
                          vertical: 11, horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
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
                    if (!hasSummary) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () => _showAkhiriKonsultasiDialog(
                            alreadyEnded: true,
                          ),
                          icon: const Icon(Icons.assignment_add,
                              color: Colors.white, size: 18),
                          label: const Text(
                            'Isi Ringkasan Konsultasi',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ],
                )
                    : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _quickReplies.length,
                        separatorBuilder: (_, __) =>
                        const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          final template = _quickReplies[idx];
                          return InkWell(
                            onTap: () {
                              _messageController.text = template;
                              _messageController.selection =
                                  TextSelection.fromPosition(
                                    TextPosition(offset: template.length),
                                  );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: const Color(0xFFC7D2FE)),
                              ),
                              child: Text(
                                template,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF4338CA),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            style: const TextStyle(fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText:
                              'Tulis balasan medis untuk pasien...',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF94A3B8),
                              ),
                              fillColor: const Color(0xFFF1F5F9),
                              filled: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFF5B4AF4),
                                Color(0xFF388BFF),
                              ],
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.send_rounded,
                                color: Colors.white, size: 18),
                            onPressed: () => _sendMessage(isEnded),
                          ),
                        ),
                      ],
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

class RingkasanMedisDokterPage extends StatefulWidget {
  final String roomId;
  final String namaPasien;
  final String jamSesi;
  final String initialDiagnosa;
  final String initialResep;
  final bool alreadyEnded;
  final VoidCallback onSavedSuccess;

  const RingkasanMedisDokterPage({
    super.key,
    required this.roomId,
    required this.namaPasien,
    required this.jamSesi,
    this.initialDiagnosa = '',
    this.initialResep = '',
    this.alreadyEnded = false,
    required this.onSavedSuccess,
  });

  @override
  State<RingkasanMedisDokterPage> createState() =>
      _RingkasanMedisDokterPageState();
}

class _RingkasanMedisDokterPageState extends State<RingkasanMedisDokterPage> {
  late final TextEditingController _diagnosaController;
  late final TextEditingController _resepController;
  bool _isSaving = false;

  final List<String> _templateDiagnosa = const [
    'Disarankan cek Gula Darah Puasa (GDP) & HbA1c di lab.',
    'Terapkan pola makan rendah gula & karbohidrat kompleks.',
    'Rutin aktivitas fisik minimal 30 menit per hari.',
    'Segera periksa langsung ke dokter/faskes terdekat.',
  ];

  final List<String> _templateResep = const [
    'Metformin 500mg — 2x1 tablet sesudah makan',
    'Vitamin B Complex — 1x1 tablet pagi hari',
  ];

  @override
  void initState() {
    super.initState();
    _diagnosaController = TextEditingController(text: widget.initialDiagnosa);
    _resepController = TextEditingController(text: widget.initialResep);
  }

  @override
  void dispose() {
    _diagnosaController.dispose();
    _resepController.dispose();
    super.dispose();
  }

  void _appendTemplate(TextEditingController controller, String text) {
    final current = controller.text.trim();
    if (current.contains(text)) return;
    controller.text = current.isEmpty ? text : '$current\n• $text';
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
  }

  Future<void> _simpanRingkasan() async {
    if (_isSaving) return;
    final String diagnosaText = _diagnosaController.text.trim();
    if (diagnosaText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catatan diagnosa / anjuran wajib diisi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.roomId)
          .set({
        'isEnded': true,
        if (!widget.alreadyEnded) 'endedAt': FieldValue.serverTimestamp(),
        'hasSummary': true,
        'diagnosa': diagnosaText,
        'resep': _resepController.text.trim(),
        'summaryUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.pop(context);
      widget.onSavedSuccess();
    } catch (e) {
      debugPrint('Gagal menyimpan ringkasan: $e');
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan ringkasan: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double topPadding = MediaQuery.of(context).padding.top + 10;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(14, topPadding, 16, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF311068),
                  Color(0xFF5B4AF4),
                  Color(0xFF388BFF),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 22),
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.medical_information_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ringkasan Medis Konsultasi',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.namaPasien} • ${widget.jamSesi} WIB',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.fact_check_rounded,
                              size: 18, color: Color(0xFF4F46E5)),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Catatan Diagnosa & Anjuran',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Wajib',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _diagnosaController,
                        maxLines: 4,
                        enabled: !_isSaving,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText:
                          'Tuliskan kesimpulan klinis, saran pemeriksaan lab, atau edukasi gaya hidup untuk pasien...',
                          hintStyle: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF94A3B8),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.all(14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide:
                            const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                                color: Color(0xFF5B4AF4), width: 1.6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Template Anjuran Cepat:',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _templateDiagnosa.map((item) {
                          return InkWell(
                            onTap: _isSaving
                                ? null
                                : () =>
                                _appendTemplate(_diagnosaController, item),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: const Color(0xFFC7D2FE)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.add_rounded,
                                      size: 13, color: Color(0xFF4F46E5)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      item,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF3730A3),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.medication_rounded,
                              size: 18, color: Color(0xFF0D9488)),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Resep Digital / Terapi Obat',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Opsional',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _resepController,
                        maxLines: 3,
                        enabled: !_isSaving,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText:
                          'Contoh: Metformin 500mg (2x1 sesudah makan)...',
                          hintStyle: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF94A3B8),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.all(14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide:
                            const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                                color: Color(0xFF0D9488), width: 1.6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _templateResep.map((obat) {
                          return InkWell(
                            onTap: _isSaving
                                ? null
                                : () => _appendTemplate(_resepController, obat),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDFA),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: const Color(0xFF99F6E4)),
                              ),
                              child: Text(
                                '+ $obat',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, MediaQuery.of(context).padding.bottom + 14),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 5,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _simpanRingkasan,
                    icon: _isSaving
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(Icons.send_rounded,
                        color: Colors.white, size: 17),
                    label: Text(
                      _isSaving
                          ? 'Menyimpan...'
                          : (widget.alreadyEnded
                          ? 'Kirim Ringkasan'
                          : 'Simpan & Akhiri'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LaporanSkriningChatFullPage extends StatefulWidget {
  final String namaPasien;
  final String timeFormatted;
  final ChatDocMap data;
  final bool isEnded;
  final Future<void> Function(String saran, bool isPositif) onKirimSaranKeChat;

  const _LaporanSkriningChatFullPage({
    required this.namaPasien,
    required this.timeFormatted,
    required this.data,
    required this.isEnded,
    required this.onKirimSaranKeChat,
  });

  @override
  State<_LaporanSkriningChatFullPage> createState() =>
      _LaporanSkriningChatFullPageState();
}

class _LaporanSkriningChatFullPageState
    extends State<_LaporanSkriningChatFullPage> {
  late final TextEditingController _saranController;
  late final bool _isPositif;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    final String laporanText = (widget.data['text'] ?? '').toString().trim();
    final String rawRisiko = (widget.data['tingkatRisiko'] ??
        widget.data['hasilPrediksi'] ??
        widget.data['hasilprediksi'] ??
        widget.data['hasillprediksi'] ??
        'Risiko Rendah')
        .toString()
        .trim();

    _isPositif = rawRisiko.toLowerCase().contains('positif') ||
        rawRisiko.toLowerCase().contains('tinggi') ||
        (laporanText.toLowerCase().contains('positif') &&
            !laporanText.toLowerCase().contains('negatif'));

    final String savedSaran = (widget.data['saranDokter'] ??
        widget.data['catatanVerifikasi'] ??
        '')
        .toString()
        .trim();

    final String defaultSaran =
    _isPositif ? _saranChatJikaPositif : _saranChatJikaNegatif;

    _saranController = TextEditingController(
      text: savedSaran.isNotEmpty ? savedSaran : defaultSaran,
    );
  }

  @override
  void dispose() {
    _saranController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String laporanText = (widget.data['text'] ?? '').toString().trim();
    final String rawRisiko =
    (widget.data['tingkatRisiko'] ?? 'Risiko Rendah').toString().trim();

    final String fileName = (widget.data['fileName'] ??
        'Hasil_Skrining_Diabetes_${widget.namaPasien.split(' ').first}.pdf')
        .toString();

    final List<String> lines = laporanText
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final List<String> metaLines = <String>[];
    final List<IndicatorItemMap> daftarIndikator = <IndicatorItemMap>[];
    int jumlahYa = 0;

    for (final line in lines) {
      final lower = line.toLowerCase();
      if (lower.startsWith('laporan hasil skrining') ||
          lower.startsWith('detail jawaban indikator')) {
        continue;
      }

      final bool isNumberedIndicator =
      RegExp(r'^\d+[\.\)]\s*').hasMatch(line);

      if (isNumberedIndicator) {
        String label = line;
        String value = '';
        final colonIdx = line.lastIndexOf(':');
        if (colonIdx != -1 && colonIdx < line.length - 1) {
          label = line.substring(0, colonIdx).trim();
          value = line.substring(colonIdx + 1).trim();
        }
        if (value.toLowerCase() == 'ya') {
          jumlahYa++;
        }
        daftarIndikator.add(<String, String>{
          'label': label,
          'value': value,
        });
      } else {
        metaLines.add(line.startsWith('•') ? line.substring(1).trim() : line);
      }
    }

    final String catatanKlinisSingkat = _isPositif
        ? 'Terdeteksi indikasi risiko tinggi diabetes ($jumlahYa indikator "Ya"). Disarankan melakukan pemeriksaan gula darah puasa (GDP), HbA1c, serta evaluasi lanjutan di fasilitas kesehatan.'
        : 'Hasil skrining menunjukkan risiko rendah ($jumlahYa indikator "Ya"). Tetap pertahankan pola makan seimbang, aktivitas fisik rutin, dan pemantauan berkala.';

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Laporan Hasil Skrining',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Tinjauan lengkap dokumen skrining pasien',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salin Ringkasan',
            icon: const Icon(Icons.copy_rounded,
                color: Color(0xFF4F46E5), size: 20),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: '$fileName\n\n$laporanText'),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Isi laporan skrining disalin ke clipboard.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.picture_as_pdf_rounded,
                      color: Color(0xFFDC2626),
                      size: 25,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Pasien: ${widget.namaPasien} • ${widget.timeFormatted} WIB',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _isPositif
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _isPositif ? 'POSITIF' : 'NEGATIF',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: _isPositif
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RINGKASAN IDENTITAS & KLASIFIKASI',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                    color: Color(0xFF4F46E5),
                  ),
                ),
                const SizedBox(height: 10),
                if (metaLines.isNotEmpty)
                  ...metaLines.map(
                        (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        m,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    'Nama: ${widget.namaPasien}\nStatus Evaluasi: $rawRisiko',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                if (daftarIndikator.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.fact_check_rounded,
                            size: 17, color: Color(0xFF4338CA)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Indikator Terjawab "Ya": $jumlahYa dari ${daftarIndikator.length} pertanyaan',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF3730A3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isPositif
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isPositif
                          ? const Color(0xFFFECACA)
                          : const Color(0xFFBBF7D0),
                    ),
                  ),
                  child: Text(
                    catatanKlinisSingkat,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: _isPositif
                          ? const Color(0xFF991B1B)
                          : const Color(0xFF166534),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (daftarIndikator.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Rincian Jawaban Indikator Skrining',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: daftarIndikator.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  color: Color(0xFFF1F5F9),
                ),
                itemBuilder: (context, idx) {
                  final item = daftarIndikator[idx];
                  final String label = item['label'] ?? '';
                  final String val = item['value'] ?? '';
                  final bool isYa = val.toLowerCase() == 'ya';

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        if (val.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: isYa
                                  ? const Color(0xFFFEE2E2)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              val,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isYa
                                    ? const Color(0xFFB91C1C)
                                    : const Color(0xFF15803D),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          if (!widget.isEnded) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Saran & Tindak Lanjut Dokter',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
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
                          'Otomatis Terisi',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF4F46E5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _saranController,
                    maxLines: 5,
                    enabled: !_isSending,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Tuliskan saran tindak lanjut untuk pasien...',
                      hintStyle: const TextStyle(fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.all(14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                            color: Color(0xFF4F46E5), width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isSending ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Kembali ke Chat',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
              ),
              if (!widget.isEnded) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSending
                        ? null
                        : () async {
                      final String pesanSaran =
                      _saranController.text.trim();
                      if (pesanSaran.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Isi saran tidak boleh kosong.'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                        return;
                      }

                      setState(() => _isSending = true);
                      await widget.onKirimSaranKeChat(
                          pesanSaran, _isPositif);
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: _isSending
                        ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(Icons.send_rounded,
                        size: 16, color: Colors.white),
                    label: Text(
                      _isSending ? 'Mengirim...' : 'Kirim Saran',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}