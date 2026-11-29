import '../widgets/universal_avatar_helper.dart';

class Doctor {
  final String id;
  final String nama;
  final String spesialis;
  final int jamMulai;
  final int jamSelesai;
  final bool isOnline;
  final bool isBusyInChat;
  final String rating;
  final String ulasan;
  final String deskripsi;
  final String? fotoUrl;
  final bool isShiftActiveToday;
  final String namaShiftHariIni;
  final bool isPenggantiHariIni;
  final String menggantikanDokter;
  final int pengalamanTahun;
  final String nomorStr;

  const Doctor({
    required this.id,
    required this.nama,
    required this.spesialis,
    required this.jamMulai,
    required this.jamSelesai,
    required this.isOnline,
    this.isBusyInChat = false,
    required this.rating,
    required this.ulasan,
    required this.deskripsi,
    this.fotoUrl,
    this.isShiftActiveToday = false,
    this.namaShiftHariIni = '',
    this.isPenggantiHariIni = false,
    this.menggantikanDokter = '',
    this.pengalamanTahun = 5,
    this.nomorStr = '-',
  });

  static Map<String, dynamic> _normalizeKeys(Map<String, dynamic> raw) {
    return {
      for (final entry in raw.entries) entry.key.trim(): entry.value,
    };
  }

  static String? _readTrimmedString(
      Map<String, dynamic> normalized,
      List<String> keys,
      ) {
    for (final k in keys) {
      final val = normalized[k.trim()];
      if (val != null) {
        final str = val.toString().trim();
        if (str.isNotEmpty) return str;
      }
    }
    return null;
  }

  static String _namaHariIndonesia(int weekday) {
    const hariMap = {
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };
    return hariMap[weekday] ?? 'Senin';
  }

  static Map<String, dynamic>? _getShiftEntry(
      Map<String, dynamic> normalizedData,
      DateTime targetDate,
      ) {
    final jadwalShift = normalizedData['jadwal_shift'];
    if (jadwalShift is Map<String, dynamic>) {
      final normShift = _normalizeKeys(jadwalShift);
      final hariKey = _namaHariIndonesia(targetDate.weekday);
      final entry = normShift[hariKey];
      if (entry is Map<String, dynamic>) return _normalizeKeys(entry);
    }

    final weeklySchedule = normalizedData['weeklySchedule'];
    if (weeklySchedule is Map<String, dynamic>) {
      final normWeekly = _normalizeKeys(weeklySchedule);
      final entry = normWeekly[targetDate.weekday.toString()];
      if (entry is Map<String, dynamic>) return _normalizeKeys(entry);
    }

    return null;
  }

