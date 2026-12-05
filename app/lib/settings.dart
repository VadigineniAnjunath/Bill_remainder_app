// Sheets: Salary, banks & theme · Theme picker · Reminders (+ backup export / import).

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'app.dart';
import 'forms.dart';
import 'logic.dart';
import 'models.dart';
import 'notifications.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

// ---------------------------------------------------------------------------
// Theme cards
// ---------------------------------------------------------------------------
Widget themeGrid(BuildContext ctx, String current, ValueChanged<String> onPick) {
  final amount = currency == 'INR' ? '₹83' : '83 €';
  return GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 1.32,
    children: [
      for (final t in themes)
        GestureDetector(
          onTap: () => onPick(t.key),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: t.colors.c,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.key == current ? t.colors.acc : t.colors.line, width: 2),
            ),
            child: Stack(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(gradient: t.colors.hero, borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(amount, style: TextStyle(color: t.colors.hfg, fontWeight: FontWeight.w800, fontSize: 15)),
                      Row(children: [
                        for (final col in t.colors.pal.take(5))
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(color: col, shape: BoxShape.circle),
                          ),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                Text(t.name, style: TextStyle(color: t.colors.fg, fontWeight: FontWeight.w800, fontSize: 13)),
                Text('${t.font} · ${t.colors.light ? 'light' : 'dark'}', style: TextStyle(color: t.colors.mut, fontSize: 11)),
              ]),
              if (t.key == current)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(color: t.colors.acc, shape: BoxShape.circle),
                    child: Icon(Icons.check, size: 14, color: t.colors.onAcc),
                  ),
                ),
            ]),
          ),
        ),
    ],
  );
}

void openThemeSheet(AppCtl c) {
  showSheet<void>(c.context, (ctx, setS) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sheetTitle(ctx, '🎨 Theme', 'Pick the look you like. Only changes how the app looks.'),
      themeGrid(ctx, c.s.theme, (k) {
        c.setTheme(k);
        setS(() {});
      }),
      btnRow([FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))]),
    ]);
  });
}

// ---------------------------------------------------------------------------
// Salary, banks & theme
// ---------------------------------------------------------------------------
class _BankEdit {
  _BankEdit(this.id, this.name, this.color, {this.isNew = false});
  final String id;
  String name;
  int color;
  bool isNew;
}

