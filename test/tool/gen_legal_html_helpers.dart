import 'dart:convert';
import 'dart:io';

import '../../tool/gen_legal_html.dart' show legalAssetName;

Map<String, Object?> legalDoc(String lang, String kind) => jsonDecode(
  File('assets/legal/$lang/${legalAssetName(kind)}.json').readAsStringSync(),
) as Map<String, Object?>;
