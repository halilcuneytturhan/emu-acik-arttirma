part of 'combat_match.dart';

/// Vuruşun geldiği yer: kafa sersemletir, gövde nefes keser, bacak yavaşlatır.
enum _Zone { head, body, leg }

/// Hamlenin gövde hareketi. Sırası çevrimiçi mesajda gider: yenisi sona eklenir.
enum _A {
  jab, cross, hook, upper, overhand, bodyJab, bodyHook, elbow, knee, //
  low, mid, high, push, spin, spinHook, axe, //
  shoot, grip, snap, suplex, lift, trip, shoulder, hip, //
  lunge, cut, lowLunge, fleche, //
  gnp, gnpElbow, roll, //
  gnpBody, gnpRib,
}

class _Move {
  const _Move(this.a, this.label, this.zone, this.wind, this.rec, this.reach, this.mul, this.cost, {this.pts = 1, this.heavy = false, this.rear = false});
  final _A a;
  final String label;
  final _Zone zone;

  /// Darbeye kadar ve darbeden sonra geçen süre (sn), menzil (m).
  final double wind, rec, reach;

  /// Hasar çarpanı ve harcanan güç.
  final double mul, cost;
  final int pts;
  final bool heavy;

  /// Arkadaki el/ayakla mı?
  final bool rear;

  bool get isThrow => a.index >= _A.suplex.index && a.index <= _A.hip.index;

  /// Rakip omuzun üstünden aşar, arkaya düşer.
  bool get over => isThrow && a != _A.trip;
  bool get isKick => a.index >= _A.low.index && a.index <= _A.axe.index;
  bool get onGround => a.index >= _A.gnp.index;
  bool get strike => !isThrow && a != _A.shoot && a != _A.grip;

