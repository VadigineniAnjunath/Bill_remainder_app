// Data model for Bill Radar (v16: banks, sections, recharge, themes, debt repayments).
// Field names match the web version's backup JSON exactly, so a backup
// imports without any conversion.

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
double? _dn(dynamic v) => v == null ? null : (v as num).toDouble();
int? _in(dynamic v) => v == null ? null : (v as num).toInt();
String? _sn(dynamic v) => v?.toString();

Map<String, dynamic> _clean(Map<String, dynamic> m) =>
    m..removeWhere((k, v) => v == null);

/// One entry in a saving history (monthly saving, or paying from the Space).
class SaveLogEntry {
  String k; // 'save' or 'paid'
  String d; // date it belongs to (yyyy-mm-dd)
  double a; // amount
  double? from; // for 'paid': how much was saved at that time
  String? on; // day the button was tapped

  SaveLogEntry({required this.k, required this.d, required this.a, this.from, this.on});

  factory SaveLogEntry.fromJson(Map<String, dynamic> j) => SaveLogEntry(
        k: j['k'].toString(),
        d: j['d'].toString(),
        a: _d(j['a']),
        from: _dn(j['from']),
        on: _sn(j['on']),
      );

  Map<String, dynamic> toJson() => _clean({'k': k, 'd': d, 'a': a, 'from': from, 'on': on});
}

/// A recurring or one-off payment: subscription, EMI, chitti, insurance or bill.
class Bill {
  String id;
  String name;
  String type; // sub | emi | chit | ins | bill
  double amt; // regular payment amount
  String date; // next due date, yyyy-mm-dd
  String rep; // none | weekly | monthly | quarterly | yearly
  String acc; // cb | n26 | cash
  double? owed; // EMI: amount still owed
  double? orig; // EMI: original loan (optional)
  String? endDate; // EMI: end date from the bank (optional)
  int? monthsLeft; // chitti
  String? note;
  String? saveTo; // quarterly/yearly: n26space | cb | n26 | cash | '' (don't set aside)
  String? space; // N26 Space name
  String? saveNext; // next monthly saving date
  double saved; // saved so far for the next payment
  List<SaveLogEntry> saveLog;
  bool example;
  int? remind; // recharge: remind this many days before it runs out

  Bill({
    required this.id,
    required this.name,
    required this.type,
    required this.amt,
    required this.date,
    this.rep = 'monthly',
    this.acc = 'cb',
    this.owed,
    this.orig,
    this.endDate,
    this.monthsLeft,
    this.note,
    this.saveTo,
    this.space,
    this.saveNext,
    this.saved = 0,
    List<SaveLogEntry>? saveLog,
    this.example = false,
    this.remind,
  }) : saveLog = saveLog ?? [];

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? 'bill').toString(),
        amt: _d(j['amt']),
        date: j['date'].toString(),
        rep: (j['rep'] ?? 'monthly').toString(),
        acc: (j['acc'] ?? 'cb').toString(),
        owed: _dn(j['owed']),
        orig: _dn(j['orig']),
        endDate: _sn(j['endDate']),
        monthsLeft: _in(j['monthsLeft']),
        note: _sn(j['note']),
        saveTo: _sn(j['saveTo']),
        space: _sn(j['space']),
        saveNext: _sn(j['saveNext']),
        saved: _d(j['saved']),
        saveLog: ((j['saveLog'] as List?) ?? [])
            .map((e) => SaveLogEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        example: j['example'] == true,
        remind: _in(j['remind']),
      );

  Map<String, dynamic> toJson() => _clean({
        'id': id,
        'name': name,
        'type': type,
        'amt': amt,
        'date': date,
        'rep': rep,
        'acc': acc,
        'owed': owed,
        'orig': orig,
        'endDate': endDate,
        'monthsLeft': monthsLeft,
        'note': note,
        'saveTo': saveTo,
        'space': space,
        'saveNext': saveNext,
        'saved': saved == 0 ? null : saved,
        'saveLog': saveLog.isEmpty ? null : saveLog.map((e) => e.toJson()).toList(),
        'example': example ? true : null,
        'remind': remind,
      });
}

