import 'dart:async';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../l10n/lang.dart';
import '../match/match_pause.dart' show HidePause;
import 'match_link.dart';
import 'online_verdict.dart';

/// Ağdan gidip gelebilen bire bir dövüş (karakter, hayvan, kahraman).
abstract interface class DuelSim {
  /// Dövüşün hâli, yöneten telefonun gözünden.
  Map<String, dynamic> snapshot();

  /// Gelen hâl: misafirde taraflar yer değiştirir, arena yarım tur döner.
  void apply(Map<String, dynamic> m);

  /// İki haber arasında görüntüyü akıtır.
  void glide(double dt);
  bool get over;
  (int, int) result();
}

double net2(num v) => (v * 100).round() / 100;
double netD(Object? v) => (v as num).toDouble();

/// Yeni çıkan kıvılcım, yazı ve seslerin sıra numaralı kısa geçmişi: bir haber
/// kaybolsa da sonraki haberle gider, misafir aynısını iki kez göstermez.
class DuelCues {
  int _n = 0, _seen = 0;
  double _now = 0;
  final _log = <(int, double, List<Object>)>[];

  void tick(double dt) {
    _now += dt;
    _log.removeWhere((x) => _now - x.$2 > .5);
  }

  void add(List<Object> cue) {
    _log.add((++_n, _now, cue));
    if (_log.length > 40) _log.removeAt(0);
  }

  List<Object> share() => [
    for (final (n, _, c) in _log) [n, ...c],
  ];

  /// Daha önce gösterilmeyenler.
  Iterable<List<dynamic>> fresh(Object? raw) sync* {
    for (final c in (raw as List? ?? const []).cast<List<dynamic>>()) {
      final n = (c.first as num).toInt();
      if (n <= _seen) continue;
      _seen = n;
      // Yönetim bu telefona geçerse numara kaldığı yerden sürsün.
      if (n > _n) _n = n;
      yield c.sublist(1);
    }
  }
}

/// Dövüş ekranının çevrimiçi yarısı. Dövüşü ev sahibi telefon yürütür, misafir
/// tuşlarını yollar. Bağlantı koparsa iki telefonda da maç durmaz: gidenin
/// yerine bilgisayar oynar, dönünce kaldığı yerden kendisi devam eder.
mixin DuelNet<W extends StatefulWidget> on State<W> {
  MatchLink? get link;
  DuelSim get duel;

  /// Misafirin yolladığı tuş durumu.
  Map<String, dynamic> pad();

  Timer? _net;
  bool _noShow = false;
  final _sent = <String, int>{}, _seen = <String, int>{};

  bool get guest => link != null && !link!.host;

  /// İki telefon buluşmadan dövüş başlamaz.
  bool get waiting => link != null && !link!.started;

  /// Rakip şu an kendi telefonundan oynuyor mu.
  bool get live => link != null && link!.started && !link!.peerLost;

  void openDuel() {
    final l = link;
    if (l == null) return;
    l.onChange = () {
      if (mounted) setState(() {});
    };
    if (!l.host) {
      l.onState = (m) {
        if (mounted && !duel.over) duel.apply(m);
      };
    }
    unawaited(l.open().catchError((_) {}));
    _net = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (l.waitedTooLong && !_noShow) return setState(() => _noShow = true);
      if (!l.started) return;
      l.host ? l.sendState(duel.snapshot()) : l.sendInput({...pad(), 'k': _sent});
    });
  }

  void closeDuel() {
    _net?.cancel();
    final l = link;
    if (l == null) return;
    l
      ..onState = null
      ..onChange = null;
    unawaited(l.close().catchError((_) {}));
  }

  /// Misafir: tuşa bir kez daha basıldı (sayaç gider, basış kaybolmaz).
  void tap(String k) => _sent[k] = (_sent[k] ?? 0) + 1;

  /// Ev sahibi: rakip bu tuşa son bakıştan beri bastı mı.
  bool tapped(String k) {
    final n = ((link!.input['k'] as Map?)?[k] as num?)?.toInt() ?? 0, was = _seen[k] ?? 0;
    _seen[k] = n;
    return n > was;
  }

  Offset get peerStick {
    final j = link!.input['j'];
    if (j is! List || j.length != 2) return Offset.zero;
    final o = Offset(netD(j[0]), netD(j[1]));
    return o.distance > 1 ? o / o.distance : o;
  }

  /// Beklerken, rakip koparken ve maç bitince üstte duranlar.
  List<Widget> duelLayers(bool finished) => [
    if (waiting && !_noShow)
      Positioned.fill(
        child: ColoredBox(
          color: const Color(0xDD101014),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFE15A))),
                const SizedBox(height: 16),
                Text(link!.connected ? Lf('Rakip bekleniyor… {n} sn', {'n': link!.waitLeft}) : L('Bağlanılıyor…'), style: _st(18)),
                const SizedBox(height: 6),
                Text(L('Aynı dövüşte karşılaşacaksınız'), style: _st(13, Colors.white70)),
              ],
            ),
          ),
        ),
      ),
    if (link != null && link!.started && !live && !duel.over)
      Align(
        alignment: const Alignment(0, -.64),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          color: const Color(0xDD14182A),
          child: Text(L('Rakip koptu, dönene kadar yerine bilgisayar oynuyor'), textAlign: TextAlign.center, style: _st(13, const Color(0xFFFFE15A))),
        ),
      ),
    if (link != null && (_noShow || finished))
      Positioned.fill(
        child: HidePause(
          child: OnlineVerdict(link: link!, mine: _noShow ? 1 : duel.result().$1, theirs: _noShow ? 0 : duel.result().$2, reason: _noShow ? 'noshow' : 'final'),
        ),
      ),
  ];

  static TextStyle _st(double s, [Color c = Colors.white]) => TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: s, fontWeight: FontWeight.w900, color: c);
}
