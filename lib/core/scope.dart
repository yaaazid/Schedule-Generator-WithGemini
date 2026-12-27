import 'package:flutter/widgets.dart';

import '../services/app_state.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
}

extension Scope on BuildContext {
  AppState get app => dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Tanpa berlangganan perubahan, untuk dipakai di dalam aksi.
  AppState get readApp => getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