/// One repayment of a debt.
class DebtPay {
  String date;
  double amt;
  DebtPay({required this.date, required this.amt});
  factory DebtPay.fromJson(Map<String, dynamic> j) => DebtPay(date: j['date'].toString(), amt: _d(j['amt']));
  Map<String, dynamic> toJson() => {'date': date, 'amt': amt};
}

/// Money borrowed or lent. [amt] is what is still left; [orig] the full amount.
class Debt {
  String id;
  String name;
  String dir; // owe | owed
  double amt;
  double? orig;
  String? due;
  String? note;
  bool example;
  List<DebtPay> pays;

  Debt({
    required this.id,
    required this.name,
    required this.dir,
    required this.amt,
    this.orig,
    this.due,
    this.note,
    this.example = false,
    List<DebtPay>? pays,
  }) : pays = pays ?? [];

  /// Full amount (falls back to what is left + what was paid back).
  double get total => orig ?? (amt + pays.fold<double>(0.0, (t, p) => t + p.amt));

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        name: (j['name'] ?? '').toString(),
        dir: (j['dir'] ?? 'owe').toString(),
        amt: _d(j['amt']),
        orig: _dn(j['orig']),
        due: _sn(j['due']),
        note: _sn(j['note']),
        example: j['example'] == true,
        pays: ((j['pays'] as List?) ?? []).map((e) => DebtPay.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );

  Map<String, dynamic> toJson() => _clean({
        'id': id,
        'name': name,
        'dir': dir,
        'amt': amt,
        'orig': orig,
        'due': due,
        'note': note,
        'example': example ? true : null,
        'pays': pays.isEmpty ? null : pays.map((p) => p.toJson()).toList(),
      });
}

/// An EMI or chitti that finished: its monthly amount is now free.
class Freed {
  String id;
  String name;
  double amt;
  String type;
  String from; // first month the money is free

  Freed({required this.id, required this.name, required this.amt, required this.type, required this.from});

  factory Freed.fromJson(Map<String, dynamic> j) => Freed(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        amt: _d(j['amt']),
        type: (j['type'] ?? 'emi').toString(),
        from: j['from'].toString(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'amt': amt, 'type': type, 'from': from};
}

/// One "Paid" tap: what was paid, when, and the payment as it was before
/// (so the tap can be undone exactly).
class PaidEntry {
  String id;
  String billId;
  String name;
  String type;
  String acc;
  double amt;
  String due; // the due date that was paid
  String on; // the day "Paid" was tapped
  Map<String, dynamic> before; // the payment before it was marked paid

  PaidEntry({
    required this.id,
    required this.billId,
    required this.name,
    required this.type,
    required this.acc,
    required this.amt,
    required this.due,
    required this.on,
    required this.before,
  });

