import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import 'profil_informasi_pribadi_page.dart';
import 'profil_artikel_tersimpan_page.dart';
import 'profil_pengaturan_page.dart';
import 'profil_bantuan_dukungan_page.dart';
import 'profil_keluar_page.dart';

class ProfileScreen extends StatefulWidget {
  final String namaUser;
  final VoidCallback? onBackToHome;

  const ProfileScreen({
    super.key,
    this.namaUser = 'Pengguna',
    this.onBackToHome,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _namaDisplay = '';
  String _emailDisplay = '';
  String? _base64Image;
  int _completedFields = 0;
  static const int _totalRequiredFields = 8;
  bool _isLoading = true;
  bool _isUploadingImage = false;
  bool _isDataChanged = false;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  int _hitungKelengkapan(Map<String, dynamic> data) {
    int count = 0;
    final String nik = (data['nik'] ?? '').toString().trim();
    if (RegExp(r'^\d{16}$').hasMatch(nik)) count++;

    const optionalKeys = [
      'tglLahir',
      'gender',
      'noHp',
      'alamat',
      'pekerjaan',
      'instansi',
      'alergi',
    ];
    for (final key in optionalKeys) {
      if ((data[key] ?? '').toString().trim().isNotEmpty) {
        count++;
      }
    }
    return count;
  }

  Future<void> _fetchUserData() async {
    User? user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      try {
        await user.reload();
        user = FirebaseAuth.instance.currentUser;
      } catch (e) {
        debugPrint("Error reload user auth: $e");
      }
    }

    if (user != null) {
      _emailDisplay = user.email ?? '';
      _namaDisplay = widget.namaUser != 'Pengguna' && widget.namaUser.isNotEmpty
          ? widget.namaUser
          : (_emailDisplay.split('@').first);

      try {
        final DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (userDoc.exists && userDoc.data() != null) {
          final data = userDoc.data() as Map<String, dynamic>;
          if (data.containsKey('nama') && data['nama'].toString().isNotEmpty) {
            _namaDisplay = data['nama'];
          }
          if (data.containsKey('photoBase64') && data['photoBase64'] != null) {
            _base64Image = data['photoBase64'];
          }
          _completedFields = _hitungKelengkapan(data);

          if (_emailDisplay.isNotEmpty &&
              (data['email'] ?? '').toString().trim() != _emailDisplay) {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .set({'email': _emailDisplay}, SetOptions(merge: true));
          }
        } else {
          _completedFields = 0;
        }
      } catch (e) {
        debugPrint("Error memuat data profil: $e");
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 500,
        maxHeight: 500,
      );

      if (image == null) return;

      setState(() {
        _isUploadingImage = true;
      });

      File imageFile = File(image.path);
      List<int> imageBytes = await imageFile.readAsBytes();
      String base64String = base64Encode(imageBytes);

      final User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'photoBase64': base64String,
        }, SetOptions(merge: true));

        setState(() {
          _base64Image = base64String;
          _isDataChanged = true;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Foto profil berhasil diperbarui!'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error mengunggah foto: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui foto profil: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }

  void _showImagePickerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Wrap(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Foto profil',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.camera_alt,
                          color: Color(0xFF5B4AF4)),
                    ),
                    title: const Text('Kamera',
                        style: TextStyle(fontWeight: FontWeight.w500)),
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadImage(ImageSource.camera);
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.photo_library,
                          color: Color(0xFF5B4AF4)),
                    ),
                    title: const Text('Galeri',
                        style: TextStyle(fontWeight: FontWeight.w500)),
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadImage(ImageSource.gallery);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _getInitials(String name) {
    if (name.trim().isEmpty) return 'U';
    List<String> names = name.trim().split(' ');
    if (names.isNotEmpty) {
      return names[0][0].toUpperCase();
    }
    return 'U';
  }

