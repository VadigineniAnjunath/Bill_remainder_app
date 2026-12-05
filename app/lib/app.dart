// What every screen can ask the app to do (implemented by the main page).

import 'package:flutter/material.dart';

import 'models.dart';

abstract class AppCtl {
  AppState get s;
  BuildContext get context;
  bool get mounted;

  /// Selected bank filter: 'all' or a bank id. Shared by all screens.
  String get bank;
  void setBank(String v);

  /// Change the data, save it, rebuild reminders and show [msg]. [undo] adds an Undo button.
  Future<void> change(String? Function() fn, {void Function()? undo});

  void toast(String msg);
  void refresh();

  /// Jump to Payments with a view ('this' | 'next' | 'all') and a section filter.
  void goPayments({String view = 'this', String type = 'all'});

  /// Switch the look of the app (saved with the data).
  void setTheme(String key);

  int get scheduled;
  Future<void> reschedule();

  /// Replace all data (import a backup).
  Future<void> replaceState(AppState s);
}
