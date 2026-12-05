// Bill Radar — v16: picture-style design on every screen, 5 themes, your own banks
// and sections, recharge plans (every N days), debt repayments, backup export / import.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'chitti.dart';
import 'home.dart';
import 'logic.dart';
import 'models.dart';
import 'more.dart';
import 'notifications.dart';
import 'payments.dart';
import 'spending.dart';
import 'store.dart';
import 'theme.dart';

/// The chosen theme; the whole app rebuilds when it changes.
final themeKey = ValueNotifier<String>('midnight');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BillRadarApp());
}

class BillRadarApp extends StatelessWidget {
  const BillRadarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: themeKey,
      builder: (context, key, _) => MaterialApp(
        title: 'Bill Radar',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(key),
        home: const HomePage(),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> implements AppCtl {
  AppState? _s;
  int _tab = 0;
  String _bank = 'all';
  String _payView = 'this';
  String _payType = 'all';
  String _moreView = 'wish';
  int _scheduled = 0;

  @override
  AppState get s => _s!;

  @override
  String get bank => _bank;

  @override
  int get scheduled => _scheduled;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    AppState? st;
    String? msg;
    try {
      st = await Store.load();
    } catch (e) {
      debugPrint('load: $e');
    }
    if (st == null) {
      st = await Store.bundledBackup();
      if (st != null) {
        await Store.save(st);
        msg = 'Imported your backup: ${st.bills.length} payments, ${st.debts.length} debts';
      }
    } else {
      // save once in the new format (banks, sections, theme are added to older data)
      await Store.save(st);
    }
    final ready = st ?? AppState.empty();
    applyState(ready);
    themeKey.value = ready.theme;
    if (!mounted) return;
    setState(() => _s = ready);
    if (msg != null) toast(msg);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('backfill.v1') ?? false)) {
        if (backfillPaid(_s!) > 0) {
          await Store.save(_s!);
          if (mounted) setState(() {});
        }
        await prefs.setBool('backfill.v1', true);
      }
    } catch (e) {
      debugPrint('backfill: $e');
    }
    try {
      await Notifier.init();
      await Notifier.requestPermission();
    } catch (e) {
      debugPrint('notifications: $e');
    }
    await reschedule();
  }

  // ---------------- AppCtl ----------------
  @override
  Future<void> reschedule() async {
    try {
      _scheduled = await Notifier.reschedule(_s!);
    } catch (e) {
      debugPrint('notifications: $e');
    }
  }

  @override
  void setBank(String v) => setState(() => _bank = v);

  @override
  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void toast(String msg) => _snack(msg, null);

  void _snack(String msg, VoidCallback? undo) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        duration: Duration(seconds: undo != null ? 5 : 3),
        action: undo == null ? null : SnackBarAction(label: 'Undo', onPressed: undo),
      ));
  }

  @override
  Future<void> change(String? Function() fn, {void Function()? undo}) async {
    final msg = fn();
    applyState(_s!);
    if (!s.banks.any((b) => b.id == _bank)) _bank = 'all';
    if (_payType != 'all' && !s.sections.any((x) => x.key == _payType)) _payType = 'all';
    if (mounted) setState(() {});
    await Store.save(_s!);
    if (msg != null) {
      _snack(
        msg,
        undo == null
            ? null
            : () => change(() {
                  undo();
                  return 'Undone';
                }),
      );
    }
    await reschedule();
  }

  @override
  void goPayments({String view = 'this', String type = 'all'}) => setState(() {
        _tab = 1;
        _payView = view;
        _payType = type;
      });

  @override
  void setTheme(String key) {
    if (_s == null) return;
    _s!.theme = key;
    themeKey.value = key;
    Store.save(_s!);
    setState(() {});
  }

  @override
  Future<void> replaceState(AppState ns) async {
    _s = ns;
    applyState(ns);
    themeKey.value = ns.theme;
    _bank = 'all';
    _payType = 'all';
    await Store.save(ns);
    if (mounted) setState(() {});
    toast('Backup imported: ${ns.bills.length} payments, ${ns.chits.length} chitti');
    await reschedule();
  }

  // ---------------- layout ----------------
  @override
  Widget build(BuildContext context) {
    if (_s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final body = switch (_tab) {
      0 => HomeView(c: this),
      1 => PaymentsView(
          c: this,
          view: _payView,
          type: _payType,
          onView: (v) => setState(() => _payView = v),
          onType: (v) => setState(() => _payType = v),
        ),
      2 => ChittiView(c: this),
      3 => SpendingView(c: this),
      _ => MoreView(c: this, view: _moreView, onView: (v) => setState(() => _moreView = v)),
    };
    String? label;
    VoidCallback? onAdd;
    if (_tab == 1) {
      label = 'Add payment';
      onAdd = () => addBill(this, type: _payType);
    } else if (_tab == 2) {
      label = 'Add chitti';
      onAdd = () => addChit(this);
    } else if (_tab == 3) {
      label = 'Add spending';
      onAdd = () => addSpend(this);
    }
    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      floatingActionButton: (label == null || onAdd == null)
          ? null
          : FloatingActionButton.extended(onPressed: onAdd, icon: const Icon(Icons.add), label: Text(label)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          if (i == 1 && _tab != 1) _payType = 'all';
          _tab = i;
        }),
        destinations: const [
          NavigationDestination(icon: Text('🏠', style: TextStyle(fontSize: 20)), label: 'Home'),
          NavigationDestination(icon: Text('🧾', style: TextStyle(fontSize: 20)), label: 'Payments'),
          NavigationDestination(icon: Text('🪙', style: TextStyle(fontSize: 20)), label: 'Chitti'),
          NavigationDestination(icon: Text('🛍', style: TextStyle(fontSize: 20)), label: 'Spending'),
          NavigationDestination(icon: Text('⋯', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), label: 'More'),
        ],
      ),
    );
  }
}