  factory PaidEntry.fromJson(Map<String, dynamic> j) => PaidEntry(
        id: (j['id'] ?? '').toString(),
        billId: (j['billId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? 'bill').toString(),
        acc: (j['acc'] ?? 'cb').toString(),
        amt: _d(j['amt']),
        due: j['due'].toString(),
        on: j['on'].toString(),
        before: Map<String, dynamic>.from((j['before'] as Map?) ?? {}),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'billId': billId,
        'name': name,
        'type': type,
        'acc': acc,
        'amt': amt,
        'due': due,
        'on': on,
        'before': before,
      };
}

/// Day-to-day spending (groceries, eating out, shopping …).
class Spend {
  String id;
  String date;
  double amt;
  String cat;
  String acc;
  String? note;

  Spend({required this.id, required this.date, required this.amt, required this.cat, this.acc = 'cb', this.note});

  factory Spend.fromJson(Map<String, dynamic> j) => Spend(
        id: (j['id'] ?? '').toString(),
        date: j['date'].toString(),
        amt: _d(j['amt']),
        cat: (j['cat'] ?? 'other').toString(),
        acc: (j['acc'] ?? 'cb').toString(),
        note: _sn(j['note']),
      );

  Map<String, dynamic> toJson() => _clean({'id': id, 'date': date, 'amt': amt, 'cat': cat, 'acc': acc, 'note': note});
}

/// Something you want to buy later.
class WishItem {
  String id;
  String name;
  double price;
  String prio; // must | nice
  String mode; // once | emi
  double? emiAmt;
  int? emiMonths;
  String? note;
  String added;
  String? emoji;

  WishItem({
    required this.id,
    required this.name,
    required this.price,
    this.prio = 'nice',
    this.mode = 'once',
    this.emiAmt,
    this.emiMonths,
    this.note,
    required this.added,
    this.emoji,
  });

  factory WishItem.fromJson(Map<String, dynamic> j) => WishItem(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        price: _d(j['price']),
        prio: (j['prio'] ?? 'nice').toString(),
        mode: (j['mode'] ?? 'once').toString(),
        emiAmt: _dn(j['emiAmt']),
        emiMonths: _in(j['emiMonths']),
        note: _sn(j['note']),
        added: (j['added'] ?? '2026-01-01').toString(),
        emoji: _sn(j['emoji']),
      );

  Map<String, dynamic> toJson() => _clean({
        'id': id,
        'name': name,
        'price': price,
        'prio': prio,
        'mode': mode,
        'emiAmt': emiAmt,
        'emiMonths': emiMonths,
        'note': note,
        'added': added,
        'emoji': emoji,
      });
}

/// One recorded chitti payment. [count] > 1 is a summary of earlier months.
class ChitPay {
  String id;
  String date;
  double total; // paid to the organizer for this entry
  double mine; // your part
  double partner; // partner's part (0 when not shared)
  int count; // number of months this entry covers
  String? note;

  ChitPay({
    required this.id,
    required this.date,
    required this.total,
    required this.mine,
    this.partner = 0,
    this.count = 1,
    this.note,
  });

  factory ChitPay.fromJson(Map<String, dynamic> j) => ChitPay(
        id: (j['id'] ?? '').toString(),
        date: j['date'].toString(),
        total: _d(j['total']),
        mine: _d(j['mine']),
        partner: _d(j['partner']),
        count: _in(j['count']) ?? 1,
        note: _sn(j['note']),
      );

  Map<String, dynamic> toJson() => _clean({
        'id': id,
        'date': date,
        'total': total,
        'mine': mine,
        'partner': partner,
        'count': count == 1 ? null : count,
        'note': note,
      });
}

/// A chitti (chit fund) you are in, with its own payment log.
class Chit {
  String id;
  String name;
  String? organizer;
  String kind; // fixed | auction
  double value; // chit value (the full pot)
  int months; // duration
  double monthly; // usual monthly installment
  String start; // first month
  bool shared;
  String? partner;
  double myShare; // your share in %, e.g. 50
  List<ChitPay> pays;
  String? liftedOn; // when you received the chit
  double? received; // amount received
  String? note;

  Chit({
    required this.id,
    required this.name,
    this.organizer,
    this.kind = 'fixed',
    required this.value,
    required this.months,
    required this.monthly,
    required this.start,
    this.shared = false,
    this.partner,
    this.myShare = 100,
    List<ChitPay>? pays,
    this.liftedOn,
    this.received,
    this.note,
  }) : pays = pays ?? [];

  factory Chit.fromJson(Map<String, dynamic> j) => Chit(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        organizer: _sn(j['organizer']),
        kind: (j['kind'] ?? 'fixed').toString(),
        value: _d(j['value']),
        months: _in(j['months']) ?? 1,
        monthly: _d(j['monthly']),
        start: j['start'].toString(),
        shared: j['shared'] == true,
        partner: _sn(j['partner']),
        myShare: _dn(j['myShare']) ?? 100,
        pays: ((j['pays'] as List?) ?? []).map((e) => ChitPay.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        liftedOn: _sn(j['liftedOn']),
        received: _dn(j['received']),
        note: _sn(j['note']),
      );

  Map<String, dynamic> toJson() => _clean({
        'id': id,
        'name': name,
        'organizer': organizer,
        'kind': kind,
        'value': value,
        'months': months,
        'monthly': monthly,
        'start': start,
        'shared': shared ? true : null,
        'partner': partner,
        'myShare': myShare,
        'pays': pays.map((p) => p.toJson()).toList(),
        'liftedOn': liftedOn,
        'received': received,
        'note': note,
      });
}

/// A bank account (or cash) that payments come from.
class BankDef {
  String id;
  String name;
  int color; // ARGB
  BankDef({required this.id, required this.name, required this.color});
  factory BankDef.fromJson(Map<String, dynamic> j) =>
      BankDef(id: j['id'].toString(), name: (j['name'] ?? j['id']).toString(), color: _in(j['color']) ?? 0xFF7AA2FF);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};
}

/// A group of payments: EMIs, Rent & bills, Subscriptions … or one you made yourself.
class SectionDef {
  String key;
  String name;
  String emoji;
  int? color; // null = the theme's colour for this section
  SectionDef({required this.key, required this.name, required this.emoji, this.color});
  bool get builtIn => builtInSections.contains(key);
  factory SectionDef.fromJson(Map<String, dynamic> j) => SectionDef(
        key: j['key'].toString(),
        name: (j['name'] ?? j['key']).toString(),
        emoji: (j['emoji'] ?? '📦').toString(),
        color: _in(j['color']),
      );
  Map<String, dynamic> toJson() => _clean({'key': key, 'name': name, 'emoji': emoji, 'color': color});
}

const builtInSections = ['emi', 'bill', 'sub', 'rech', 'chit', 'ins'];

List<BankDef> defaultBanks() => [
      BankDef(id: 'cb', name: 'Commerzbank', color: 0xFFF5D547),
      BankDef(id: 'n26', name: 'N26', color: 0xFF5EC8C0),
      BankDef(id: 'cash', name: 'Cash', color: 0xFFA78BFA),
    ];

List<SectionDef> defaultSections() => [
      SectionDef(key: 'emi', name: 'EMIs', emoji: '💳'),
      SectionDef(key: 'bill', name: 'Rent & bills', emoji: '🏠'),
      SectionDef(key: 'sub', name: 'Subscriptions', emoji: '🔁'),
      SectionDef(key: 'ins', name: 'Insurance', emoji: '🛡'),
      SectionDef(key: 'rech', name: 'Recharge', emoji: '📶'),
      SectionDef(key: 'chit', name: 'Chitti', emoji: '🪙'),
    ];

/// Everything the app stores.
class AppState {
  double salary;
  String salaryAcc;
  bool salaryExample;
  int cycleDay; // the day your month starts (rent + salary), e.g. 30
  String currency; // EUR or INR
  List<Bill> bills;
  List<Debt> debts;
  List<Freed> freed;
  List<PaidEntry> paid;
  List<Spend> spends;
  List<WishItem> wishes;
  List<Chit> chits;
  double wishSavings; // savings you have now
  double wishBuffer; // money never planned for the wishlist
  List<BankDef> banks;
  List<SectionDef> sections;
  String theme;

  AppState({
    this.salary = 0,
    this.salaryAcc = 'cb',
    this.salaryExample = false,
    this.cycleDay = 30,
    this.currency = 'EUR',
    List<Bill>? bills,
    List<Debt>? debts,
    List<Freed>? freed,
    List<PaidEntry>? paid,
    List<Spend>? spends,
    List<WishItem>? wishes,
    List<Chit>? chits,
    this.wishSavings = 0,
    this.wishBuffer = 200,
    List<BankDef>? banks,
    List<SectionDef>? sections,
    this.theme = 'midnight',
  })  : banks = banks ?? defaultBanks(),
        sections = sections ?? defaultSections(),
        bills = bills ?? [],
        debts = debts ?? [],
        freed = freed ?? [],
        paid = paid ?? [],
        spends = spends ?? [],
        wishes = wishes ?? [],
        chits = chits ?? [];

  factory AppState.empty() => AppState();

  static List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
      ((v as List?) ?? []).map((e) => f(Map<String, dynamic>.from(e as Map))).toList();

  factory AppState.fromJson(Map<String, dynamic> j) => AppState._from(j).._upgrade();

  factory AppState._from(Map<String, dynamic> j) => AppState(
        salary: _d(j['salary']),
        salaryAcc: (j['salaryAcc'] ?? 'cb').toString(),
        salaryExample: j['salaryExample'] == true,
        cycleDay: _in(j['cycleDay']) ?? 30,
        currency: (j['currency'] ?? 'EUR').toString(),
        bills: _list(j['bills'], Bill.fromJson),
        debts: _list(j['debts'], Debt.fromJson),
        freed: _list(j['freed'], Freed.fromJson),
        paid: _list(j['paid'], PaidEntry.fromJson),
        spends: _list(j['spends'], Spend.fromJson),
        wishes: _list(j['wishes'], WishItem.fromJson),
        chits: _list(j['chits'], Chit.fromJson),
        wishSavings: _d(j['wishSavings']),
        wishBuffer: _dn(j['wishBuffer']) ?? 200,
        banks: j['banks'] is List ? _list(j['banks'], BankDef.fromJson) : null,
        sections: j['sections'] is List ? _list(j['sections'], SectionDef.fromJson) : null,
        theme: (j['theme'] ?? 'midnight').toString(),
      );

  /// Older data (before v16): make sure every bank and section that is used exists.
  void _upgrade() {
    if (banks.isEmpty) banks = defaultBanks();
    if (sections.isEmpty) sections = defaultSections();
    final usedAcc = <String>{salaryAcc, ...bills.map((b) => b.acc), ...spends.map((x) => x.acc), ...paid.map((p) => p.acc)};
    for (final a in usedAcc) {
      if (a.isNotEmpty && !banks.any((b) => b.id == a)) {
        final d = defaultBanks().where((b) => b.id == a);
        banks.add(d.isNotEmpty ? d.first : BankDef(id: a, name: a, color: 0xFF94A3B8));
      }
    }
    // built-in sections added in later versions (e.g. Recharge)
    for (final d in defaultSections()) {
      if (!sections.any((x) => x.key == d.key)) sections.add(d);
    }
    final usedTypes = <String>{...bills.map((b) => b.type), ...paid.map((p) => p.type)};
    for (final t in usedTypes) {
      if (!sections.any((x) => x.key == t)) sections.add(SectionDef(key: t, name: t, emoji: '📦'));
    }
    for (final d in debts) {
      d.orig ??= d.amt + d.pays.fold<double>(0.0, (t, p) => t + p.amt);
    }
  }

  Map<String, dynamic> toJson() => {
        'salary': salary,
        'salaryAcc': salaryAcc,
        'salaryExample': salaryExample,
        'cycleDay': cycleDay,
        'currency': currency,
        'bills': bills.map((b) => b.toJson()).toList(),
        'debts': debts.map((d) => d.toJson()).toList(),
        'freed': freed.map((f) => f.toJson()).toList(),
        'paid': paid.map((p) => p.toJson()).toList(),
        'spends': spends.map((x) => x.toJson()).toList(),
        'wishes': wishes.map((w) => w.toJson()).toList(),
        'chits': chits.map((c) => c.toJson()).toList(),
        'wishSavings': wishSavings,
        'wishBuffer': wishBuffer,
        'banks': banks.map((b) => b.toJson()).toList(),
        'sections': sections.map((x) => x.toJson()).toList(),
        'theme': theme,
      };
}
