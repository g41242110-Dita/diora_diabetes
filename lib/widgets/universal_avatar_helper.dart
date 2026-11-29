import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

final Map<String, Uint8List> _decodedPhotoCache = {};
final Map<String, ValueNotifier<String?>> _patientPhotoNotifiers = {};
bool _isLoadingUsersOnce = false;

String? extractRawPhotoData(Map<String, dynamic>? data) {
  if (data == null) return null;

  final Map<String, dynamic> normalized = {
    for (final entry in data.entries) entry.key.trim(): entry.value,
  };

  const candidateKeys = [
    'photoBase64',
    'fotoBase64',
    'imageBase64',
    'fotoUrl',
    'photoUrl',
    'foto_url',
    'fotoProfil',
    'foto_profil',
    'avatarUrl',
    'avatar_url',
    'imageUrl',
    'image_url',
    'gambarUrl',
    'gambar',
    'foto',
  ];

  for (final key in candidateKeys) {
    final val = normalized[key];
    if (val != null) {
      final str = val.toString().trim();
      if (str.isNotEmpty) return str;
    }
  }
  return null;
}

Uint8List? decodeBase64PhotoSafe(String raw) {
  try {
    String clean = raw.trim();
    if (clean.startsWith('data:image')) {
      final commaIdx = clean.indexOf(',');
      if (commaIdx != -1) {
        clean = clean.substring(commaIdx + 1);
      }
    }
    clean = clean.replaceAll(RegExp(r'\s+'), '');
    if (clean.length < 30) return null;

    final String cacheKey =
        '${clean.length}_${clean.substring(0, 24)}_${clean.substring(clean.length - 24)}';
    final cached = _decodedPhotoCache[cacheKey];
    if (cached != null) return cached;

    final decoded = base64Decode(clean);
    _decodedPhotoCache[cacheKey] = decoded;
    return decoded;
  } catch (_) {
    return null;
  }
}

bool _isValidPhotoSource(String? raw) {
  if (raw == null || raw.trim().isEmpty) return false;
  final trimmed = raw.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return true;
  }
  return decodeBase64PhotoSafe(trimmed) != null;
}

ValueNotifier<String?> _getOrCreateNotifier(String key) {
  return _patientPhotoNotifiers.putIfAbsent(
    key.trim().toLowerCase(),
        () => ValueNotifier<String?>(null),
  );
}

Future<void> _fetchAllUsersPhotosOnce() async {
  if (_isLoadingUsersOnce) return;
  _isLoadingUsersOnce = true;

  try {
    final snapshot =
    await FirebaseFirestore.instance.collection('users').get();

    for (final doc in snapshot.docs) {
      final map = doc.data();
      final candidate = extractRawPhotoData(map);
      if (!_isValidPhotoSource(candidate)) continue;

      final keys = <String>{
        (map['nama'] ?? '').toString().trim().toLowerCase(),
        (map['name'] ?? '').toString().trim().toLowerCase(),
        (map['fullName'] ?? '').toString().trim().toLowerCase(),
        (map['username'] ?? '').toString().trim().toLowerCase(),
        doc.id.trim().toLowerCase(),
      }..removeWhere((e) => e.isEmpty);

      for (final k in keys) {
        _getOrCreateNotifier(k).value = candidate;
      }

      // Isi juga notifier yang sudah terdaftar jika nama cocok sebagian
      for (final existingKey in _patientPhotoNotifiers.keys) {
        for (final k in keys) {
          if (existingKey.contains(k) || k.contains(existingKey)) {
            _patientPhotoNotifiers[existingKey]!.value ??= candidate;
          }
        }
      }
    }
  } catch (e) {
    debugPrint('Gagal memuat foto users: $e');
    _isLoadingUsersOnce = false;
  }
}

class CachedPatientAvatar extends StatefulWidget {
  final String patientNameOrId;
  final String? fallbackLabel;
  final double radius;
  final Color backgroundColor;
  final Color accentColor;

  const CachedPatientAvatar({
    super.key,
    required this.patientNameOrId,
    this.fallbackLabel,
    this.radius = 22,
    this.backgroundColor = const Color(0xFFEEF2FF),
    this.accentColor = const Color(0xFF6366F1),
  });

  @override
  State<CachedPatientAvatar> createState() => _CachedPatientAvatarState();
}

class _CachedPatientAvatarState extends State<CachedPatientAvatar> {
  late ValueNotifier<String?> _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = _getOrCreateNotifier(widget.patientNameOrId);
    _fetchAllUsersPhotosOnce();
  }

  @override
  void didUpdateWidget(covariant CachedPatientAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patientNameOrId != widget.patientNameOrId) {
      final prevPhoto = _notifier.value;
      _notifier = _getOrCreateNotifier(widget.patientNameOrId);
      if (_notifier.value == null && prevPhoto != null) {
        _notifier.value = prevPhoto;
      }
      _fetchAllUsersPhotosOnce();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String label = (widget.fallbackLabel != null &&
        widget.fallbackLabel!.trim().isNotEmpty)
        ? widget.fallbackLabel!
        : widget.patientNameOrId;

    return ValueListenableBuilder<String?>(
      valueListenable: _notifier,
      builder: (context, photo, _) {
        return buildUniversalCircleAvatar(
          rawPhoto: photo,
          fallbackLabel: label,
          radius: widget.radius,
          backgroundColor: widget.backgroundColor,
          accentColor: widget.accentColor,
        );
      },
    );
  }
}

Widget buildUniversalCircleAvatar({
  required String? rawPhoto,
  required String fallbackLabel,
  double radius = 20,
  Color backgroundColor = const Color(0xFFEEF2FF),
  Color accentColor = const Color(0xFF4F46E5),
}) {
  final String cleanName = fallbackLabel.trim();
  final String initial =
  cleanName.isNotEmpty ? cleanName[0].toUpperCase() : 'U';

  Widget fallback() {
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: radius * 0.78,
          fontWeight: FontWeight.w900,
          color: accentColor,
        ),
      ),
    );
  }

  if (rawPhoto == null || rawPhoto.trim().isEmpty) {
    return fallback();
  }

  final String trimmed = rawPhoto.trim();

  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return ClipOval(
      child: SizedBox(
        width: radius * 2,
        height: radius * 2,
        child: Image.network(
          trimmed,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback(),
        ),
      ),
    );
  }

  final Uint8List? bytes = decodeBase64PhotoSafe(trimmed);
  if (bytes == null) return fallback();

  return ClipOval(
    child: SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: Image.memory(
        bytes,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback(),
      ),
    ),
  );
}

Widget buildUniversalBoxPhoto({
  required String? rawPhoto,
  double iconSize = 48,
  Color backgroundColor = const Color(0xFFEEF2FF),
  Color iconColor = const Color(0xFF5B4AF4),
}) {
  Widget fallback() {
    return Container(
      color: backgroundColor,
      alignment: Alignment.center,
      child: Icon(Icons.person_rounded, size: iconSize, color: iconColor),
    );
  }

  if (rawPhoto == null || rawPhoto.trim().isEmpty) {
    return fallback();
  }

  final String trimmed = rawPhoto.trim();

  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return Image.network(
      trimmed,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => fallback(),
    );
  }

  final Uint8List? bytes = decodeBase64PhotoSafe(trimmed);
  if (bytes == null) return fallback();

  return Image.memory(
    bytes,
    fit: BoxFit.cover,
    alignment: Alignment.topCenter,
    width: double.infinity,
    height: double.infinity,
    gaplessPlayback: true,
    errorBuilder: (_, __, ___) => fallback(),
  );
}