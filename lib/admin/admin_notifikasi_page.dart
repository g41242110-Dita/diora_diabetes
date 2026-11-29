import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_activity_notification_service.dart';

/// Halaman Daftar Notifikasi Masuk untuk Admin (dari ikon lonceng di Beranda)
class AdminNotifikasiPage extends StatefulWidget {
  const AdminNotifikasiPage({super.key});

  @override
  State<AdminNotifikasiPage> createState() => _AdminNotifikasiPageState();
}

class _AdminNotifikasiPageState extends State<AdminNotifikasiPage> {
  // 'all' = Semua, 'screening' = Skrining, 'registration' = Pendaftaran, 'feedback' = Kritik & Saran
  String _selectedCategory = 'all';

  bool _isAdminNotification(Map<String, dynamic> data, String? currentUid) {
    final targetRole =
    (data['targetRole'] ?? data['role'] ?? '').toString().toLowerCase();
    final recipientId =
    (data['recipientId'] ?? data['userId'] ?? '').toString();

    if (targetRole == 'admin') return true;
    if (currentUid != null &&
        currentUid.isNotEmpty &&
        recipientId == currentUid) {
      return true;
    }
    return false;
  }

  String _classifyCategory(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString().trim().toLowerCase();
    final title =
    (data['title'] ?? data['judul'] ?? '').toString().toLowerCase();
    final body =
    (data['body'] ?? data['message'] ?? data['pesan'] ?? '')
        .toString()
        .toLowerCase();
    final tabIndex = data['initialTabIndex'];

    if (type == 'feedback' ||
        title.contains('kritik') ||
        title.contains('saran') ||
        body.contains('kritik') ||
        body.contains('saran') ||
        tabIndex == 1) {
      return 'feedback';
    }

    if (type == 'registration' ||
        type == 'user' ||
        title.contains('pendaftaran') ||
        title.contains('daftar') ||
        title.contains('pengguna baru') ||
        body.contains('mendaftar') ||
        body.contains('registrasi')) {
      return 'registration';
    }

    return 'screening';
  }

