import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'dokter_jadwal_praktik_page.dart';

typedef NotifMap = Map<String, dynamic>;

class DokterNotifikasiPage extends StatelessWidget {
  final String doctorId;
  final ValueChanged<int>? onNavigateToTab;

  const DokterNotifikasiPage({
    super.key,
    required this.doctorId,
    this.onNavigateToTab,
  });

  bool _isPesanPasienKeDokter(NotifMap data, String roomId) {
    final String senderId =
    (data['senderId'] ?? data['sender_id'] ?? '').toString().trim();
    final String senderRole =
    (data['senderRole'] ?? data['role'] ?? '').toString().toLowerCase();

    if (senderRole == 'dokter' || senderRole == 'doctor') return false;
    if (senderId.isNotEmpty && senderId == doctorId) return false;

    if (roomId.isNotEmpty) {
      return roomId.contains('_${doctorId}_') ||
          roomId.endsWith('_$doctorId') ||
          roomId.startsWith('${doctorId}_');
    }

    return true;
  }

  String _formatWaktuSingkat(DateTime dt) {
    final String jam = dt.hour.toString().padLeft(2, '0');
    final String menit = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} $jam:$menit';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Pemberitahuan Aktivitas',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: Color(0xFF0F172A),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream:
        FirebaseFirestore.instance.collectionGroup('messages').snapshots(),
        builder: (context, msgSnapshot) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('consultation_bookings')
                .where('doctor_id', isEqualTo: doctorId)
                .snapshots(),
            builder: (context, bookingSnapshot) {
              return StreamBuilder<QuerySnapshot>(
                stream:
                FirebaseFirestore.instance.collection('doctors').snapshots(),
                builder: (context, doctorsSnapshot) {
                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('notifications')
                        .where('recipient_id', isEqualTo: doctorId)
                        .snapshots(),
                    builder: (context, shiftNotifSnapshot) {
                      return StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('doctors')
                            .doc(doctorId)
                            .collection('reviews')
                            .snapshots(),
                        builder: (context, reviewSnapshot) {
                          if (msgSnapshot.connectionState ==
                              ConnectionState.waiting &&
                              !msgSnapshot.hasData &&
                              !bookingSnapshot.hasData &&
                              !shiftNotifSnapshot.hasData &&
                              !reviewSnapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(
                                  color: Color(0xFF6366F1)),
                            );
                          }

                          final List<NotifMap> pinnedTopItems = [];
                          final List<NotifMap> chronologicalItems = [];

                          final Map<String, String> doctorNamesById = {};
                          if (doctorsSnapshot.hasData) {
                            for (final d in doctorsSnapshot.data!.docs) {
                              final map = d.data() as NotifMap? ?? {};
                              doctorNamesById[d.id] =
                                  (map['nama'] ?? 'Dokter Lain').toString();
                            }
                          }

                          // 1. Tawaran / Status Gantikan Shift dari dokter lain
                          // - Belum digantikan -> pinnedTopItems (paling atas)
                          // - Sudah digantikan -> chronologicalItems sesuai jam/tanggal saat digantikan
                          if (doctorsSnapshot.hasData) {
                            for (final doc in doctorsSnapshot.data!.docs) {
                              if (doc.id == doctorId) continue;
                              final otherData = doc.data() as NotifMap;
                              final String namaDokterLain =
                              (otherData['nama'] ?? 'Dokter Lain')
                                  .toString();
                              final NotifMap schedule =
                                  (otherData['jadwal_shift'] as NotifMap?) ??
                                      {};

                              schedule.forEach((hari, value) {
                                if (value is NotifMap) {
                                  final bool isActive =
                                      value['isActive'] ?? true;
                                  final bool butuhPengganti =
                                      value['butuhPengganti'] ?? (!isActive);

                                  final String penggantiId =
                                  (value['replacedByDoctorId'] ??
                                      value['penggantiDoctorId'] ??
                                      value['penggantiId'] ??
                                      value['digantikanOlehId'] ??
                                      '')
                                      .toString()
                                      .trim();
                                  String penggantiNama =
                                  (value['replacedByDoctorName'] ??
                                      value['penggantiNama'] ??
                                      value['digantikanOleh'] ??
                                      '')
                                      .toString()
                                      .trim();
                                  if (penggantiNama.isEmpty &&
                                      penggantiId.isNotEmpty) {
                                    penggantiNama =
                                        doctorNamesById[penggantiId] ??
                                            'Dokter Lain';
                                  }

                                  final bool sudahDigantikan =
                                      value['isReplaced'] == true ||
                                          value['sudahDigantikan'] == true ||
                                          penggantiId.isNotEmpty ||
                                          penggantiNama.isNotEmpty;

                                  if ((!isActive && butuhPengganti) ||
                                      sudahDigantikan) {
                                    final String namaShift =
                                    (value['namaShift'] ?? 'Shift')
                                        .toString();
                                    final bool digantikanOlehSaya =
                                        penggantiId == doctorId;

                                    if (sudahDigantikan) {
                                      final String infoPengganti =
                                      digantikanOlehSaya
                                          ? 'Anda sendiri'
                                          : (penggantiNama.isNotEmpty
                                          ? penggantiNama
                                          : 'dokter lain');

                                      final Timestamp? replacedTs =
                                      value['replacedAt'] as Timestamp?;
                                      final DateTime sortTime =
                                          replacedTs?.toDate() ??
                                              DateTime.now();

                                      chronologicalItems.add({
                                        'title': 'Shift Sudah Digantikan',
                                        'subtitle':
                                        'Jadwal $namaDokterLain di hari $hari ($namaShift) sudah digantikan oleh $infoPengganti.',
                                        'timeLabel': _formatWaktuSingkat(sortTime),
                                        'sortTime': sortTime,
                                        'statusBadge': 'Sudah Digantikan',
                                        'statusColor': const Color(0xFF059669),
                                        'statusBgColor':
                                        const Color(0xFFD1FAE5),
                                        'icon': Icons.check_circle_rounded,
                                        'iconColor': const Color(0xFF059669),
                                        'bgIconColor': const Color(0xFFD1FAE5),
                                        'openJadwal': true,
                                      });
                                    } else {
                                      pinnedTopItems.add({
                                        'title': 'Tawaran Gantikan Shift',
                                        'subtitle':
                                        'Jadwal $namaDokterLain di hari $hari ($namaShift) sedang OFF dan tersedia untuk digantikan.',
                                        'timeLabel': hari,
                                        'statusBadge': 'Tersedia',
                                        'statusColor': const Color(0xFFD97706),
                                        'statusBgColor':
                                        const Color(0xFFFEF3C7),
                                        'icon': Icons.swap_horiz_rounded,
                                        'iconColor': const Color(0xFFD97706),
                                        'bgIconColor': const Color(0xFFFEF3C7),
                                        'openJadwal': true,
                                      });
                                    }
                                  }
                                }
                              });
                            }
                          }

                          // 2. Pemberitahuan Shift dari Koleksi notifications
                          if (shiftNotifSnapshot.hasData) {
                            for (final doc in shiftNotifSnapshot.data!.docs) {
                              final data = doc.data() as NotifMap;
                              final Timestamp? ts =
                              data['created_at'] as Timestamp?;
                              final DateTime sortTime = ts?.toDate() ??
                                  DateTime.fromMillisecondsSinceEpoch(0);

                              chronologicalItems.add({
                                'title': (data['title'] ??
                                    'Shift Digantikan Dokter Lain')
                                    .toString(),
                                'subtitle': (data['message'] ?? '').toString(),
                                'timeLabel': ts != null
                                    ? _formatWaktuSingkat(ts.toDate())
                                    : (data['hari'] ?? 'Baru saja').toString(),
                                'sortTime': sortTime,
                                'icon': Icons.swap_calls_rounded,
                                'iconColor': const Color(0xFF4338CA),
                                'bgIconColor': const Color(0xFFEEF2FF),
                                'openJadwal': true,
                              });
                            }
                          }

                          // 3. Pemberitahuan Chat & Laporan Skrining PDF Pasien
                          if (msgSnapshot.hasData) {
                            for (final doc in msgSnapshot.data!.docs) {
                              final data = doc.data() as NotifMap;
                              final String roomId =
                                  doc.reference.parent.parent?.id ?? '';
                              if (!_isPesanPasienKeDokter(data, roomId)) {
                                continue;
                              }

                              final bool isSummary =
                                  data['isScreeningSummary'] == true;
                              final Timestamp? ts =
                              data['timestamp'] as Timestamp?;
                              final DateTime sortTime = ts?.toDate() ??
                                  DateTime.fromMillisecondsSinceEpoch(0);

                              final String namaFile = (data['fileName'] ??
                                  'Laporan_Skrining_Pasien.pdf')
                                  .toString();
                              final String risiko =
                              (data['tingkatRisiko'] ?? '').toString();

                              chronologicalItems.add({
                                'title': isSummary
                                    ? 'Laporan Skrining PDF Masuk'
                                    : 'Pesan Konsultasi Pasien',
                                'subtitle': isSummary
                                    ? '$namaFile${risiko.isNotEmpty ? ' • $risiko' : ''}'
                                    : (data['text'] ?? '').toString(),
                                'timeLabel': ts != null
                                    ? _formatWaktuSingkat(ts.toDate())
                                    : 'Baru saja',
                                'sortTime': sortTime,
                                'icon': isSummary
                                    ? Icons.picture_as_pdf_rounded
                                    : Icons.chat_bubble_rounded,
                                'iconColor': isSummary
                                    ? Colors.redAccent
                                    : const Color(0xFF6366F1),
                                'bgIconColor': isSummary
                                    ? Colors.red.shade50
                                    : const Color(0xFFEEF2FF),
                                'targetIndex': isSummary ? 1 : 2,
                              });
                            }
                          }

                          // 4. Pemberitahuan Booking Konsultasi Pasien
                          if (bookingSnapshot.hasData) {
                            for (final doc in bookingSnapshot.data!.docs) {
                              final data = doc.data() as NotifMap;
                              final String pasien = (data['user_id'] ??
                                  data['bookedByUserId'] ??
                                  'Pasien')
                                  .toString();
                              final String tanggal =
                              (data['booking_date'] ?? '').toString();
                              final String jam =
                              (data['booking_time'] ?? '').toString();
                              final Timestamp? ts =
                              (data['created_at'] ?? data['timestamp'])
                              as Timestamp?;
                              final DateTime sortTime = ts?.toDate() ??
                                  DateTime.tryParse(tanggal) ??
                                  DateTime.fromMillisecondsSinceEpoch(0);

                              chronologicalItems.add({
                                'title': 'Booking Konsultasi Baru',
                                'subtitle':
                                '$pasien memesan sesi $jam WIB pada tanggal $tanggal.',
                                'timeLabel': ts != null
                                    ? _formatWaktuSingkat(ts.toDate())
                                    : tanggal,
                                'sortTime': sortTime,
                                'icon': Icons.event_available_rounded,
                                'iconColor': const Color(0xFF059669),
                                'bgIconColor': const Color(0xFFD1FAE5),
                                'targetIndex': 2,
                              });
                            }
                          }

                          // 5. Pemberitahuan Ulasan & Rating Pasien
                          if (reviewSnapshot.hasData) {
                            for (final doc in reviewSnapshot.data!.docs) {
                              final data = doc.data() as NotifMap;
                              final String pasien = (data['namaUser'] ??
                                  data['userId'] ??
                                  'Pasien')
                                  .toString();
                              final String rating =
                              (data['rating'] ?? '5').toString();
                              final String ulasan =
                              (data['ulasan'] ?? '').toString().trim();
                              final Timestamp? ts =
                              data['createdAt'] as Timestamp?;
                              final DateTime sortTime = ts?.toDate() ??
                                  DateTime.fromMillisecondsSinceEpoch(0);

                              chronologicalItems.add({
                                'title': 'Ulasan Pasien Baru ($rating ★)',
                                'subtitle': ulasan.isNotEmpty
                                    ? '$pasien memberi $rating bintang: "$ulasan"'
                                    : '$pasien memberikan rating $rating bintang untuk konsultasi Anda.',
                                'timeLabel': ts != null
                                    ? _formatWaktuSingkat(ts.toDate())
                                    : 'Baru saja',
                                'sortTime': sortTime,
                                'icon': Icons.star_rounded,
                                'iconColor': const Color(0xFFF59E0B),
                                'bgIconColor': const Color(0xFFFEF3C7),
                                'targetIndex': 4,
                              });
                            }
                          }

                          // Urutkan aktivitas dari jam paling awal ke jam terbaru
                          chronologicalItems.sort((a, b) =>
                              (a['sortTime'] as DateTime)
                                  .compareTo(b['sortTime'] as DateTime));

                          final List<NotifMap> items = [
                            ...pinnedTopItems,
                            ...chronologicalItems,
                          ];

                          if (items.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.notifications_off_rounded,
                                      size: 64, color: Colors.grey.shade300),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Belum ada pemberitahuan aktivitas saat ini.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          return ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final IconData icon = item['icon'] as IconData;
                              final Color iconColor =
                              item['iconColor'] as Color;
                              final Color bgIconColor =
                              item['bgIconColor'] as Color;
                              final String? statusBadge =
                              item['statusBadge'] as String?;
                              final Color? statusColor =
                              item['statusColor'] as Color?;
                              final Color? statusBgColor =
                              item['statusBgColor'] as Color?;

                              return InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () {
                                  if (item['openJadwal'] == true) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            DokterJadwalPraktikPage(
                                                doctorId: doctorId),
                                      ),
                                    );
                                    return;
                                  }

                                  final int? targetIdx =
                                  item['targetIndex'] as int?;
                                  if (targetIdx != null) {
                                    onNavigateToTab?.call(targetIdx);
                                    Navigator.pop(context);
                                  }
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.03),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                    border: Border.all(
                                        color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: bgIconColor,
                                          borderRadius:
                                          BorderRadius.circular(12),
                                        ),
                                        child: Icon(icon,
                                            color: iconColor, size: 22),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item['title'] as String,
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                      FontWeight.w900,
                                                      color: Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  item['timeLabel'] as String,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFF94A3B8),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              item['subtitle'] as String,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF475569),
                                                height: 1.35,
                                              ),
                                            ),
                                            if (statusBadge != null &&
                                                statusColor != null &&
                                                statusBgColor != null) ...[
                                              const SizedBox(height: 8),
                                              Container(
                                                padding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: statusBgColor,
                                                  borderRadius:
                                                  BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  statusBadge,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: statusColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}