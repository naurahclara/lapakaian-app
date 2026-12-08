import 'package:flutter/foundation.dart';

const _productionUrl = 'https://naurah-claradinda-lapakaian.pws.cs.ui.ac.id';

String get baseUrl {
  if (kReleaseMode) return _productionUrl;
  if (kDebugMode) {
    return kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';
  }
  return _productionUrl;
}