  static const all = {
    _A.jab: _Move(_A.jab, 'DİREKT', _Zone.head, 0.13, 0.15, 1.3, 0.85, 0.05),
    _A.cross: _Move(_A.cross, 'SAĞ DİREKT', _Zone.head, 0.16, 0.19, 1.28, 1.15, 0.065, rear: true),
    _A.hook: _Move(_A.hook, 'KROŞE', _Zone.head, 0.18, 0.2, 1.15, 1.3, 0.075),
    _A.upper: _Move(_A.upper, 'APARKAT', _Zone.head, 0.3, 0.3, 1.1, 1.15, 0.22, pts: 2, heavy: true, rear: true),
    _A.overhand: _Move(_A.overhand, 'SALLAMA', _Zone.head, 0.38, 0.32, 1.3, 1.3, 0.25, pts: 2, heavy: true, rear: true),
    _A.bodyJab: _Move(_A.bodyJab, 'GÖVDE DİREKT', _Zone.body, 0.16, 0.17, 1.25, 0.9, 0.055),
    _A.bodyHook: _Move(_A.bodyHook, 'CİĞER KROŞESİ', _Zone.body, 0.3, 0.28, 1.12, 0.95, 0.2, pts: 2, heavy: true),
    _A.elbow: _Move(_A.elbow, 'DİRSEK', _Zone.head, 0.18, 0.22, 1.08, 1.4, 0.08, rear: true),
    _A.knee: _Move(_A.knee, 'DİZ', _Zone.body, 0.27, 0.28, 1.05, 1.0, 0.2, pts: 2, heavy: true, rear: true),
    _A.low: _Move(_A.low, 'ALÇAK TEKME', _Zone.leg, 0.25, 0.26, 1.42, 0.85, 0.15, rear: true),
    _A.mid: _Move(_A.mid, 'ORTA TEKME', _Zone.body, 0.32, 0.3, 1.45, 0.95, 0.2, pts: 2, heavy: true, rear: true),
    _A.high: _Move(_A.high, 'KAFA TEKMESİ', _Zone.head, 0.4, 0.34, 1.42, 1.35, 0.27, pts: 3, heavy: true, rear: true),
    _A.push: _Move(_A.push, 'İTME TEKMESİ', _Zone.body, 0.2, 0.24, 1.5, 0.8, 0.07),
    _A.spin: _Move(_A.spin, 'DÖNER TEKME', _Zone.body, 0.4, 0.3, 1.45, 1.15, 0.24, pts: 4, heavy: true, rear: true),
    _A.spinHook: _Move(_A.spinHook, 'DÖNER KAFA TEKMESİ', _Zone.head, 0.46, 0.34, 1.42, 1.3, 0.28, pts: 5, heavy: true, rear: true),
    _A.axe: _Move(_A.axe, 'BALTA TEKME', _Zone.head, 0.36, 0.32, 1.35, 1.1, 0.22, pts: 3, heavy: true),
    _A.shoot: _Move(_A.shoot, 'DALIŞ', _Zone.leg, 0.28, 0.34, 1.55, 1, 0.2, heavy: true),
    _A.grip: _Move(_A.grip, 'KAVRAMA', _Zone.body, 0.16, 0.18, 1.12, 0, 0.06),
    _A.snap: _Move(_A.snap, 'ÇEKME', _Zone.body, 0.14, 0.2, 1.3, 0.8, 0.05),
    _A.suplex: _Move(_A.suplex, 'SUPLEKS', _Zone.body, 0.3, 0.66, 1.1, 1.5, 0.2, pts: 4, heavy: true),
    _A.lift: _Move(_A.lift, 'KÜNDE', _Zone.body, 0.36, 0.66, 1.1, 1.7, 0.24, pts: 5, heavy: true),
    _A.trip: _Move(_A.trip, 'ÇELME', _Zone.leg, 0.22, 0.5, 1.12, 1.1, 0.14, pts: 2, heavy: true, rear: true),
    _A.shoulder: _Move(_A.shoulder, 'OMUZ ATIŞI', _Zone.body, 0.32, 0.66, 1.1, 1.5, 0.2, pts: 4, heavy: true),
    _A.hip: _Move(_A.hip, 'KALÇA ATIŞI', _Zone.body, 0.34, 0.66, 1.1, 1.6, 0.22, pts: 4, heavy: true),
    _A.lunge: _Move(_A.lunge, 'HAMLE', _Zone.body, 0.2, 0.24, 2.0, 1, 0.09),
    _A.cut: _Move(_A.cut, 'KESME', _Zone.head, 0.18, 0.22, 1.8, 1, 0.08),
    _A.lowLunge: _Move(_A.lowLunge, 'ALÇAK HAMLE', _Zone.leg, 0.22, 0.26, 2.0, 1, 0.09),
    _A.fleche: _Move(_A.fleche, 'FLEŞ', _Zone.body, 0.32, 0.4, 2.7, 1, 0.22, heavy: true),
    _A.gnp: _Move(_A.gnp, 'YERDE YUMRUK', _Zone.head, 0.16, 0.16, 9, 0.8, 0.05),
    _A.gnpElbow: _Move(_A.gnpElbow, 'YERDE DİRSEK', _Zone.head, 0.3, 0.24, 9, 0.8, 0.16, pts: 2, heavy: true, rear: true),
    _A.gnpBody: _Move(_A.gnpBody, 'YERDE CİĞER', _Zone.body, 0.17, 0.17, 9, 0.75, 0.05),
    _A.gnpRib: _Move(_A.gnpRib, 'KABURGA DİRSEĞİ', _Zone.body, 0.3, 0.25, 9, 0.75, 0.16, pts: 2, heavy: true, rear: true),
    _A.roll: _Move(_A.roll, 'ÇEVİRME', _Zone.body, 0.3, 0.34, 9, 0.8, 0.12, pts: 2),
  };

  /// Tuş ve joystick yönüne göre hamle. [aim] 1 yukarı, -1 aşağı, 0 düz;
  /// [back] geri çekilirken; [chain] kaçıncı hızlı vuruş.
  static _Move pick(Discipline d, int btn, int aim, bool back, double dist, int chain) {
    final a = switch (d) {
      Discipline.boxing => btn == 0
          ? (aim < 0 ? _A.bodyJab : (aim > 0 ? _A.hook : const [_A.jab, _A.cross, _A.hook][chain % 3]))
          : (aim < 0 ? _A.bodyHook : (aim > 0 ? _A.upper : (back ? _A.overhand : (chain.isEven ? _A.overhand : _A.upper)))),
      Discipline.mma => btn == 0
          ? (aim < 0 ? _A.bodyHook : (aim > 0 ? (dist < 1.05 ? _A.elbow : _A.overhand) : const [_A.jab, _A.cross, _A.hook][chain % 3]))
          : (aim < 0 ? _A.low : (aim > 0 ? _A.high : (back ? _A.push : (dist < 0.98 ? _A.knee : _A.mid)))),
      Discipline.taekwondo => btn == 0
          ? (aim < 0 ? _A.push : (aim > 0 ? _A.high : const [_A.mid, _A.push, _A.mid][chain % 3]))
          : (aim < 0 ? _A.axe : (aim > 0 ? _A.spinHook : _A.spin)),
      Discipline.wrestling => btn == 0 ? _A.grip : (aim < 0 ? _A.trip : (aim > 0 ? _A.lift : _A.suplex)),
      Discipline.judo => btn == 0 ? _A.grip : (aim < 0 ? _A.trip : (aim > 0 ? _A.hip : _A.shoulder)),
      Discipline.fencing => btn == 0 ? (aim < 0 ? _A.lowLunge : (aim > 0 ? _A.cut : (chain.isEven ? _A.lunge : _A.cut))) : _A.fleche,
    };
    return all[a]!;
  }
}

