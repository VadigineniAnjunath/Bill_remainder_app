// Add / edit screens and small dialogs.

import 'package:flutter/material.dart';

import 'logic.dart';
import 'models.dart';

double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

String numText(double? v) {
  if (v == null) return '';
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

Widget textField(TextEditingController c, String label, {bool number = false, String? hint}) => TextField(
      controller: c,
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      textCapitalization: number ? TextCapitalization.none : TextCapitalization.sentences,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );

Widget dropField(String label, String value, Map<String, String> items, ValueChanged<String> onChanged) =>
    DropdownButtonFormField<String>(
      key: ValueKey('$label|$value'),
      initialValue: items.containsKey(value) ? value : items.keys.first,
      decoration: InputDecoration(labelText: label),
      items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );

Widget dateField(BuildContext context, String label, String? value, ValueChanged<String?> onChanged,
    {bool clearable = false}) {
  return InkWell(
    onTap: () async {
      final init = value != null ? parseD(value) : todayD();
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime(init.year, init.month, init.day),
        firstDate: DateTime(2020),
        lastDate: DateTime(2045),
      );
      if (picked != null) onChanged(iso(DateTime.utc(picked.year, picked.month, picked.day)));
    },
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: clearable && value != null
            ? IconButton(icon: const Icon(Icons.clear), onPressed: () => onChanged(null))
            : const Icon(Icons.calendar_today_outlined),
      ),
      child: Text(value == null ? 'Not set' : fmtDate(value)),
    ),
  );
}

