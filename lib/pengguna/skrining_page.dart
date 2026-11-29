import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'skrining2_page.dart';

class SkriningPage extends StatefulWidget {
  final VoidCallback? onBackToHome;

  const SkriningPage({super.key, this.onBackToHome});

  @override
  State<SkriningPage> createState() => _SkriningPageState();
}

class _SkriningPageState extends State<SkriningPage>
    with TickerProviderStateMixin {
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _umurController = TextEditingController();

  late AnimationController _bgAnimController;
  late AnimationController _waveLoopController;
  late AnimationController _pulseController;
  late AnimationController _entryController;
  late Animation<double> _cardFadeAnim;
  late Animation<Offset> _cardSlideAnim;

  String? _jenisKelamin;
  bool _showErrorBanner = false;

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
    _namaController.dispose();
    _umurController.dispose();
    _bgAnimController.dispose();
    _waveLoopController.dispose();
    _pulseController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  void _validateAndNavigate() {
    final String nama = _namaController.text.trim();
    final String umur = _umurController.text.trim();

    if (nama.isEmpty || umur.isEmpty || _jenisKelamin == null) {
      setState(() {
        _showErrorBanner = true;
      });
      return;
    }

    setState(() {
      _showErrorBanner = false;
    });

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Skrining2Page(
          nama: nama,
          umur: umur,
          jenisKelamin: _jenisKelamin!,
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
                        painter: _AestheticBackgroundPainter(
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
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: FadeTransition(
                        opacity: _cardFadeAnim,
                        child: SlideTransition(
                          position: _cardSlideAnim,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: (constraints.maxHeight - 20)
                                  .clamp(0.0, double.infinity),
                            ),
                            child: IntrinsicHeight(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(26),
                                child: BackdropFilter(
                                  filter:
                                  ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color:
                                      Colors.white.withValues(alpha: 0.90),
                                      borderRadius: BorderRadius.circular(26),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF1E1B4B)
                                              .withValues(alpha: 0.07),
                                          blurRadius: 22,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.92),
                                        width: 1.8,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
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
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                20, 18, 20, 20),
                                            child: Column(
                                              crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                              children: [
                                                _buildFormHeaderRow(),
                                                const SizedBox(height: 18),
                                                if (_showErrorBanner)
                                                  _buildErrorBanner(),
                                                _buildLabel('Nama Lengkap'),
                                                const SizedBox(height: 8),
                                                _buildTextField(
                                                  controller: _namaController,
                                                  hintText:
                                                  'Masukkan nama lengkap Anda',
                                                  prefixIcon: Icons
                                                      .person_outline_rounded,
                                                ),
                                                const SizedBox(height: 16),
                                                _buildLabel('Umur (Tahun)'),
                                                const SizedBox(height: 8),
                                                _buildTextField(
                                                  controller: _umurController,
                                                  hintText: 'Contoh: 25',
                                                  prefixIcon:
                                                  Icons.cake_outlined,
                                                  keyboardType:
                                                  TextInputType.number,
                                                  inputFormatters: [
                                                    FilteringTextInputFormatter
                                                        .digitsOnly,
                                                    LengthLimitingTextInputFormatter(
                                                        3),
                                                  ],
                                                ),
                                                const SizedBox(height: 16),
                                                _buildLabel('Jenis Kelamin'),
                                                const SizedBox(height: 8),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: _buildGenderOption(
                                                        label: 'Laki-laki',
                                                        icon:
                                                        Icons.male_rounded,
                                                        isSelected:
                                                        _jenisKelamin ==
                                                            'Laki-laki',
                                                        onTap: () {
                                                          setState(() {
                                                            _jenisKelamin =
                                                            'Laki-laki';
                                                            if (_showErrorBanner) {
                                                              _showErrorBanner =
                                                              false;
                                                            }
                                                          });
                                                        },
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: _buildGenderOption(
                                                        label: 'Perempuan',
                                                        icon: Icons
                                                            .female_rounded,
                                                        isSelected:
                                                        _jenisKelamin ==
                                                            'Perempuan',
                                                        onTap: () {
                                                          setState(() {
                                                            _jenisKelamin =
                                                            'Perempuan';
                                                            if (_showErrorBanner) {
                                                              _showErrorBanner =
                                                              false;
                                                            }
                                                          });
                                                        },
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 18),
                                                _buildInfoBox(),
                                                const Spacer(),
                                                const SizedBox(height: 20),
                                                _buildSubmitButton(),
                                              ],
                                            ),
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
                    );
                  },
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
          clipper: _SkriningBackWaveClipper(),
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
          clipper: _SkriningFrontWaveClipper(),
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
                      painter: _HeaderMedicalDecorPainter(),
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
                            onPressed: () {
                              if (widget.onBackToHome != null) {
                                widget.onBackToHome!();
                              } else if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              }
                            },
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
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text(
                                '1',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF5B4AF4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Data Diri',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: const LinearProgressIndicator(
                                value: 0.5,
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
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Center(
                              child: Text(
                                '2',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Gejala',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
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

  Widget _buildFormHeaderRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.08).animate(
            CurvedAnimation(
              parent: _pulseController,
              curve: Curves.easeInOut,
            ),
          ),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEEF2FF), Color(0xFFDBEAFE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: const Color(0xFFC7D2FE),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.assignment_ind_rounded,
              color: Color(0xFF5B4AF4),
              size: 23,
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Data Diri',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Lengkapi identitas diri terlebih dahulu sebelum menjawab pertanyaan.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCA5A5), width: 1),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Data belum lengkap! Semua kolom wajib diisi.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBox() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF5F7FF), Color(0xFFEFF6FF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFFDBEAFE),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              size: 17,
              color: Color(0xFF5B4AF4),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Skrining terdiri dari 14 pertanyaan singkat dan hanya memakan waktu ±1 menit.',
              style: TextStyle(
                fontSize: 11.5,
                color: Color(0xFF334155),
                height: 1.32,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return Container(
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
            color: const Color(0xFF5B4AF4).withValues(alpha: 0.30),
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
        onPressed: _validateAndNavigate,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Lanjutkan',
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
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFF0F172A),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: Color(0xFF0F172A),
      ),
      onChanged: (val) {
        if (_showErrorBanner && val.isNotEmpty) {
          setState(() {
            _showErrorBanner = false;
          });
        }
      },
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
        filled: true,
        fillColor: const Color(0xFFF8FAFC).withValues(alpha: 0.85),
        prefixIcon: Icon(
          prefixIcon,
          size: 20,
          color: const Color(0xFF5B4AF4),
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF5B4AF4), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildGenderOption({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
            colors: [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
              : null,
          color: isSelected
              ? null
              : const Color(0xFFF8FAFC).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF5B4AF4)
                : const Color(0xFFE2E8F0),
            width: isSelected ? 1.6 : 1.2,
          ),
          boxShadow: isSelected
              ? [
            BoxShadow(
              color: const Color(0xFF5B4AF4).withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]
              : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? const Color(0xFF5B4AF4)
                  : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF5B4AF4)
                    : const Color(0xFF475569),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 5),
              const Icon(
                Icons.check_circle_rounded,
                size: 15,
                color: Color(0xFF5B4AF4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SkriningFrontWaveClipper extends CustomClipper<Path> {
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

class _SkriningBackWaveClipper extends CustomClipper<Path> {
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

class _HeaderMedicalDecorPainter extends CustomPainter {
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

class _AestheticBackgroundPainter extends CustomPainter {
  final double pulseProgress;
  final double flowProgress;

  _AestheticBackgroundPainter({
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
  bool shouldRepaint(covariant _AestheticBackgroundPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.flowProgress != flowProgress;
  }
}