/// Yerdeki bitiriş: boğma, kol kilidi, tuş, tutuş (osaekomi), Kimura, üçgen.
/// Sırası çevrimiçi mesajda gider: yenisi sona eklenir.
enum _Lock {
  choke('BOĞMA'),
  armbar('KOL KİLİDİ'),
  pin('TUŞ'),
  hold('TUTUŞ'),
  kimura('KİMURA'),
  triangle('ÜÇGEN BOĞMA');

  const _Lock(this.label);
  final String label;
}

/// Gard duruşu.
enum _Guard { classic, low, peek, shell, long }

/// Dövüşçünün tarzı: duruşu, gardı, ayak oyunu, imza hamlesi ve botun planı.
class _Style {
  const _Style(this.name, this.plan, {this.guard = _Guard.classic, this.lefty = false, this.bounce = 1, this.sig});
  final String name;
  final _BotPlan plan;
  final _Guard guard;

  /// Solak: sağ ayağı ve sağ eli önde.
  final bool lefty;
  final double bounce;
  final _A? sig;

  static const _kelebek = _Style('KELEBEK', _BotPlan(aggro: 1.0, guard: 1.0, evade: 1.7, range: 1.25, circle: 1.7, heavy: 0.2), guard: _Guard.low, bounce: 1.7, sig: _A.jab);
  static const _baski = _Style('BASKICI', _BotPlan(aggro: 1.35, guard: 0.9, evade: 1.3, range: 0.95, circle: 0.7, heavy: 0.36, low: 0.3), guard: _Guard.peek, sig: _A.overhand);
  static const _savunma = _Style('SAVUNMA USTASI', _BotPlan(aggro: 0.8, guard: 1.5, evade: 1.8, range: 1.2, circle: 1.1, heavy: 0.28), guard: _Guard.shell, bounce: 0.7, sig: _A.cross);
  static const _agir = _Style('AĞIR VURUCU', _BotPlan(aggro: 0.95, guard: 0.8, range: 1.1, circle: 0.6, heavy: 0.5), guard: _Guard.long, bounce: 0.5, sig: _A.overhand);
  static const _seri = _Style('SERİ VURUCU', _BotPlan(aggro: 1.45, guard: 0.8, evade: 1.1, range: 1.05, circle: 1.2, heavy: 0.16), bounce: 1.4, sig: _A.hook);
  static const _ciger = _Style('GÖVDE USTASI', _BotPlan(aggro: 1.15, guard: 1.0, range: 1.0, circle: 0.8, heavy: 0.34, low: 0.5), sig: _A.bodyHook);
  static const _tekmeci = _Style('TEKMECİ', _BotPlan(aggro: 1.0, guard: 1.0, evade: 1.2, range: 1.35, circle: 1.2, heavy: 0.42, low: 0.35, shoot: 0.3), guard: _Guard.long, sig: _A.low);
  static const _gurescimma = _Style('YER USTASI', _BotPlan(aggro: 0.95, guard: 1.0, range: 1.2, circle: 0.8, heavy: 0.3, shoot: 2.6), bounce: 0.6, sig: _A.shoot);
  static const _kontraci = _Style('KONTRACI', _BotPlan(aggro: 0.9, guard: 1.1, evade: 1.6, range: 1.3, circle: 1.2, heavy: 0.35, shoot: 0.4), guard: _Guard.low, sig: _A.cross);
  static const _supleksci = _Style('SUPLEKSÇİ', _BotPlan(aggro: 1.1, heavy: 0.3, range: 1.0, shoot: 0.7), bounce: 0.4, sig: _A.suplex);
  static const _dalisci = _Style('DALIŞÇI', _BotPlan(aggro: 1.1, heavy: 0.26, range: 1.2, circle: 1.2, shoot: 2.4), bounce: 1.1, sig: _A.shoot);
  static const _yagli = _Style('PEHLİVAN', _BotPlan(aggro: 1.0, heavy: 0.4, range: 1.0, circle: 0.6, shoot: 1.2), bounce: 0.3, sig: _A.lift);
  static const _omuzcu = _Style('OMUZ ATIŞI USTASI', _BotPlan(aggro: 1.2, circle: 1.2, range: 1.0), bounce: 0.8, sig: _A.shoulder);
  static const _kalcaci = _Style('KALÇA ATIŞI USTASI', _BotPlan(aggro: 1.0, circle: 0.8, range: 1.0, high: 0.6), bounce: 0.4, sig: _A.hip);
  static const _donerci = _Style('DÖNER TEKME USTASI', _BotPlan(aggro: 1.05, evade: 1.3, range: 1.35, circle: 1.2, heavy: 0.4), bounce: 1.8, sig: _A.spin);
  static const _kafaci = _Style('KAFA TEKMESİ USTASI', _BotPlan(aggro: 1.1, evade: 1.2, range: 1.35, circle: 1.1, heavy: 0.25, high: 0.45), bounce: 1.7, sig: _A.high);
  static const _eskrimci = _Style('ATAK USTASI', _BotPlan(aggro: 1.0, guard: 1.1, evade: 1.2, range: 2.0, circle: 0, heavy: 0.25), bounce: 1.3, sig: _A.lunge);
  static const _ripostcu = _Style('KARŞI ATAK USTASI', _BotPlan(aggro: 0.85, guard: 1.6, evade: 1.4, range: 2.3, circle: 0, heavy: 0.15), bounce: 1.1, sig: _A.cut);