  void _handleBackAction() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, _isDataChanged);
    } else if (widget.onBackToHome != null) {
      widget.onBackToHome!();
    }
  }

  Future<void> _bukaInformasiPribadi() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const InformasiPribadiPage()),
    );
    if (updated == true) {
      _isDataChanged = true;
      await _fetchUserData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double statusBarHeight = MediaQuery.of(context).padding.top;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackAction();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: _isLoading
            ? const Center(
          child: CircularProgressIndicator(color: Color(0xFF5B4AF4)),
        )
            : Column(
          children: [
            _buildTopHeaderArea(statusBarHeight),
            const SizedBox(height: 10),
            Expanded(
              child: _buildMenuList(),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeaderArea(double statusBarHeight) {
    final bool isIncomplete = _completedFields < _totalRequiredFields;
    final double ratio =
    (_completedFields / _totalRequiredFields).clamp(0.0, 1.0);

    return Stack(
      children: [
        Positioned.fill(
          child: ClipPath(
            clipper: _ProfilLiquidClipper(),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF4338CA),
                    Color(0xFF5B4AF4),
                    Color(0xFF388BFF),
                  ],
                  stops: [0.0, 0.5, 1.0],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, statusBarHeight + 8, 20, 14),
          child: Column(
            children: [
              SizedBox(
                height: 36,
                child: Row(
                  children: [
                    InkWell(
                      onTap: _handleBackAction,
                      borderRadius: BorderRadius.circular(50),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Profil Saya',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 34),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isUploadingImage ? null : _showImagePickerModal,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Stack(
                            children: [
                              _buildAvatar(size: 68),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF5B4AF4),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_isUploadingImage)
                            Container(
                              width: 68,
                              height: 68,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black45,
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.2,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Halo, $_namaDisplay 👋',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _emailDisplay,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _bukaInformasiPribadi,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isIncomplete
                                          ? Icons.account_circle_outlined
                                          : Icons.verified_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Kelengkapan Profil',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$_completedFields/$_totalRequiredFields',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        isIncomplete ? 'Lengkapi' : 'Lengkap',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 4.5,
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                                  valueColor:
                                  const AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildAvatar({double size = 68}) {
    if (_base64Image != null && _base64Image!.isNotEmpty) {
      try {
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.85), width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.memory(
              base64Decode(_base64Image!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _buildInitialsAvatar(size),
            ),
          ),
        );
      } catch (_) {}
    }

    return _buildInitialsAvatar(size);
  }

  Widget _buildInitialsAvatar(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Text(
          _getInitials(_namaDisplay),
          style: TextStyle(
            fontSize: size * 0.36,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF5B4AF4),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuList() {
    final bool isIncomplete = _completedFields < _totalRequiredFields;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildMenuItem(
            icon: Icons.person_outline_rounded,
            iconColor: const Color(0xFF5B4AF4),
            bgColor: const Color(0xFFEEF2FF),
            title: 'Informasi Pribadi',
            subtitle: isIncomplete
                ? 'Lengkapi NIK & data diri ($_completedFields/$_totalRequiredFields)'
                : 'Ubah data diri & akun',
            badgeText: isIncomplete ? 'Lengkapi' : null,
            onTap: _bukaInformasiPribadi,
          ),
          _buildMenuItem(
            icon: Icons.bookmark_border_rounded,
            iconColor: const Color(0xFF10B981),
            bgColor: const Color(0xFFECFDF5),
            title: 'Artikel Tersimpan',
            subtitle: 'Daftar bacaan favorit Anda',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const ArtikelTersimpanPage()),
              );
            },
          ),
          _buildMenuItem(
            icon: Icons.settings_outlined,
            iconColor: const Color(0xFFF59E0B),
            bgColor: const Color(0xFFFEF3C7),
            title: 'Pengaturan',
            subtitle: 'Preferensi aplikasi & keamanan',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const PengaturanPage()),
              );
              _isDataChanged = true;
              await _fetchUserData();
            },
          ),
          _buildMenuItem(
            icon: Icons.help_outline_rounded,
            iconColor: const Color(0xFF8B5CF6),
            bgColor: const Color(0xFFF3E8FF),
            title: 'Bantuan & Dukungan',
            subtitle: 'Pusat bantuan & FAQ',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const BantuanDukunganPage()),
              );
            },
          ),
          _buildMenuItem(
            icon: Icons.logout_rounded,
            iconColor: const Color(0xFFEF4444),
            bgColor: const Color(0xFFFEE2E2),
            title: 'Keluar',
            subtitle: 'Keluar dari akun Anda',
            isLogout: true,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const KeluarPage()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? badgeText,
    bool isLogout = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9.5),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9.5),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 21, color: iconColor),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: isLogout
                                    ? const Color(0xFFEF4444)
                                    : Colors.black87,
                              ),
                            ),
                          ),
                          if (badgeText != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                badgeText,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5B4AF4),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: isLogout
                      ? const Color(0xFFEF4444)
                      : const Color(0xFFCBD5E1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfilLiquidClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 34);

    path.quadraticBezierTo(
      size.width * 0.25,
      size.height + 4,
      size.width * 0.5,
      size.height - 24,
    );

    path.quadraticBezierTo(
      size.width * 0.75,
      size.height - 52,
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