void showError(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

// ---------------------------------------------------------------------------
// Add / edit a payment
// ---------------------------------------------------------------------------
class BillForm extends StatefulWidget {
  const BillForm({super.key, this.bill, required this.s, this.type});
  final Bill? bill;
  final AppState s;
  final String? type; // pre-selected section for a new payment

  @override
  State<BillForm> createState() => _BillFormState();
}

class _BillFormState extends State<BillForm> {
  final _name = TextEditingController();
  final _amt = TextEditingController();
  final _owed = TextEditingController();
  final _orig = TextEditingController();
  final _months = TextEditingController();
  final _space = TextEditingController();
  final _note = TextEditingController();
  String _type = 'sub';
  String _rep = 'monthly';
  String _acc = 'n26';
  String _saveTo = 'n26space';
  String _date = todayS();
  String? _end;
  // recharge
  int _days = 28;
  String _last = todayS();
  int _remind = 2;
  final _daysC = TextEditingController();

  bool get _isRech => _type == 'rech';

  bool get _isEmi => _type == 'emi';
  bool get _isChit => _type == 'chit';
  bool get _canSave => periodM.containsKey(_rep) && !_isEmi && !_isChit;

  @override
  void initState() {
    super.initState();
    final b = widget.bill;
    _acc = widget.s.salaryAcc;
    final t0 = widget.type;
    if (b == null && t0 != null && t0 != 'all' && typeLabel.containsKey(t0)) _setTypeQuiet(t0);
    if (b != null) {
      _name.text = b.name;
      _amt.text = numText(b.amt);
      _type = b.type;
      _rep = b.rep;
      _acc = b.acc;
      _date = b.date;
      _owed.text = numText(b.owed);
      _orig.text = numText(b.orig);
      _end = b.endDate;
      _months.text = b.monthsLeft?.toString() ?? '';
      _saveTo = b.saveTo ?? 'n26space';
      _space.text = b.space ?? '';
      _note.text = b.note ?? '';
      final nd = repDays(b.rep);
      if (nd != null) {
        _days = nd;
        _last = iso(parseD(b.date).subtract(Duration(days: nd)));
        _remind = b.remind ?? 2;
        _rep = 'monthly';
      }
    }
    if (![28, 30, 56, 84].contains(_days)) _daysC.text = '$_days';
    if (!accName.containsKey(_acc) && accName.isNotEmpty) _acc = accName.keys.first;
    if (!typeLabel.containsKey(_type) && typeLabel.isNotEmpty) _type = typeLabel.keys.first;
  }

  @override
  void dispose() {
    for (final c in [_name, _amt, _owed, _orig, _months, _space, _note, _daysC]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setType(String t) => setState(() => _setTypeQuiet(t));

  void _setTypeQuiet(String t) {
    {
      _type = t;
      if (widget.bill == null && t == 'sub' && accName.containsKey('n26')) _acc = 'n26';
      if (t == 'ins') {
        _rep = 'quarterly';
        _saveTo = 'n26space';
        if (_space.text.isEmpty) _space.text = 'Insurance';
      }
      if ((t == 'emi' || t == 'chit') && _rep == 'none') _rep = 'monthly';
    }
  }

  void _save() {
    final name = _name.text.trim();
    final amt = parseNum(_amt.text);
    if (name.isEmpty) return showError(context, 'Enter a name');
    if (amt == null || amt <= 0) return showError(context, 'Enter an amount above 0');
    if (_isRech) {
      final cd = int.tryParse(_daysC.text.trim());
      if (_daysC.text.trim().isNotEmpty) {
        if (cd == null || cd < 1 || cd > 400) return showError(context, 'Plan days must be 1–400');
        _days = cd;
      }
    }
    final old = widget.bill;
    final b = Bill(
      id: old?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      type: _type,
      amt: r2(amt),
      date: _isRech ? iso(parseD(_last).add(Duration(days: _days))) : _date,
      rep: _isRech ? 'd$_days' : (repLabel.containsKey(_rep) ? _rep : 'monthly'),
      acc: _acc,
      remind: _isRech ? _remind : null,
      saved: old?.saved ?? 0,
      saveLog: old == null ? null : List.of(old.saveLog),
      saveNext: old?.saveNext,
      example: old?.example ?? false,
    );
    final note = _note.text.trim();
    if (note.isNotEmpty) b.note = note;
    if (_isEmi) {
      final owed = parseNum(_owed.text);
      if (owed == null && _end == null) return showError(context, 'Enter the amount still owed or the end date');
      if (_end != null && _end!.compareTo(_date) < 0) return showError(context, 'End date is before the next due date');
      b.owed = owed != null ? r2(owed) : r2(amt * countUntil(_date, _rep, _end!));
      b.endDate = _end;
      final o = parseNum(_orig.text);
      if (o != null && o > 0) b.orig = r2(o);
    }
    if (_isChit) {
      final m = int.tryParse(_months.text.trim());
      if (m == null || m < 0 || (old == null && m < 1)) return showError(context, 'Enter how many months are left');
      b.monthsLeft = m;
    }
    if (_canSave) {
      b.saveTo = _saveTo;
      final sp = _space.text.trim();
      if (_saveTo == 'n26space' && sp.isNotEmpty) b.space = sp;
    }
    Navigator.pop(context, b);
  }

  List<Widget> _rechargeFields(BuildContext context) {
    const gap = SizedBox(height: 14);
    final custom = _daysC.text.trim().isNotEmpty;
    final runsOut = iso(parseD(_last).add(Duration(days: int.tryParse(_daysC.text.trim()) ?? _days)));
    return [
      Text('Plan validity', style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final n in [28, 30, 56, 84])
          ChoiceChip(
            label: Text('$n days'),
            showCheckmark: false,
            selected: !custom && _days == n,
            onSelected: (_) => setState(() {
              _days = n;
              _daysC.clear();
            }),
          ),
        SizedBox(
          width: 110,
          child: TextField(
            controller: _daysC,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Other', isDense: true),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ]),
      gap,
      dateField(context, 'Last recharge', _last, (v) => setState(() => _last = v ?? _last)),
      gap,
      dropField('Remind me', '$_remind', const {'1': '1 day before', '2': '2 days before', '3': '3 days before', '5': '5 days before'},
          (v) => setState(() => _remind = int.parse(v))),
      const SizedBox(height: 6),
      Text('Runs out on ${fmtDate(runsOut)} · reminder ${fmtDate(iso(parseD(runsOut).subtract(Duration(days: _remind))))}',
          style: Theme.of(context).textTheme.bodySmall),
      gap,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final reps = (_isEmi || _isChit) ? (Map.of(repLabel)..remove('none')) : repLabel;
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bill == null ? 'Add payment' : 'Edit payment'),
        actions: [
          if (widget.bill != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await askConfirm(context, 'Delete ${widget.bill!.name}?', 'Delete') && context.mounted) {
                  Navigator.pop(context, 'delete');
                }
              },
            ),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          textField(_name, 'Name', hint: 'e.g. Laptop, Netflix, Home Rent'),
          gap,
          dropField('Section', _type, {for (final x in sections) x.key: '${x.emoji} ${x.name}'}, _setType),
          gap,
          textField(_amt, _isEmi ? 'Monthly payment (${curSym()})' : (_isRech ? 'Recharge amount (${curSym()})' : 'Amount (${curSym()})'), number: true),
          gap,
          if (_isRech) ..._rechargeFields(context) else ...[
            dateField(context, 'Next due date', _date, (v) => setState(() => _date = v ?? _date)),
            gap,
          ],
          dropField('Pays from', _acc, accName, (v) => setState(() => _acc = v)),
          if (!_isRech) ...[
            gap,
            dropField('Repeats', _rep, reps, (v) => setState(() => _rep = v)),
          ],
          if (_isEmi) ...[
            gap,
            textField(_owed, 'Amount still owed (${curSym()})', number: true, hint: 'e.g. 340'),
            gap,
            dateField(context, 'End date (optional)', _end, (v) => setState(() => _end = v), clearable: true),
            gap,
            textField(_orig, 'Original loan (${curSym()}, optional)', number: true),
          ],
          if (_isChit) ...[
            gap,
            textField(_months, 'Months left', number: true, hint: 'e.g. 11'),
          ],
          if (_canSave) ...[
            gap,
            dropField('Set aside in', _saveTo,
                const {'n26space': 'N26 Space', 'cb': 'Commerzbank', 'n26': 'N26 main', 'cash': 'Cash', '': "Don't set aside"},
                (v) => setState(() => _saveTo = v)),
            if (_saveTo == 'n26space') ...[gap, textField(_space, 'Space name', hint: 'e.g. Insurance_DAD')],
          ],
          gap,
          textField(_note, 'Description (optional)'),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(widget.bill == null ? 'Add payment' : 'Save changes')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit a debt
// ---------------------------------------------------------------------------
class DebtForm extends StatefulWidget {
  const DebtForm({super.key, this.debt});
  final Debt? debt;

  @override
  State<DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends State<DebtForm> {
  final _name = TextEditingController();
  final _amt = TextEditingController();
  final _note = TextEditingController();
  String _dir = 'owe';
  String? _due;

  @override
  void initState() {
    super.initState();
    final d = widget.debt;
    if (d != null) {
      _name.text = d.name;
      _amt.text = numText(d.amt);
      _note.text = d.note ?? '';
      _dir = d.dir;
      _due = d.due;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amt.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final amt = parseNum(_amt.text);
    if (name.isEmpty) return showError(context, 'Enter a person or reason');
    if (amt == null || amt < 0 || (widget.debt == null && amt == 0)) return showError(context, 'Enter the amount');
    final old = widget.debt;
    final d = Debt(
      id: old?.id ?? '${DateTime.now().microsecondsSinceEpoch}d',
      name: name,
      dir: _dir,
      amt: r2(amt),
      orig: old == null ? r2(amt) : old.orig,
      due: _due,
      example: old?.example ?? false,
      pays: old == null ? null : List.of(old.pays),
    );
    final note = _note.text.trim();
    if (note.isNotEmpty) d.note = note;
    Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.debt == null ? 'Add debt' : 'Edit debt'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          textField(_name, 'Person / what for', hint: 'e.g. Mrunal'),
          gap,
          dropField('Direction', _dir, const {'owe': 'I owe them', 'owed': 'They owe me'}, (v) => setState(() => _dir = v)),
          gap,
          textField(_amt, widget.debt == null ? 'Amount (${curSym()})' : 'Amount left (${curSym()})', number: true),
          gap,
          dateField(context, 'Pay back by (optional)', _due, (v) => setState(() => _due = v), clearable: true),
          gap,
          textField(_note, 'Description (optional)'),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(widget.debt == null ? 'Add debt' : 'Save changes')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------
Future<double?> askAmount(BuildContext context, String title, String label) {
  final c = TextEditingController();
  return showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, parseNum(c.text)), child: const Text('Save')),
      ],
    ),
  );
}

Future<(double, String, int, String)?> askSalary(BuildContext context, double salary, String acc, int day, String cur) {
  final c = TextEditingController(text: salary > 0 ? numText(salary) : '');
  final dc = TextEditingController(text: '$day');
  var a = acc;
  var c2 = cur;
  return showDialog<(double, String, int, String)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Salary'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Monthly net salary (${curSym()})'),
            ),
            const SizedBox(height: 12),
            dropField('Salary goes to', a, const {'cb': 'Commerzbank', 'n26': 'N26'}, (v) => setD(() => a = v)),
            const SizedBox(height: 12),
            TextField(
              controller: dc,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'My month starts on day',
                helperText: 'Rent / salary day, e.g. 30 → month runs 30th to 29th',
              ),
            ),
            const SizedBox(height: 12),
            dropField('Currency', c2, currencies, (v) => setD(() => c2 = v)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = parseNum(c.text);
              final d = int.tryParse(dc.text.trim());
              if (v == null || v < 0 || d == null || d < 1 || d > 31) return;
              Navigator.pop(ctx, (v, a, d, c2));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> askConfirm(BuildContext context, String text, String action) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

// ---------------------------------------------------------------------------
// Add / edit spending
// ---------------------------------------------------------------------------
class SpendForm extends StatefulWidget {
  const SpendForm({super.key, this.spend});
  final Spend? spend;

  @override
  State<SpendForm> createState() => _SpendFormState();
}

class _SpendFormState extends State<SpendForm> {
  final _amt = TextEditingController();
  final _note = TextEditingController();
  String _cat = 'food';
  String _acc = accName.keys.isNotEmpty ? accName.keys.first : 'cb';
  String _date = todayS();

  @override
  void initState() {
    super.initState();
    final x = widget.spend;
    if (x != null) {
      _amt.text = numText(x.amt);
      _note.text = x.note ?? '';
      _cat = x.cat;
      _acc = x.acc;
      _date = x.date;
    }
  }

  @override
  void dispose() {
    _amt.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final amt = parseNum(_amt.text);
    if (amt == null || amt <= 0) return showError(context, 'Enter an amount above 0');
    final x = Spend(
      id: widget.spend?.id ?? '${DateTime.now().microsecondsSinceEpoch}s',
      date: _date,
      amt: r2(amt),
      cat: _cat,
      acc: _acc,
    );
    final note = _note.text.trim();
    if (note.isNotEmpty) x.note = note;
    Navigator.pop(context, x);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.spend == null ? 'Add spending' : 'Edit spending'),
        actions: [
          if (widget.spend != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await askConfirm(context, 'Delete this spending?', 'Delete') && context.mounted) {
                  Navigator.pop(context, 'delete');
                }
              },
            ),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _amt,
            autofocus: widget.spend == null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: Theme.of(context).textTheme.headlineSmall,
            decoration: InputDecoration(labelText: 'Amount (${curSym()})'),
          ),
          gap,
          LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 3 * 8) / 4;
            final cs = Theme.of(context).colorScheme;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in spendCats.entries)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _cat = c.key),
                  child: Container(
                    width: w,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _cat == c.key ? cs.primary : Colors.transparent, width: 2),
                    ),
                    child: Column(children: [
                      Text(c.value.split(' ').first, style: const TextStyle(fontSize: 22)),
                      const SizedBox(height: 2),
                      Text(c.value.split(' ').skip(1).join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _cat == c.key ? cs.onSurface : cs.onSurfaceVariant)),
                    ]),
                  ),
                ),
            ]);
          }),
          gap,
          dateField(context, 'Date', _date, (v) => setState(() => _date = v ?? _date)),
          gap,
          dropField('Paid from', _acc, accName, (v) => setState(() => _acc = v)),
          gap,
          textField(_note, 'Note (optional)', hint: 'e.g. Lidl, dinner with friends'),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(widget.spend == null ? 'Add spending' : 'Save changes')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit a wishlist item