  _Style _left() => _Style(name, plan, guard: guard, lefty: true, bounce: bounce, sig: sig);

  static final _known = <String, _Style>{
    for (final n in ['Muhammad Ali', 'Sugar Ray Leonard', 'Sugar Ray Robinson', 'Roy Jones Jr.', 'Larry Holmes', 'Willie Pep', 'Naseem Hamed', 'Tyson Fury', 'Katie Taylor']) n: _kelebek,
    for (final n in ['Mike Tyson', 'Joe Frazier', 'Rocky Marciano', 'Jack Dempsey', 'Henry Armstrong', 'Roberto Durán', 'Justin Gaethje', 'Alexander Volkanovski', 'Buse Naz Çakıroğlu']) n: _baski,
    for (final n in ['Floyd Mayweather Jr.', 'Bernard Hopkins', 'Archie Moore', 'Jack Johnson']) n: _savunma,
    for (final n in ['Pernell Whitaker', 'Terence Crawford', 'Marvin Hagler']) n: _savunma._left(),
    for (final n in ['George Foreman', 'Deontay Wilder', 'Wladimir Klitschko', 'Vitali Klitschko', 'Lennox Lewis', 'Anthony Joshua', 'Thomas Hearns', 'Joe Louis', 'Sinan Şamil Sam', 'Francis Ngannou', 'Chuck Liddell', 'Tom Aspinall', 'Fedor Emelianenko']) n: _agir,
    for (final n in ['Evander Holyfield', 'Oscar De La Hoya', 'Claressa Shields', 'Busenaz Sürmeneli', 'Max Holloway', 'Zhang Weili', 'Stipe Miocic']) n: _seri,
    for (final n in ['Manny Pacquiao', 'Vasyl Lomachenko', 'Oleksandr Usyk', 'Dustin Poirier', 'Nate Diaz']) n: _seri._left(),
    for (final n in ['Canelo Álvarez', 'Julio César Chávez', 'Gennady Golovkin', 'Ricky Hatton', 'Naoya Inoue', 'Ilia Topuria']) n: _ciger,
    for (final n in ['Alex Pereira', 'José Aldo', 'Valentina Shevchenko', 'Joanna Jędrzejczyk', 'Jon Jones', 'Rose Namajunas', "Sean O'Malley", 'Jiří Procházka']) n: _tekmeci,
    for (final n in ['Mirko Cro Cop', 'Holly Holm']) n: _Style('TEKMECİ', _tekmeci.plan, guard: _Guard.classic, lefty: true, sig: _A.high),
    for (final n in ['Khabib Nurmagomedov', 'Islam Makhachev', 'Georges St-Pierre', 'Kamaru Usman', 'Daniel Cormier', 'Demetrious Johnson', 'Charles Oliveira', 'Henry Cejudo', 'Cain Velasquez', 'Brock Lesnar', 'Randy Couture', 'B.J. Penn', 'Khamzat Chimaev', 'Royce Gracie', 'Merab Dvalishvili', 'Ronda Rousey', 'Tony Ferguson']) n: _gurescimma,
    for (final n in ['Conor McGregor', 'Anderson Silva', 'Leon Edwards']) n: _kontraci._left(),
    for (final n in ['Israel Adesanya', 'Amanda Nunes']) n: _kontraci,
    for (final n in ['Aleksandr Karelin', 'Rıza Kayaalp', 'Hamza Yerlikaya', 'Mijaín López', 'Metehan Başar', 'Selçuk Çebi', 'Bruce Baumgartner', 'Mithat Bayrak', 'Tevfik Kış', 'Müzahir Sille', 'İsmet Atlı']) n: _supleksci,
    for (final n in ['Yaşar Doğu', 'Recep Kara', 'Kurtdereli Mehmet Pehlivan', 'Koca Yusuf', 'Hamit Kaplan', 'Ahmet Kireççi', 'Ahmet Ayık', 'Yaşar Erkan', 'Gazanfer Bilge']) n: _yagli,
    for (final n in ['Tadahiro Nomura', 'Shohei Ono', 'Ryoko Tani', 'Hifumi Abe', 'Jigoro Kano', 'Hidehiko Yoshida', 'Naohisa Takato']) n: _omuzcu,
    for (final n in ['Teddy Riner', 'Yasuhiro Yamashita', 'Uta Abe', 'Kosei Inoue', 'David Douillet', 'Hitoshi Saito', 'Anton Geesink']) n: _kalcaci,
    for (final n in ['Hadi Saei', 'Steven López', 'Bahri Tanrıkulu', 'Ahmad Abughaush', 'Maksim Khramtsov']) n: _donerci,
    for (final n in ['Servet Tazegül', 'Jade Jones', 'Nur Tatar', 'Moon Dae-sung', 'Lee Dae-hoon', 'Wu Jingyu']) n: _kafaci,
  };