  String _categoryLabel(String category) {
    switch (category) {
      case 'screening':
        return 'Skrining';
      case 'registration':
        return 'Pendaftaran';
      case 'feedback':
        return 'Kritik & Saran';
      case 'all':
      default:
        return 'Semua';
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'screening':
        return Icons.monitor_heart_rounded;
      case 'registration':
        return Icons.person_add_alt_1_rounded;
      case 'feedback':
        return Icons.forum_rounded;
      case 'all':
      default:
        return Icons.notifications_active_rounded;
    }
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'screening':
        return const Color(0xFF4F46E5);
      case 'registration':
        return const Color(0xFF2563EB);
      case 'feedback':
        return const Color(0xFF0D9488);
      case 'all':
      default:
        return const Color(0xFF4F46E5);
    }
  }

  DateTime _parseTimestamp(Map<String, dynamic> data) {
    final raw = data['createdAt'] ?? data['created_at'] ?? data['timestamp'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _formatDate(DateTime dt) {
    if (dt.millisecondsSinceEpoch == 0) return 'Baru saja';
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} · $hour:$minute';
  }

  Future<void> _markAllAsRead(List<QueryDocumentSnapshot> docs) async {
    final batch = FirebaseFirestore.instance.batch();
    bool hasUpdates = false;
    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final isRead = data['isRead'] == true || data['read'] == true;
      if (!isRead) {
        batch.update(doc.reference, {'isRead': true});
        hasUpdates = true;
      }
    }
    if (hasUpdates) {
      await batch.commit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      body: Column(
        children: [
          _buildWaveHeader(context, currentUid),
          _buildDropdownFilter(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('notifications')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
                  );
                }

                final allAdminDocs = (snapshot.hasData
                    ? snapshot.data!.docs
                    : const <QueryDocumentSnapshot>[])
                    .where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return _isAdminNotification(data, currentUid);
                })
                    .toList()
                  ..sort((a, b) {
                    final dtA = _parseTimestamp(a.data() as Map<String, dynamic>);
                    final dtB = _parseTimestamp(b.data() as Map<String, dynamic>);
                    return dtB.compareTo(dtA);
                  });

                final filteredDocs = _selectedCategory == 'all'
                    ? allAdminDocs
                    : allAdminDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return _classifyCategory(data) == _selectedCategory;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return _buildEmptyState();
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: filteredDocs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = filteredDocs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final category = _classifyCategory(data);
                    final title =
                    (data['title'] ?? data['judul'] ?? 'Notifikasi')
                        .toString();
                    final body = (data['body'] ??
                        data['message'] ??
                        data['pesan'] ??
                        '')
                        .toString();
                    final isRead =
                        data['isRead'] == true || data['read'] == true;
                    final dt = _parseTimestamp(data);
                    final accentColor = _categoryColor(category);

                    return InkWell(
                      onTap: () {
                        if (!isRead) {
                          doc.reference.update({'isRead': true});
                        }
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color:
                          isRead ? Colors.white : const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isRead
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFFC7D2FE),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: isRead
                                    ? const Color(0xFFF1F5F9)
                                    : accentColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _categoryIcon(category),
                                size: 18,
                                color: isRead ? accentColor : Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                          accentColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          _categoryLabel(category),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: accentColor,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (!isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFE11D48),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: isRead
                                          ? FontWeight.w700
                                          : FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                  if (body.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      body,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF475569),
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Text(
                                    _formatDate(dt),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF94A3B8),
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
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaveHeader(BuildContext context, String? currentUid) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        ClipPath(
          clipper: _NotifWaveHeaderClipper(offsetY: 10),
          child: Container(
            width: double.infinity,
            height: topPadding + 92,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF4F46E5).withValues(alpha: 0.22),
                  const Color(0xFF38BDF8).withValues(alpha: 0.22),
                ],
              ),
            ),
          ),
        ),
        ClipPath(
          clipper: _NotifWaveHeaderClipper(offsetY: 0),
          child: Container(
            width: double.infinity,
            height: topPadding + 82,
            padding: EdgeInsets.fromLTRB(8, topPadding + 4, 12, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF4338CA),
                  Color(0xFF4F46E5),
                  Color(0xFF3B82F6),
                ],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
                const Expanded(
                  child: Text(
                    'Notifikasi Admin',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('notifications')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const SizedBox.shrink();
                    final adminDocs = snapshot.data!.docs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return _isAdminNotification(data, currentUid);
                    }).toList();

                    final hasUnread = adminDocs.any((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return !(data['isRead'] == true || data['read'] == true);
                    });

                    if (!hasUnread) return const SizedBox.shrink();

                    return TextButton(
                      onPressed: () => _markAllAsRead(adminDocs),
                      child: const Text(
                        'Tandai Dibaca',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownFilter() {
    const options = [
      ('all', 'Semua'),
      ('screening', 'Skrining'),
      ('registration', 'Pendaftaran'),
      ('feedback', 'Kritik & Saran'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _selectedCategory,
            isExpanded: true,
            borderRadius: BorderRadius.circular(20),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF4F46E5),
            ),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
            items: options.map((opt) {
              return DropdownMenuItem<String>(
                value: opt.$1,
                child: Text(opt.$2),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _selectedCategory = value;
              });
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final label = _selectedCategory == 'all'
        ? 'Belum ada notifikasi'
        : 'Belum ada notifikasi ${_categoryLabel(_selectedCategory).toLowerCase()}';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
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
                Icons.notifications_off_outlined,
                size: 34,
                color: Color(0xFF4F46E5),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Notifikasi aktivitas pengguna akan muncul di halaman ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifWaveHeaderClipper extends CustomClipper<Path> {
  final double offsetY;
  const _NotifWaveHeaderClipper({this.offsetY = 0});

  @override
  Path getClip(Size size) {
    final path = Path();
    final h = size.height - offsetY;
    path.lineTo(0, h - 18);
    path.quadraticBezierTo(
        size.width * 0.25, h + 4, size.width * 0.52, h - 12);
    path.quadraticBezierTo(size.width * 0.80, h - 26, size.width, h - 8);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _NotifWaveHeaderClipper oldClipper) {
    return oldClipper.offsetY != offsetY;
  }
}

/// Halaman Pengaturan On/Off Notifikasi Admin (dari menu Notifikasi di Profil)
class NotifikasiAplikasiAdminPage extends StatefulWidget {
  const NotifikasiAplikasiAdminPage({super.key});

  @override
  State<NotifikasiAplikasiAdminPage> createState() =>
      _NotifikasiAplikasiAdminPageState();
}

class _NotifikasiAplikasiAdminPageState
    extends State<NotifikasiAplikasiAdminPage> {
  bool _aktifkanNotifikasi = true;
  bool _notifikasiAktivitasUser = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    await AdminActivityNotificationService.instance.loadPreferences();
    if (!mounted) return;
    setState(() {
      _aktifkanNotifikasi =
          AdminActivityNotificationService.instance.aktifkanNotifikasi;
      _notifikasiAktivitasUser =
          AdminActivityNotificationService.instance.notifikasiAktivitasUser;
      _isLoading = false;
    });
  }

  Future<void> _updatePrefs() async {
    await AdminActivityNotificationService.instance.setPreferences(
      aktifkanNotifikasi: _aktifkanNotifikasi,
      notifikasiAktivitasUser: _notifikasiAktivitasUser,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        title: const Text(
          'Pengaturan Notifikasi',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
      )
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: SwitchListTile(
              value: _aktifkanNotifikasi,
              activeTrackColor: const Color(0xFF4F46E5),
              title: const Text(
                'Aktifkan Notifikasi Admin',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
              subtitle: const Text(
                'Izinkan pemberitahuan pop-up & suara di perangkat',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              onChanged: (val) async {
                setState(() {
                  _aktifkanNotifikasi = val;
                  if (!val) _notifikasiAktivitasUser = false;
                });
                await _updatePrefs();
              },
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: SwitchListTile(
              value: _notifikasiAktivitasUser && _aktifkanNotifikasi,
              activeTrackColor: const Color(0xFF4F46E5),
              title: const Text(
                'Notifikasi Aktivitas Pengguna',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
              subtitle: const Text(
                'Pendaftaran baru, skrining baru, dan kritik & saran',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              onChanged: !_aktifkanNotifikasi
                  ? null
                  : (val) async {
                setState(() {
                  _notifikasiAktivitasUser = val;
                });
                await _updatePrefs();
              },
            ),
          ),
        ],
      ),
    );
  }
}