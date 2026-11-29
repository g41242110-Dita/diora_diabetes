import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';
import 'ringkasan_konsultasi_page.dart';
import 'beranda_page.dart';
import 'rating_dialog.dart';

class KonsultasiSelesaiPage extends StatelessWidget {
  final Doctor doctor;
  final String namaUser;
  final String roomId;
  final String currentUserId;

  const KonsultasiSelesaiPage({
    super.key,
    required this.doctor,
    this.namaUser = 'Pengguna',
    this.roomId = '',
    this.currentUserId = '',
  });

  String _getFormattedDateTime() {
    final now = DateTime.now();
    final List<String> months = const [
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
    final day = now.day.toString().padLeft(2, '0');
    final month = months[now.month - 1];
    final year = now.year;
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');

    return '$day $month $year   $hour.$minute';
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

  Future<void> _handleKembaliKeBeranda(
      BuildContext context, bool streamIsRated) async {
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
    final dateTimeStr = _getFormattedDateTime();

    return StreamBuilder<DocumentSnapshot>(
      stream: roomId.trim().isNotEmpty
          ? FirebaseFirestore.instance
          .collection('chats')
          .doc(roomId.trim())
          .snapshots()
          : const Stream.empty(),
      builder: (context, snapshot) {
        final Map<String, dynamic> roomData =
        (snapshot.hasData && snapshot.data!.exists)
            ? (snapshot.data!.data() as Map<String, dynamic>? ?? {})
            : <String, dynamic>{};

        final bool isRated = roomData['isRated'] == true;
        final String ringkasanDokter = (roomData['ringkasanKonsultasi'] ??
            roomData['ringkasan'] ??
            roomData['catatanDokter'] ??
            roomData['diagnosa'] ??
            '')
            .toString()
            .trim();
        final bool adaRingkasanDokter =
            roomData['hasSummary'] == true || ringkasanDokter.isNotEmpty;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF6679F4)),
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BerandaPage(namaUser: namaUser),
                  ),
                      (route) => false,
                );
              },
            ),
            title: const Text(
              'Konsultasi Selesai',
              style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 32,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          children: [
                            const SizedBox(height: 12),
                            Container(
                              height: 128,
                              width: 128,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFE2E7FF),
                              ),
                              child: const Icon(
                                Icons.medical_services_outlined,
                                size: 64,
                                color: Color(0xFF6679F4),
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Konsultasi Telah Berakhir',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Sesi chat telah ditutup dan tidak dapat menerima pesan baru. Anda dapat meninjau riwayat serta ringkasan hasil konsultasi.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    radius: 24,
                                    backgroundColor: Color(0xFFE2E7FF),
                                    child: Icon(
                                      Icons.person,
                                      size: 28,
                                      color: Color(0xFF6679F4),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          doctor.nama,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          doctor.spesialis,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          dateTimeStr,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: adaRingkasanDokter
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: adaRingkasanDokter
                                      ? const Color(0xFFA7F3D0)
                                      : const Color(0xFFFDE68A),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    adaRingkasanDokter
                                        ? Icons.check_circle_rounded
                                        : Icons.hourglass_top_rounded,
                                    size: 18,
                                    color: adaRingkasanDokter
                                        ? const Color(0xFF059669)
                                        : const Color(0xFFD97706),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      adaRingkasanDokter
                                          ? 'Ringkasan konsultasi dari dokter sudah tersedia.'
                                          : 'Menunggu dokter melengkapi catatan ringkasan konsultasi...',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: adaRingkasanDokter
                                            ? const Color(0xFF065F46)
                                            : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Column(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                      color: Color(0xFF6679F4), width: 1.5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          RingkasanKonsultasiPage(
                                            doctor: doctor,
                                            namaUser: namaUser,
                                            roomId: roomId,
                                            currentUserId: currentUserId,
                                          ),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Lihat Ringkasan Konsultasi',
                                  style: TextStyle(
                                    color: Color(0xFF6679F4),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF6679F4),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  elevation: 0,
                                ),
                                onPressed: () =>
                                    _handleKembaliKeBeranda(context, isRated),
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
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}