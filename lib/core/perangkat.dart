import 'package:flutter/foundation.dart';

import 'perangkat_lain.dart' if (dart.library.js_interop) 'perangkat_web.dart';

/// Benar kalau perangkatnya kewalahan. Gerakan hiasan yang tidak pernah berhenti (awan, mengambang, kilau) lalu diam,
/// sisanya tetap bergerak. Di web diukur oleh index.html, di aplikasi terpasang selalu salah.
final ValueNotifier<bool> lemah = dengarLemah();
