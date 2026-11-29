import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'doctor_model.dart';

class RatingDialog extends StatefulWidget {
  final Doctor doctor;
  final String currentUserId;
  final String namaUser;
  final String roomId;

  const RatingDialog({
    super.key,
    required this.doctor,
    required this.currentUserId,
    required this.namaUser,
    this.roomId = '',
  });

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  int _selectedRating = 5;
  final TextEditingController _ulasanController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _ulasanController.dispose();
    super.dispose();
  }

  Future<DocumentReference> _resolveDoctorDocRef() async {
    final doctorsCol = FirebaseFirestore.instance.collection('doctors');
    final String rawId = widget.doctor.id.trim();

    if (rawId.isNotEmpty) {
      final directSnap = await doctorsCol.doc(rawId).get();
      if (directSnap.exists) {
        return doctorsCol.doc(directSnap.id);
      }
    }

    final String rawName = widget.doctor.nama.trim();
    if (rawName.isNotEmpty) {
      final byNameSnap =
      await doctorsCol.where('nama', isEqualTo: rawName).limit(1).get();
      if (byNameSnap.docs.isNotEmpty) {
        return doctorsCol.doc(byNameSnap.docs.first.id);
      }
    }

    return doctorsCol.doc(rawId.isNotEmpty ? rawId : rawName);
  }

  Future<void> _submitRating() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
    });

    try {
      final docRef = await _resolveDoctorDocRef();

      final String uid = widget.currentUserId.trim().isNotEmpty
          ? widget.currentUserId.trim()
          : widget.namaUser.trim();
      final String cleanUlasan = _ulasanController.text.trim();
      final String cleanRoomId = widget.roomId.trim();

      await docRef.collection('reviews').add({
        'doctorId': docRef.id,
        'doctorName': widget.doctor.nama.trim(),
        'userId': uid,
        'namaUser': widget.namaUser.trim(),
        if (cleanRoomId.isNotEmpty) 'roomId': cleanRoomId,
        'rating': _selectedRating,
        'ulasan': cleanUlasan,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        final Map<String, dynamic> data =
            (snapshot.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
        final int currentCount =
            int.tryParse(data['ulasan']?.toString() ?? '0') ?? 0;
        final double currentRating = currentCount > 0
            ? (double.tryParse(data['rating']?.toString() ?? '0') ?? 0.0)
            : 0.0;

        final int newCount = currentCount + 1;
        final double newRating =
            ((currentRating * currentCount) + _selectedRating) / newCount;

        transaction.set(
          docRef,
          {
            'ulasan': newCount.toString(),
            'rating': newRating.toStringAsFixed(1),
            'lastRatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      });

      if (cleanRoomId.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(cleanRoomId)
            .set({'isRated': true}, SetOptions(merge: true));
      }

      if (!mounted) return;
      setState(() => _isSubmitting = false);
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Gagal kirim rating: $e');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim ulasan: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.stars_rounded, color: Color(0xFF6679F4), size: 42),
            const SizedBox(height: 6),
            const Text(
              'Beri Rating Dokter',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Bagaimana pengalaman konsultasi Anda dengan ${widget.doctor.nama}?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starValue = index + 1;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _isSubmitting
                      ? null
                      : () {
                    setState(() {
                      _selectedRating = starValue;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Icon(
                      starValue <= _selectedRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 30,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ulasanController,
              minLines: 2,
              maxLines: 3,
              enabled: !_isSubmitting,
              style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Tuliskan ulasan Anda (opsional)...',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF6679F4)),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed:
                  _isSubmitting ? null : () => Navigator.pop(context, false),
                  child: const Text(
                    'Lewati',
                    style: TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6679F4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    elevation: 0,
                  ),
                  onPressed: _isSubmitting ? null : _submitRating,
                  child: _isSubmitting
                      ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                      : const Text(
                    'Kirim',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}