import 'dart:io';

import 'package:decafia_app/copy/strings.dart';
import 'package:decafia_app/content/leaf_classes.dart';
import 'package:decafia_app/content/model_card.dart';
import 'package:flutter_test/flutter_test.dart';

/// Definition-of-done guard: no forbidden taxonomy, retired figures, doses,
/// prices or severity labels anywhere in the shipped app sources.
void main() {
  final patterns = <String, RegExp>{
    'wrong taxonomy': RegExp(r'Compsus|Epicaerus|Vaquita|Cocc|Pseudococ|cochinilla|Cryptolaemus', caseSensitive: false),
    'retired figures': RegExp(r'2[,.]?786|92[.,]4|76[.,]6'),
    'healthy as a class': RegExp(r"Planta sana|'sano'", caseSensitive: false),
    'old brand spelling': RegExp(r'DECAFIA(?![_\w])'),
    'doses': RegExp(r'\d\s?(g|cc|ml|kg|L)\s?/\s?(L|ha)\b', caseSensitive: false),
    'prices': RegExp(r'\bCOP\b|\\\$\s?\d'),
    'pesticide names': RegExp(
      r'clorpirifos|deltametrina|imidacloprid|propiconazol|ciproconazol|hidr[oó]xido de cobre|oxicloruro',
      caseSensitive: false,
    ),
    'severity labels': RegExp(r'Riesgo (alto|medio|bajo)|severidad', caseSensitive: false),
    'unsourced urgency': RegExp(r'\d+\s?horas|en \d+ d[ií]as', caseSensitive: false),
    'old false claim': RegExp(r'mancha de hierro|ojo de gallo', caseSensitive: false),
  };

  // Exact lines allowed to match, with the reason.
  const allow = <String, String>{
    "const String kLegacyHealthyKey = 'sano';": 'legacy DB value, matched only to hide it',
  };

  final files = <File>[
    ...Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
    File('android/app/src/main/AndroidManifest.xml'),
    File('pubspec.yaml'),
    File('README.md'),
    File('CHANGELOG.md'),
  ];

  test('app sources exist', () => expect(files.length, greaterThan(10)));

  for (final entry in patterns.entries) {
    test('no ${entry.key}', () {
      final hits = <String>[];
      for (final f in files) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (allow.containsKey(line.trim())) continue;
          if (entry.value.hasMatch(line)) hits.add('${f.path}:${i + 1}: ${line.trim()}');
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  }

  test('coco is shown as Picudo with the approved identity', () {
    final coco = leafClass('coco')!;
    expect(coco.name, 'Picudo');
    final identity = coco.identity.map((s) => s.text).join();
    expect(identity, contains('Curculionidae'));
    expect(identity, contains('observación en campo e identificación local'));
  });

  test('every class has a sourced or identity-based description and a photo credit', () {
    for (final c in kLeafClasses) {
      expect(c.photoCredit, isNotEmpty);
      if (c.note != null) expect(c.noteSource, isNotNull, reason: '${c.key} note needs a source');
    }
    expect(className('no_detection'), S.noneName);
  });

  test('model card shows exactly the decafia_grouped_v1 test metrics', () {
    expect(ModelCard.metrics, {
      'all': (0.929, 0.734),
      'roya': (0.841, 0.537),
      'coco': (0.962, 0.795),
      'minador': (0.985, 0.871),
    });
    expect([ModelCard.trainImages, ModelCard.valImages, ModelCard.testImages], [1577, 382, 356]);
    expect(ModelCard.datasetDoi, '10.5281/zenodo.24691602');
  });

  test('numbers use a decimal comma', () {
    expect(fmtConf(0.873), '0,87');
    expect(fmtConf(1), '1,00');
    expect(fmtMetric(0.929), '0,929');
    expect(fmtSeconds(2140), '2,1');
    expect(S.chip('Roya', 0.87), 'Roya 0,87');
  });
}