// ---------------------------------------------------------------------------
class WishForm extends StatefulWidget {
  const WishForm({super.key, this.wish});
  final WishItem? wish;

  @override
  State<WishForm> createState() => _WishFormState();
}

class _WishFormState extends State<WishForm> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _emiAmt = TextEditingController();
  final _emiMonths = TextEditingController();
  final _note = TextEditingController();
  String _prio = 'nice';
  String _mode = 'once';
  String _emoji = '🎁';

  @override
  void initState() {
    super.initState();
    final w = widget.wish;
    if (w != null) {
      _name.text = w.name;
      _price.text = numText(w.price);
      _prio = w.prio;
      _mode = w.mode;
      _emiAmt.text = numText(w.emiAmt);
      _emiMonths.text = w.emiMonths?.toString() ?? '';
      _note.text = w.note ?? '';
      _emoji = w.emoji ?? '🎁';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _emiAmt, _emiMonths, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final price = parseNum(_price.text);
    if (name.isEmpty) return showError(context, 'Enter what you want to buy');
    if (price == null || price <= 0) return showError(context, 'Enter the price');
    final w = WishItem(
      id: widget.wish?.id ?? '${DateTime.now().microsecondsSinceEpoch}w',
      name: name,
      price: r2(price),
      prio: _prio,
      mode: _mode,
      added: widget.wish?.added ?? todayS(),
      emoji: _emoji,
    );
    if (_mode == 'emi') {
      final m = int.tryParse(_emiMonths.text.trim());
      if (m == null || m < 1) return showError(context, 'Enter the number of EMI months');
      final a = parseNum(_emiAmt.text);
      w.emiMonths = m;
      w.emiAmt = r2(a != null && a > 0 ? a : price / m);
    }
    final note = _note.text.trim();
    if (note.isNotEmpty) w.note = note;
    Navigator.pop(context, w);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.wish == null ? 'Add to wishlist' : 'Edit wish'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in wishEmojis)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _emoji = e),
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _emoji == e ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2),
                  ),
                  child: Text(e, style: const TextStyle(fontSize: 20)),
                ),
              ),
          ]),
          gap,
          textField(_name, 'What do you want to buy?', hint: 'e.g. Laptop, Bike, Flight to India'),
          gap,
          textField(_price, 'Price (${curSym()})', number: true),
          gap,
          dropField('Priority', _prio, const {'must': 'Must have', 'nice': 'Nice to have'}, (v) => setState(() => _prio = v)),
          gap,
          dropField('How will you pay?', _mode, const {'once': 'Pay at once', 'emi': 'EMI (monthly)'}, (v) => setState(() => _mode = v)),
          if (_mode == 'emi') ...[
            gap,
            textField(_emiMonths, 'Number of months', number: true, hint: 'e.g. 6'),
            gap,
            textField(_emiAmt, 'Monthly EMI (${curSym()}, optional)', number: true, hint: 'Empty = price ÷ months'),
          ],
          gap,
          textField(_note, 'Note or link (optional)'),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(widget.wish == null ? 'Add to wishlist' : 'Save changes')),
        ],
      ),
    );
  }
}

const wishEmojis = ['🎁', '🎧', '📱', '💻', '✈️', '🚲', '🎮', '⌚', '👟', '🛋', '📷', '🚗'];

/// Savings you have now + safety buffer.
Future<(double, double)?> askWishSettings(BuildContext context, double savings, double buffer) {
  final sc = TextEditingController(text: savings > 0 ? numText(savings) : '');
  final bc = TextEditingController(text: numText(buffer));
  return showDialog<(double, double)>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Wishlist planning'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: sc,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Savings I have now (${curSym()})', helperText: 'Money you can use for the wishlist'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: bc,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Safety buffer (${curSym()})', helperText: 'Never planned for buying, kept for surprises'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final sv = parseNum(sc.text.isEmpty ? '0' : sc.text);
            final bf = parseNum(bc.text.isEmpty ? '0' : bc.text);
            if (sv == null || bf == null || sv < 0 || bf < 0) return;
            Navigator.pop(ctx, (r2(sv), r2(bf)));
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