void openSettings(AppCtl c, {bool addBank = false}) {
  final s = c.s;
  final salary = TextEditingController(text: s.salary > 0 ? numText(s.salary) : '');
  final day = TextEditingController(text: '${s.cycleDay}');
  var salAcc = s.salaryAcc;
  var cur = s.currency;
  final banks = [for (final b in s.banks) _BankEdit(b.id, b.name, b.color)];
  final removed = <String, String>{}; // deleted bank id → bank its payments move to
  int? editing;
  int? deleting;
  String? moveTo;
  var adding = addBank;
  final nameC = TextEditingController();
  final newC = TextEditingController();

  int used(String id) =>
      s.bills.where((b) => b.acc == id).length + s.spends.where((x) => x.acc == id).length + s.paid.where((p) => p.acc == id).length;

  showSheet<void>(c.context, (ctx, setS) {
    final br = ctx.br;

    Future<void> save() async {
      final v = parseNum(salary.text.isEmpty ? '0' : salary.text);
      final d = int.tryParse(day.text.trim());
      if (v == null || v < 0) {
        c.toast('Enter your salary');
        return;
      }
      if (d == null || d < 1 || d > 31) {
        c.toast('Month start day must be 1–31');
        return;
      }
      if (banks.isEmpty) {
        c.toast('Keep at least one bank');
        return;
      }
      if (!banks.any((b) => b.id == salAcc)) salAcc = banks.first.id;
      Navigator.pop(ctx);
      await c.change(() {
        s.salary = r2(v);
        s.salaryAcc = salAcc;
        s.cycleDay = d;
        s.currency = cur;
        s.salaryExample = false;
        removed.forEach((gone, to) {
          for (final b in s.bills) {
            if (b.acc == gone) b.acc = to;
          }
          for (final x in s.spends) {
            if (x.acc == gone) x.acc = to;
          }
          for (final p in s.paid) {
            if (p.acc == gone) p.acc = to;
          }
          for (final b in s.bills) {
            if (b.saveTo == gone) b.saveTo = to;
          }
        });
        s.banks = [for (final b in banks) BankDef(id: b.id, name: b.name, color: b.color)];
        final added = banks.where((b) => b.isNew).map((b) => b.name).toList();
        return added.isNotEmpty ? '${added.join(', ')} added ✓' : 'Saved ✓';
      });
    }

    Widget bankRow(int i) {
      final b = banks[i];
      final n = used(b.id);
      if (editing == i) {
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(14), border: Border.all(color: br.acc)),
          child: Column(children: [
            Row(children: [
              Avatar(b.name, color: Color(b.color), size: 34),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: nameC, autofocus: true, decoration: const InputDecoration(labelText: 'Bank name'))),
              IconButton(
                tooltip: 'Done',
                icon: Icon(Icons.check_circle, color: br.acc),
                onPressed: () {
                  final t = nameC.text.trim();
                  if (t.isEmpty) return c.toast('Name can’t be empty');
                  setS(() {
                    b.name = t;
                    editing = null;
                  });
                },
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final col in pickColors)
                GestureDetector(
                  onTap: () => setS(() => b.color = col),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: Color(col),
                      shape: BoxShape.circle,
                      border: Border.all(color: b.color == col ? br.fg : Colors.transparent, width: 3),
                    ),
                  ),
                ),
            ]),
          ]),
        );
      }
      return Column(children: [
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Avatar(b.name, color: Color(b.color), size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('$n payment${n == 1 ? '' : 's'}${b.id == salAcc ? ' · salary' : ''}${b.isNew ? ' · new' : ''}',
                    style: TextStyle(fontSize: 11.5, color: br.mut)),
              ]),
            ),
            IconButton(
              tooltip: 'Rename',
              icon: const Text('✏️'),
              onPressed: () => setS(() {
                editing = i;
                deleting = null;
                nameC.text = b.name;
              }),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Text('🗑'),
              onPressed: () {
                if (banks.length == 1) return c.toast('Keep at least one bank');
                setS(() {
                  deleting = i;
                  editing = null;
                  moveTo = banks.firstWhere((x) => x.id != b.id).id;
                });
              },
            ),
          ]),
        ),
        if (deleting == i)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: br.warnBg, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(n > 0 ? '${b.name} has $n payments. Move them to:' : 'Delete ${b.name}?'),
              if (n > 0) ...[
                const SizedBox(height: 8),
                dropField('Move to', moveTo ?? banks.first.id, {for (final x in banks) if (x.id != b.id) x.id: x.name},
                    (v) => setS(() => moveTo = v)),
              ],
              btnRow([
                OutlinedButton(onPressed: () => setS(() => deleting = null), child: const Text('Cancel')),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: br.bad, foregroundColor: Colors.white),
                  onPressed: () => setS(() {
                    final to = moveTo ?? banks.firstWhere((x) => x.id != b.id).id;
                    removed[b.id] = to;
                    // a bank that was itself a move target now moves on too
                    removed.updateAll((k, v) => v == b.id ? to : v);
                    if (salAcc == b.id) salAcc = to;
                    banks.removeAt(i);
                    deleting = null;
                  }),
                  child: Text(n > 0 ? 'Move & delete' : 'Delete'),
                ),
              ]),
            ]),
          ),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sheetTitle(ctx, 'Salary, banks & theme', 'Used for your remaining balance'),
      TextField(
        controller: salary,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: tabular.copyWith(fontSize: 18, fontWeight: FontWeight.w800),
        decoration: InputDecoration(labelText: 'Salary per month (${cur == 'INR' ? '₹' : '€'})'),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: dropField('Salary comes into', banks.any((b) => b.id == salAcc) ? salAcc : banks.first.id,
              {for (final b in banks) b.id: b.name}, (v) => setS(() => salAcc = v)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: day,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Month starts on day'),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      dropField('Currency', cur, currencies, (v) => setS(() => cur = v)),
      sheetLabel(ctx, 'MY BANKS', '${banks.length}'),
      for (var i = 0; i < banks.length; i++) bankRow(i),
      if (adding)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(14), border: Border.all(color: br.acc)),
          child: Row(children: [
            Avatar('+', color: Color(pickColors[banks.length % pickColors.length]), size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: newC,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Bank name', hintText: 'e.g. SBI, Sparkasse'),
              ),
            ),
            IconButton(
              tooltip: 'Add',
              icon: Icon(Icons.check_circle, color: br.acc),
              onPressed: () {
                final t = newC.text.trim();
                if (t.isEmpty) return c.toast('Type a bank name');
                if (banks.any((b) => b.name.toLowerCase() == t.toLowerCase())) return c.toast('That bank already exists');
                setS(() {
                  banks.add(_BankEdit('b${DateTime.now().millisecondsSinceEpoch}', t, pickColors[banks.length % pickColors.length], isNew: true));
                  newC.clear();
                  adding = false;
                });
              },
            ),
          ]),
        )
      else
        OutlinedButton(
          onPressed: () => setS(() => adding = true),
          child: Text('＋ Add bank', style: TextStyle(color: br.acc)),
        ),
      sheetLabel(ctx, 'APP THEME', themeOf(c.s.theme).name),
      themeGrid(ctx, c.s.theme, (k) {
        c.setTheme(k);
        setS(() {});
      }),
      sheetLabel(ctx, 'BACKUP'),
      Text('Save all your data to a file, or bring a backup back (replaces what is in the app).',
          style: TextStyle(fontSize: 12.5, color: br.mut)),
      btnRow([
        OutlinedButton(onPressed: () => exportBackup(c), child: const Text('⬆ Export backup')),
        OutlinedButton(
          onPressed: () async {
            Navigator.pop(ctx);
            await importBackup(c);
          },
          child: const Text('⬇ Import backup'),
        ),
      ]),
      btnRow([
        OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: save, child: const Text('Save')),
      ]),
    ]);
  });
}

