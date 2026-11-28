import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

// Cache global di memori agar Uint8List hasil decode Base64 tidak dibuat ulang
// setiap StreamBuilder rebuild (mencegah foto berkedip / hilang setelah 2 detik).
final Map<String, Uint8List> _decodedPhotoCache = {};

String? extractRawPhotoData(Map<String, dynamic>? data) {
  if (data == null) return null;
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
    final val = data[key];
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