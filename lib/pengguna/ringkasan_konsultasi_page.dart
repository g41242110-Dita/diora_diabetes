import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';
import 'beranda_page.dart';
import 'rating_dialog.dart';

class RingkasanKonsultasiPage extends StatelessWidget {
  final Doctor doctor;
  final String namaUser;
  final String roomId;
  final String currentUserId;

  const RingkasanKonsultasiPage({
    super.key,
    required this.doctor,
    this.namaUser = 'Pengguna',
    this.roomId = '',
    this.currentUserId = '',
  });

  String _formatTanggal(dynamic rawTs) {
    if (rawTs is! Timestamp) return '-';
    final dt = rawTs.toDate();
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ];
    final d = dt.day.toString().padLeft(2, '0');
    final m = months[dt.month - 1];
    return '$d $m ${dt.year}';
  }

  Future<bool> _cekSudahPernahRating() async {
    final String cleanRoomId = roomId.trim();
    if (cleanRoomId.isNotEmpty) {
      try {
        final chatSnap = await FirebaseFirestore.instance
            .collection('chats')
            .doc(cleanRoomId)
            .get();
        if (chatSnap.exists && chatSnap.data()?['isRated'] == true) {
          return true;
        }
      } catch (_) {}
    }

    try {
      String targetDocId = doctor.id.trim();
      final doctorsCol = FirebaseFirestore.instance.collection('doctors');
      final directDoc = await doctorsCol.doc(targetDocId).get();
      if (!directDoc.exists && doctor.nama.trim().isNotEmpty) {
        final byName = await doctorsCol
            .where('nama', isEqualTo: doctor.nama.trim())
            .limit(1)
            .get();
        if (byName.docs.isNotEmpty) {
          targetDocId = byName.docs.first.id;
        }
      }

      if (cleanRoomId.isNotEmpty) {
        final byRoom = await doctorsCol
            .doc(targetDocId)
            .collection('reviews')
            .where('roomId', isEqualTo: cleanRoomId)
            .limit(1)
            .get();
        if (byRoom.docs.isNotEmpty) return true;
      }

      final String uid = currentUserId.trim().isNotEmpty
          ? currentUserId.trim()
          : namaUser.trim();
      if (uid.isNotEmpty) {
        final byUser = await doctorsCol
            .doc(targetDocId)
            .collection('reviews')
            .where('userId', isEqualTo: uid)
            .get();
        final now = DateTime.now();
        for (final doc in byUser.docs) {
          final ts = doc.data()['createdAt'];
          if (ts is Timestamp) {
            final dt = ts.toDate();
            if (dt.year == now.year &&
                dt.month == now.month &&
                dt.day == now.day) {
              return true;
            }
          }
        }
      }
    } catch (_) {}

    return false;
  }

  Future<void> _openRatingDialog(BuildContext context, bool streamIsRated) async {
    void goBeranda() {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => BerandaPage(
            namaUser: namaUser,
          ),
        ),
            (route) => false,
      );
    }

    if (streamIsRated || await _cekSudahPernahRating()) {
      if (context.mounted) goBeranda();
      return;
    }

    if (!context.mounted) return;
    final bool? submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => RatingDialog(
        doctor: doctor,
        currentUserId: currentUserId,
        namaUser: namaUser,
        roomId: roomId,
      ),
    );

    if (submitted != null && roomId.trim().isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(roomId.trim())
            .set({'isRated': true}, SetOptions(merge: true));
      } catch (_) {}
    }

    if (context.mounted) {
      goBeranda();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String cleanRoomId = roomId.trim();

    return StreamBuilder<DocumentSnapshot>(
      stream: cleanRoomId.isNotEmpty
          ? FirebaseFirestore.instance
          .collection('chats')
          .doc(cleanRoomId)
          .snapshots()
          : const Stream.empty(),
      builder: (context, chatSnapshot) {
        final Map<String, dynamic> chatData =
        (chatSnapshot.hasData && chatSnapshot.data!.exists)
            ? (chatSnapshot.data!.data() as Map<String, dynamic>? ?? {})
            : <String, dynamic>{};

        final bool isRated = chatData['isRated'] == true;
        final String diagnosaDokter = (chatData['diagnosa'] ??
            chatData['ringkasanKonsultasi'] ??
            chatData['catatanDokter'] ??
            '')
            .toString()
            .trim();
        final String resepDokter =
        (chatData['resep'] ?? '').toString().trim();
        final bool sudahDiisiDokter = diagnosaDokter.isNotEmpty;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF6679F4)),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Ringkasan Konsultasi',
              style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Hasil Skrining Terakhir',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 12),
                            StreamBuilder<QuerySnapshot>(
                              stream: FirebaseFirestore.instance
                                  .collection('screening_results')
                                  .snapshots(),
                              builder: (context, skriningSnap) {
                                String hasil = 'Belum ada data skrining';
                                String tanggal = '-';

                                if (skriningSnap.hasData &&
                                    skriningSnap.data!.docs.isNotEmpty) {
                                  final allDocs =
                                  skriningSnap.data!.docs.toList();
                                  final target = (currentUserId.trim().isNotEmpty
                                      ? currentUserId.trim()
                                      : namaUser.trim())
                                      .toLowerCase();

                                  final matched = allDocs.where((d) {
                                    final map =
                                        d.data() as Map<String, dynamic>? ?? {};
                                    final namaDb = (map['nama'] ?? '')
                                        .toString()
                                        .trim()
                                        .toLowerCase();
                                    return namaDb.isNotEmpty &&
                                        (namaDb == target ||
                                            namaDb.contains(target));
                                  }).toList();

                                  final listToUse =
                                  matched.isNotEmpty ? matched : allDocs;
                                  listToUse.sort((a, b) {
                                    final mapA =
                                        a.data() as Map<String, dynamic>? ?? {};
                                    final mapB =
                                        b.data() as Map<String, dynamic>? ?? {};
                                    final tsA = mapA['created_at'] ??
                                        mapA['timestamp'];
                                    final tsB = mapB['created_at'] ??
                                        mapB['timestamp'];
                                    if (tsA is Timestamp && tsB is Timestamp) {
                                      return tsB.compareTo(tsA);
                                    }
                                    return 0;
                                  });

                                  final latest = listToUse.first.data()
                                  as Map<String, dynamic>? ??
                                      {};
                                  hasil = (latest['hasilPrediksi'] ??
                                      latest['hasilprediksi'] ??
                                      latest['statusEvaluasi'] ??
                                      'Risiko Rendah')
                                      .toString();
                                  tanggal = _formatTanggal(
                                      latest['created_at'] ??
                                          latest['timestamp']);
                                }

                                final bool isPositif =
                                    hasil.toLowerCase().contains('positif') ||
                                        hasil.toLowerCase().contains('tinggi');

                                return Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Hasil Skrining',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: Color(0xFF64748B)),
                                        ),
                                        Text(
                                          hasil,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: isPositif
                                                ? const Color(0xFFDC2626)
                                                : const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Tanggal Skrining',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: Color(0xFF64748B)),
                                        ),
                                        Text(
                                          tanggal,
                                          style: const TextStyle(
                                              fontSize: 13,
                                              color: Color(0xFF64748B)),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Divider(),
                            ),
                            const Text(
                              'Kesimpulan & Anjuran Dokter',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (!sudahDiisiDokter)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: const Color(0xFFFDE68A)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.hourglass_top_rounded,
                                        size: 20, color: Color(0xFFD97706)),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Dokter belum mengisi ringkasan konsultasi. Halaman ini akan otomatis diperbarui setelah dokter menyimpannya.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF92400E),
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else ...[
                              Text(
                                diagnosaDokter,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF1E293B),
                                  height: 1.5,
                                ),
                              ),
                              if (resepDokter.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                const Text(
                                  'Resep Digital / Obat',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: const Color(0xFFC7D2FE)),
                                  ),
                                  child: Text(
                                    resepDokter,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF3730A3),
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF5B71F3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () => _openRatingDialog(context, isRated),
                      child: const Text(
                        'Kembali ke Beranda',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}