// ---------------------------------------------------------------------------
// Reminders + backup
// ---------------------------------------------------------------------------
void openBell(AppCtl c) {
  showSheet<void>(c.context, (ctx, setS) {
    final br = ctx.br;
    List<Reminder> list = [];
    if (!kIsWeb) {
      try {
        list = Notifier.plan(c.s).take(8).toList();
      } catch (_) {
        list = [];
      }
    }

    Future<void> apply() async {
      await Notifier.saveSettings();
      await c.reschedule();
      setS(() {});
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sheetTitle(ctx, '🔔 Reminders', kIsWeb ? 'Phone reminders work in the Android app' : 'What your phone will show'),
      if (!kIsWeb) ...[
        if (list.isEmpty)
          Text(Notifier.enabled ? 'No reminders in the next weeks.' : 'Reminders are off.', style: TextStyle(color: br.mut)),
        for (final r in list)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: br.c, borderRadius: BorderRadius.circular(12)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${r.when.day}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1)),
                  Text(DateFormat('MMM').format(r.when).toUpperCase(), style: TextStyle(fontSize: 9, color: br.mut, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  Text('${r.body} · ${DateFormat('HH:mm').format(r.when)}', style: TextStyle(fontSize: 11.5, color: br.mut)),
                ]),
              ),
            ]),
          ),
        sheetLabel(ctx, 'SETTINGS', '${c.scheduled} scheduled'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reminders'),
          value: Notifier.enabled,
          onChanged: (v) {
            Notifier.enabled = v;
            apply();
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reminder time'),
          subtitle: Text(Notifier.timeLabel()),
          trailing: const Icon(Icons.schedule),
          onTap: () async {
            final t = await showTimePicker(context: ctx, initialTime: TimeOfDay(hour: Notifier.hour, minute: Notifier.minute));
            if (t == null) return;
            Notifier.hour = t.hour;
            Notifier.minute = t.minute;
            apply();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Also remind the day before'),
          subtitle: const Text('Recharge uses its own days-before setting'),
          value: Notifier.dayBefore,
          onChanged: (v) {
            Notifier.dayBefore = v;
            apply();
          },
        ),
        OutlinedButton(
          onPressed: () async {
            final ok = await Notifier.requestPermission();
            await Notifier.test();
            if (!ok) c.toast('If nothing appears, allow notifications for Bill Radar in phone Settings');
          },
          child: const Text('Send test notification'),
        ),
      ],
      sheetLabel(ctx, 'BACKUP'),
      Text('Save everything to a file (keep it safe, it has your data), or bring a backup back.',
          style: TextStyle(fontSize: 12.5, color: br.mut)),
      btnRow([
        OutlinedButton(onPressed: () => exportBackup(c), child: const Text('⬆ Export backup')),
        OutlinedButton(
          onPressed: () async {
            Navigator.pop(ctx);
            await importBackup(c);
          },
          child: const Text('⬇ Import backup'),
        ),
      ]),
      btnRow([FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]),
    ]);
  });
}

Future<void> exportBackup(AppCtl c) async {
  try {
    final text = const JsonEncoder.withIndent(' ').convert({'app': 'bill-radar', 'version': 16, 'saved': todayS(), 'data': c.s.toJson()});
    final name = 'BillRadar_backup_${todayS()}.json';
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(Uint8List.fromList(utf8.encode(text)), name: name, mimeType: 'application/json')],
      fileNameOverrides: [name],
      subject: 'Bill Radar backup ${todayS()}',
    ));
  } catch (e) {
    c.toast("Couldn't export: $e");
  }
}

Future<void> importBackup(AppCtl c) async {
  try {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
    if (res == null || res.files.isEmpty) return;
    final bytes = res.files.single.bytes;
    if (bytes == null) {
      c.toast("Couldn't read the file");
      return;
    }
    final s = Store.parseBackup(utf8.decode(bytes));
    if (!c.mounted) return;
    final ok = await askConfirm(
      c.context,
      'Replace everything in the app with this backup?\n${s.bills.length} payments · ${s.chits.length} chitti · ${s.spends.length} spendings · ${s.debts.length} debts',
      'Replace',
    );
    if (!ok) return;
    await c.replaceState(s);
  } catch (e) {
    c.toast('Not a Bill Radar backup ($e)');
  }
}
