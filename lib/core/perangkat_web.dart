import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

ValueNotifier<bool> dengarLemah() {
  final v = ValueNotifier(globalContext['lemah'].dartify() == true);
  globalContext['saatLemah'] = (() => v.value = true).toJS;
  return v;
}
