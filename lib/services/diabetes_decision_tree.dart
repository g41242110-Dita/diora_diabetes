import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class HasilPrediksiTree {
  final String hasilPrediksi;
  final double confidence;
  final double modelAccuracy;

  HasilPrediksiTree({
    required this.hasilPrediksi,
    required this.confidence,
    required this.modelAccuracy,
  });
}

class DiabetesDecisionTree {
  static Future<HasilPrediksiTree> predictFromJson({
    required int umur,
    required bool isMale,
    required bool seringBAK,
    required bool seringHaus,
    required bool turunBeratBadan,
    required bool seringLemas,
    required bool seringLapar,
    required bool infeksiJamur,
    required bool penglihatanKabur,
    required bool gatalGatal,
    required bool mudahMarah,
    required bool lukaSulitSembuh,
    required bool kelemahanSebagianTubuh,
    required bool kakuOtot,
    required bool rambutRontok,
    required bool obesitas,
  }) async {
    final raw = await rootBundle.loadString('assets/diabetes_tree_model.json');
    final data = json.decode(raw) as Map<String, dynamic>;
    final double accuracy = (data['accuracy'] as num).toDouble();

    final Map<String, num> f = {
      'Umur': umur,
      'Jenis Kelamin': isMale ? 1 : 0,
      'Sering BAK': seringBAK ? 1 : 0,
      'Sering haus': seringHaus ? 1 : 0,
      'BB turun drastis': turunBeratBadan ? 1 : 0,
      'Sering lemas': seringLemas ? 1 : 0,
      'Sering lapar': seringLapar ? 1 : 0,
      'Infeksi Jamur': infeksiJamur ? 1 : 0,
      'Penglihatan Kabur': penglihatanKabur ? 1 : 0,
      'Gatal gatal': gatalGatal ? 1 : 0,
      'Mudah marah': mudahMarah ? 1 : 0,
      'Luka sulit sembuh': lukaSulitSembuh ? 1 : 0,
      'Kelemahan sebagian tubuh': kelemahanSebagianTubuh ? 1 : 0,
      'Kaku otot': kakuOtot ? 1 : 0,
      'Rambut rontok': rambutRontok ? 1 : 0,
      'Obesitas': obesitas ? 1 : 0,
    };

    Map<String, dynamic> node = data['tree'] as Map<String, dynamic>;
    while (node['type'] == 'split') {
      final String feat = node['feature'] as String;
      final double th = (node['threshold'] as num).toDouble();
      final num val = f[feat] ?? 0;
      node = (val <= th ? node['left'] : node['right']) as Map<String, dynamic>;
    }

    return HasilPrediksiTree(
      hasilPrediksi: node['prediction'] as String,
      confidence: (node['confidence'] as num).toDouble(),
      modelAccuracy: accuracy,
    );
  }
}