  static _Style of(Item? it, Discipline d) {
    final n = it?.name ?? '';
    final k = _known[n];
    // Bir isim başka branşın ringinde de çıkabilir: imzası o branşta yoksa genel tarz.
    if (k != null && _fits(k.sig, d)) return k;
    var h = 7;
    for (final c in n.codeUnits) {
      h = (h * 31 + c) & 0xFFFFFF;
    }
    final pool = switch (d) {
      Discipline.boxing => const [_kelebek, _baski, _savunma, _agir, _seri, _ciger],
      Discipline.mma => const [_tekmeci, _gurescimma, _kontraci, _agir, _baski],
      Discipline.wrestling => const [_supleksci, _dalisci, _dalisci, _yagli],
      Discipline.judo => const [_omuzcu, _kalcaci],
      Discipline.taekwondo => const [_donerci, _kafaci],
      Discipline.fencing => const [_eskrimci, _ripostcu],
    };
    final s = pool[h % pool.length];
    return h % 7 == 0 ? s._left() : s;
  }

  static bool _fits(_A? a, Discipline d) {
    if (a == null) return true;
    final hand = a.index <= _A.bodyHook.index, kick = a.index >= _A.low.index && a.index <= _A.axe.index;
    return switch (d) {
      Discipline.boxing => hand,
      Discipline.mma => hand || kick || a == _A.shoot,
      Discipline.wrestling => a == _A.shoot || a == _A.suplex || a == _A.lift,
      Discipline.judo => a == _A.shoulder || a == _A.hip,
      Discipline.taekwondo => kick,
      Discipline.fencing => a.index >= _A.lunge.index && a.index <= _A.fleche.index,
    };
  }
}

/// Dövüş botunun planı. [high]/[low]: kafaya ve aşağıya nişan payı.
class _BotPlan {
  const _BotPlan({this.aggro = 1, this.guard = 1, this.evade = 1, this.range = 1.05, this.circle = 1, this.heavy = 0.28, this.shoot = 1, this.high = 0.22, this.low = 0.22});
  final double aggro, guard, evade, range, circle, heavy, shoot, high, low;
}