  factory Doctor.fromFirestore(Map<String, dynamic> data, String documentId) {
    final norm = _normalizeKeys(data);
    final now = DateTime.now();
    final int currentHour = now.hour;

    Map<String, dynamic>? activeEntry;

    if (currentHour < 7) {
      final yesterday = now.subtract(const Duration(days: 1));
      final yesterdayEntry = _getShiftEntry(norm, yesterday);
      if (yesterdayEntry != null && (yesterdayEntry['isActive'] == true)) {
        final int yMulai = (yesterdayEntry['jamMulai'] as num?)?.toInt() ?? 0;
        final int ySelesai =
            (yesterdayEntry['jamSelesai'] as num?)?.toInt() ?? 0;
        if (yMulai > ySelesai && currentHour < ySelesai) {
          activeEntry = yesterdayEntry;
        }
      }
    }

    if (activeEntry == null) {
      final todayEntry = _getShiftEntry(norm, now);
      if (todayEntry != null && (todayEntry['isActive'] == true)) {
        activeEntry = todayEntry;
      }
    }

    final bool shiftActive = activeEntry != null;
    final int mulai = shiftActive
        ? ((activeEntry['jamMulai'] as num?)?.toInt() ??
        (norm['jamMulai'] as num?)?.toInt() ??
        7)
        : 0;
    final int selesai = shiftActive
        ? ((activeEntry['jamSelesai'] as num?)?.toInt() ??
        (norm['jamSelesai'] as num?)?.toInt() ??
        15)
        : 0;
    final String namaShift = shiftActive
        ? (activeEntry['namaShift'] ?? 'Shift Praktik').toString().trim()
        : '';
    final bool isPengganti =
        shiftActive && (activeEntry['isPengganti'] == true);
    final String menggantikan = shiftActive
        ? (activeEntry['menggantikan'] ?? '').toString().trim()
        : '';

    bool isCurrentlyInShiftHours = false;
    if (shiftActive) {
      if (mulai < selesai) {
        isCurrentlyInShiftHours =
            currentHour >= mulai && currentHour < selesai;
      } else if (mulai > selesai) {
        isCurrentlyInShiftHours =
            currentHour >= mulai || currentHour < selesai;
      }
    }

    final String resolvedNama = _readTrimmedString(
      norm,
      ['nama', 'namaDokter', 'nama_dokter', 'fullName', 'name'],
    ) ??
        'Dokter Spesialis';

    final String resolvedSpesialis = _readTrimmedString(
      norm,
      ['spesialis', 'spesialisasi', 'specialist'],
    ) ??
        'Spesialis Penyakit Dalam';

    final rawRating = norm['rating'];
    final String formattedRating = rawRating == null
        ? '0.0'
        : (rawRating is num
        ? rawRating.toStringAsFixed(1)
        : rawRating.toString().trim());

    return Doctor(
      id: documentId,
      nama: resolvedNama,
      spesialis: resolvedSpesialis,
      jamMulai: mulai,
      jamSelesai: selesai,
      isOnline: shiftActive && isCurrentlyInShiftHours,
      isBusyInChat: norm['isBusyInChat'] == true,
      rating: formattedRating.isNotEmpty ? formattedRating : '0.0',
      ulasan: (norm['ulasan'] ?? norm['totalUlasan'] ?? '0').toString().trim(),
      deskripsi: _readTrimmedString(norm, ['deskripsi', 'tentangDokter']) ??
          'Dokter spesialis berpengalaman dalam penanganan dan edukasi diabetes.',
      fotoUrl: extractRawPhotoData(norm),
      isShiftActiveToday: shiftActive,
      namaShiftHariIni: namaShift,
      isPenggantiHariIni: isPengganti,
      menggantikanDokter: menggantikan,
      pengalamanTahun: (norm['pengalamanTahun'] as num?)?.toInt() ?? 5,
      nomorStr:
      _readTrimmedString(norm, ['nomorStr', 'str']) ?? '-',
    );
  }

  String get breakTimeRange {
    if (jamMulai == 7) return '12.00 - 13.00 WIB';
    if (jamMulai == 15) return '18.00 - 19.00 WIB';
    if (jamMulai == 23) return '03.00 - 04.00 WIB';
    final int bStart = (jamMulai + 4) % 24;
    final int bEnd = (bStart + 1) % 24;
    return '${bStart.toString().padLeft(2, '0')}.00 - ${bEnd.toString().padLeft(2, '0')}.00 WIB';
  }

  List<String> generateSlots({int intervalMinutes = 20}) {
    if (!isShiftActiveToday || jamMulai == jamSelesai) return [];

    int endHour = jamSelesai;
    if (endHour < jamMulai) {
      endHour += 24;
    }

    int breakHour = (jamMulai + 4) % 24;
    if (jamMulai == 7) breakHour = 12;
    if (jamMulai == 15) breakHour = 18;
    if (jamMulai == 23) breakHour = 3;

    int currentMin = jamMulai * 60;
    final int endTotalMin = endHour * 60;
    final List<String> slots = [];

    while (currentMin + intervalMinutes <= endTotalMin) {
      final int nextMin = currentMin + intervalMinutes;
      final int h1 = (currentMin ~/ 60) % 24;

      if (h1 != breakHour) {
        final int m1 = currentMin % 60;
        final int h2 = (nextMin ~/ 60) % 24;
        final int m2 = nextMin % 60;

        final String startStr =
            '${h1.toString().padLeft(2, '0')}.${m1.toString().padLeft(2, '0')}';
        final String endStr =
            '${h2.toString().padLeft(2, '0')}.${m2.toString().padLeft(2, '0')}';

        slots.add('$startStr - $endStr');
      }
      currentMin = nextMin;
    }

    return slots;
  }
}