import 'package:flutter/painting.dart';

import '../theme/tokens.dart';

/// A run of text; [italic] marks scientific names.
class Span {
  const Span(this.text, {this.italic = false});
  final String text;
  final bool italic;
}

/// Citation with a resolvable DOI.
class Source {
  const Source(this.citation, this.doi, {this.italic});

  /// Plain-text citation (APA-like, Spanish).
  final String citation;
  final String doi;

  /// Part of [citation] set in italics (the book title).
  final String? italic;
  String get url => 'https://doi.org/$doi';
}

/// Everything the app says about one detection class. Content approved in
/// claude/app-v2-phase3-copy.md: identity wording from the project spec,
/// "what to look for" only from verified sources, no doses, prices,
/// deadlines, loss figures or severity labels.
class LeafClass {
  const LeafClass({
    required this.key,
    required this.name,
    required this.color,
    required this.onColor,
    required this.identity,
    required this.look,
    required this.lookSource,
    required this.photoAsset,
    required this.photoAlt,
    required this.photoCredit,
    this.note,
    this.noteSource,
  });

  /// Model key (`roya`, `coco`, `minador`); `coco` is shown as "Picudo".
  final String key;
  final String name;
  final Color color;

  /// Text colour on [color] (label chips over detection boxes).
  final Color onColor;
  final List<Span> identity;
  final String look;

  /// Null when "what to look for" comes from the identity wording itself.
  final Source? lookSource;
  final String photoAsset;

  /// Screen-reader description of the guide photo.
  final String photoAlt;
  final String photoCredit;

  /// Optional sourced, non-dosed management note.
  final String? note;
  final Source? noteSource;
}

const _manual = 'Manual del cafetero colombiano';

const _gaitan2013 = Source(
  'Gaitán, Á., Rivillas, C. A., Castro, B. L. y Cristancho, M. A. (2013). Manejo integrado de '
      'enfermedades. En Manual del cafetero colombiano, t. 2, pp. 143–178. Cenicafé.',
  '10.38141/cenbook-0026_22',
  italic: _manual,
);

const _benavides2013 = Source(
  'Benavides, P., Gil, Z. N., Constantino, L. M., Villegas, C. y Giraldo, M. (2013). Plagas del '
      'café. En Manual del cafetero colombiano, t. 2, pp. 215–260. Cenicafé.',
  '10.38141/cenbook-0026_24',
  italic: _manual,
);

const _constantino2013 = Source(
  'Constantino, L. M., Gil, Z. N., Benavides, P., Martínez, H., Giraldo, M. y Villegas, C. (2013). '
      'Otros habitantes naturales del cafetal. En Manual del cafetero colombiano, t. 2, pp. 261–306. '
      'Cenicafé.',
  '10.38141/cenbook-0026_25',
  italic: _manual,
);

const _ownPhoto = 'Foto de campo propia, El Socorro (Santander).';
const _silvaPhoto = 'Foto: Silva et al. (2020), Mendeley Data, doi:10.17632/vfxf4trtcg.5 (CC BY 4.0).';

const List<LeafClass> kLeafClasses = [
  LeafClass(
    key: 'roya',
    name: 'Roya',
    color: Tokens.roya,
    onColor: Tokens.onRoya,
    identity: [Span('Enfermedad causada por el hongo '), Span('Hemileia vastatrix', italic: true), Span('.')],
    look: 'Manchas amarillentas en la hoja y un polvillo amarillo o naranja por el envés (la cara de abajo).',
    lookSource: _gaitan2013,
    photoAsset: 'assets/images/guide/roya.webp',
    photoAlt: 'Hoja de café con lesiones de roya',
    photoCredit: _ownPhoto,
  ),
  LeafClass(
    key: 'coco',
    name: 'Picudo',
    color: Tokens.coco,
    onColor: Tokens.onCoco,
    identity: [
      Span(
        'Perforaciones irregulares en la lámina de la hoja, atribuidas a la alimentación de '
        'picudos adultos (',
      ),
      Span('Curculionidae'),
      Span(
        '), conocidos en la zona como «picudo» o «coco». La atribución se basa en observación '
        'en campo e identificación local.',
      ),
    ],
    look: 'Huecos de borde irregular que atraviesan la hoja.',
    lookSource: null,
    photoAsset: 'assets/images/guide/picudo.webp',
    photoAlt: 'Hoja de café con perforaciones atribuidas al picudo',
    photoCredit: _ownPhoto,
    note:
        'Que un insecto coma ocasionalmente café no lo convierte en plaga. Antes de pensar en '
        'insecticidas, conviene corregir lo que favorece su aparición.',
    noteSource: _constantino2013,
  ),
  LeafClass(
    key: 'minador',
    name: 'Minador',
    color: Tokens.minador,
    onColor: Tokens.onMinador,
    identity: [Span('Leucoptera coffeella', italic: true), Span(' (minador de la hoja).')],
    look:
        'Manchas de color café, de forma irregular (minas). Si la mina está activa, tiene alrededor '
        'un borde amarillo claro y translúcido.',
    lookSource: _benavides2013,
    photoAsset: 'assets/images/guide/minador.webp',
    photoAlt: 'Hoja de café con minas de minador',
    photoCredit: _silvaPhoto,
    note:
        'En Colombia, los enemigos naturales suelen mantener el minador bajo control, y en la '
        'mayoría de los casos no se justifica usar insecticidas. Los insecticidas de amplio '
        'espectro pueden empeorarlo, porque matan a esos enemigos naturales.',
    noteSource: _benavides2013,
  ),
];

/// Looks up a class by model key; null for "Sin detecciones" or legacy keys.
LeafClass? leafClass(String key) {
  for (final c in kLeafClasses) {
    if (c.key == key) return c;
  }
  return null;
}

/// Display name for any stored key, including "Sin detecciones".
String className(String key) => leafClass(key)?.name ?? 'Sin detecciones';

/// Class colour; neutral ink-2 for "Sin detecciones" and unknown keys.
Color classColor(String key) => leafClass(key)?.color ?? Tokens.ink2;
