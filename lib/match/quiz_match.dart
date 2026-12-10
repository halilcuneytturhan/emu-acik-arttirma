import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../widgets/sprites.dart';
import '../widgets/common.dart' show TexturedSurface;
import '../modes/mode_scaffold.dart' show cardDecoration;
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import 'football_match.dart' show MatchTeam;
import 'landscape.dart';
import 'match_audio.dart';
import 'match_pause.dart';

/// Dövüşe uymayan kategoriler (yemek, gezi, ev, ekip kurma, diziler…):
/// "Bil bakalım" yarışması. Kartın fotoğrafı (yoksa ipucu) çıkar, dört
/// seçenekten doğrusunu ilk bilen puanı alır.
const _quizGroups = {
  'Yemekler',
  'Gezi ve Diğer',
  'Hayatta Kalma ve Ekip Kurma',
  'Araçlar ve Yaşam',
  'Dizi, Film ve Oyun Karakterleri',
};

bool isQuizCategory(Category c) => _quizGroups.contains(c.group);

Future<(int, int)?> showQuizMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => PausableMatch(link: link, child: QuizMatchScreen(category: category, me: me, rival: rival, tournament: tournament, link: link))),
);

String _question(Category c, bool photo) => switch (c.group) {
  'Gezi ve Diğer' when photo => 'Burası neresi?',
  'Yemekler' => photo ? 'Bu lezzet ne?' : 'Hangi lezzet anlatılıyor?',
  'Dizi, Film ve Oyun Karakterleri' => 'Bu karakter kim?',
  _ => photo ? 'Bu hangisi?' : 'Hangisi anlatılıyor?',
};

class _Q {
  _Q(this.answer, this.options);
  final Item answer;
  final List<Item> options;
}

class QuizMatchScreen extends StatefulWidget {
  const QuizMatchScreen({super.key, required this.category, required this.me, required this.rival, this.tournament, this.link});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı soruları aynı anda cevaplar. Soruları ve
  /// puanı host (küçük koltuk) yönetir; misafir yalnız cevabını yollar.
  final MatchLink? link;

  @override
  State<QuizMatchScreen> createState() => _QuizMatchScreenState();
}

class _QuizMatchScreenState extends State<QuizMatchScreen> {
  static const _rounds = 8;
  static const _seconds = 10.0;

  final _rng = Random();
  final _audio = MatchAudio();
  late List<_Q> _qs = _guest ? const [] : _build();
  int _i = 0;
  int _myPts = 0, _rivalPts = 0, _myOk = 0, _rivalOk = 0;
  double _left = _seconds;
  Item? _myPick, _rivalPick;
  double? _rivalAt; // rakibin cevap vereceği kalan süre
  bool _reveal = false, _done = false;
  Timer? _timer;

  double _power(MatchTeam t) =>
      t.items.whereType<Item>().fold(0.0, (a, x) => a + x.scores.values.fold(0, (p, v) => p + v));

  List<_Q> _build() {
    final all = [...widget.category.items]..shuffle(_rng);
    final mine = widget.me.items.whereType<Item>().toList()..shuffle(_rng);
    final theirs = widget.rival.items.whereType<Item>().toList()..shuffle(_rng);
    // Önce iki takımın kartları sırayla sorulur; yetmezse kategoriden.
    final order = <Item>[];
    for (var k = 0; k < max(mine.length, theirs.length); k++) {
      if (k < mine.length) order.add(mine[k]);
      if (k < theirs.length) order.add(theirs[k]);
    }
    for (final x in all) {
      if (!order.any((o) => o.id == x.id)) order.add(x);
    }
    return [
      for (final a in order.take(_rounds))
        _Q(a, ([a, ...(all.where((x) => x.id != a.id).toList()..shuffle(_rng)).take(3)])..shuffle(_rng)),
    ];
  }

  // ------------------------------------------------------------ çevrimiçi
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _online => _link != null;
  bool get _guest => _link != null && !_link!.host;

  /// Rakip uzun süre koptu: maç bu telefonda bota karşı sürer.
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  bool _begun = false;
  double? _myAt; // cevap verdiğim kalan süre
  Item? _peerPick; // host: misafirin bu turdaki cevabı
  double? _peerAt; // host: misafirin cevap verdiği kalan süre
  Timer? _net;

  Item? _byId(String? id) {
    if (id == null) return null;
    for (final x in widget.category.items) {
      if (x.id == id) return x;
    }
    return null;
  }

  void _openLink() {
    final l = widget.link!;
    l.onChange = () {
      if (!mounted) return;
      if (l.host && l.started && !_begun) {
        _begun = true;
        _audio.play('whistle');
        _start();
      }
      setState(() {});
    };
    l.onState = _guest ? _onHostState : null;
    unawaited(l.open());
    // Host durumu düzenli yollar; misafir cevabını kaybolmasın diye tekrarlar.
    _net = Timer.periodic(const Duration(milliseconds: 150), (_) {
      final l = _link;
      if (l != null && l.waitedTooLong) {
        // Rakip maça gelmedi: hükmen biter.
        _net?.cancel();
        setState(() => _cut = 'noshow');
        return;
      }
      if (l == null || !l.started) return;
      if (l.peerGone && !_done) {
        // Rakip koptu: maç o anki skorla biter, sonuç sunucuda tek olur.
        _net?.cancel();
        _timer?.cancel();
        setState(() => _cut = 'disconnect');
        return;
      }
      if (l.host) {
        _sendState();
      } else if (_myPick != null) {
        l.sendInput({'i': _i, 'pick': _myPick!.id});
      }
    });
  }

  void _sendState() => _link?.sendState({
    'qs': [
      for (final q in _qs) [q.answer.id, for (final o in q.options) o.id],
    ],
    'i': _i,
    'left': _left,
    'rev': _reveal,
    'done': _done,
    'hp': _reveal ? _myPick?.id : (_myPick != null ? '?' : null),
    'gp': _reveal ? _peerPick?.id : (_peerPick != null ? '?' : null),
    'hs': [_myOk, _myPts],
    'gs': [_rivalOk, _rivalPts],
  });

  /// Misafir: hostun durumunu kendi bakışına çevirir (host = rakip).
  void _onHostState(Map<String, dynamic> st) {
    if (!mounted || _offline) return;
    if (_qs.isEmpty) {
      final qs = <_Q>[];
      for (final row in (st['qs'] as List? ?? const [])) {
        final ids = (row as List).cast<String>();
        final a = _byId(ids.first);
        final opts = [for (final id in ids.skip(1)) _byId(id)].whereType<Item>().toList();
        if (a == null || opts.length != ids.length - 1) return;
        qs.add(_Q(a, opts));
      }
      if (qs.isEmpty) return;
      _qs = qs;
      _audio.play('whistle');
    }
    final i = (st['i'] as num).toInt();
    if (i != _i) {
      _i = i;
      _myPick = null;
    }
    final rev = st['rev'] == true;
    final hs = (st['hs'] as List).cast<num>(), gs = (st['gs'] as List).cast<num>();
    final wasRev = _reveal;
    setState(() {
      _begun = true;
      _left = (st['left'] as num).toDouble();
      _reveal = rev;
      _myOk = gs[0].toInt();
      _myPts = gs[1].toInt();
      _rivalOk = hs[0].toInt();
      _rivalPts = hs[1].toInt();
      _rivalPick = rev ? _byId(st['hp'] as String?) : null;
      if (rev) _myPick = _byId(st['gp'] as String?) ?? _myPick;
      if (st['done'] == true && !_done) {
        _done = true;
        _audio.play('whistle_end');
      }
    });
    if (rev && !wasRev) {
      final ok = _myPick != null && _myPick == _qs[_i].answer;
      _audio.play(ok ? 'applause' : 'groan', volume: 0.8);
      if (ok) HapticFeedback.mediumImpact();
    }
  }

  @override
  void initState() {
    super.initState();
    allowLandscape();
    _audio.start();
    if (widget.link != null) {
      _openLink();
    } else {
      _audio.play('whistle');
      _start();
    }
  }

  @override
  void dispose() {
    portraitOnly();
    _net?.cancel();
    widget.link?.close();
    _timer?.cancel();
    _audio.dispose();
    super.dispose();
  }

  void _start() {
    final mp = _power(widget.me), rp = _power(widget.rival);
    // Rakip güçlüyse daha hızlı ve isabetli; eşit güçte yaklaşık %60.
    final edge = rp / max(1.0, mp + rp);
    final ok = _rng.nextDouble() < 0.35 + 0.5 * edge;
    final q = _qs[_i];
    _myPick = null;
    _rivalPick = ok ? q.answer : (q.options.where((o) => o != q.answer).toList()..shuffle(_rng)).first;
    _rivalAt = _seconds - (2.5 + _rng.nextDouble() * 6.5);
    _peerPick = null;
    _peerAt = null;
    _myAt = null;
    _left = _seconds;
    _reveal = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    setState(() {});
  }

  void _tick() {
    if (_cut != null || PausableMatch.paused.value) return;
    if (_reveal) return;
    setState(() => _left = max(0, _left - 0.1));
    final l = _link;
    if (l != null && l.host && _peerPick == null) {
      final inp = l.input;
      if ((inp['i'] as num?)?.toInt() == _i) {
        _peerPick = _byId(inp['pick'] as String?);
        if (_peerPick != null) _peerAt = _left;
      }
    }
    // Çevrimiçide tur ikisi de cevaplayınca (ya da süre bitince) biter.
    if (_left <= 0 || (_online && _myPick != null && _peerPick != null)) _finishRound();
  }

  void _pick(Item o) {
    if (_reveal || _myPick != null || (_online && !_begun)) return;
    HapticFeedback.selectionClick();
    _myAt = _left;
    setState(() => _myPick = o);
    if (_guest) {
      _link!.sendInput({'i': _i, 'pick': o.id});
      return;
    }
    if (!_online) _finishRound();
  }

  void _finishRound() {
    if (_reveal) return;
    _timer?.cancel();
    final q = _qs[_i];
    final myOk = _myPick == q.answer;
    if (_online) {
      // Rakip gerçek oyuncu: cevabı ve süresi misafirden geldi.
      _rivalPick = _peerPick;
      _rivalAt = _peerAt;
    }
    final rivalAnswered = _online ? _rivalPick != null : _left <= (_rivalAt ?? 0);
    final rivalOk = rivalAnswered && _rivalPick == q.answer;
    if (!rivalAnswered) _rivalPick = null;
    if (myOk) {
      _myOk++;
      _myPts += 100 + ((_myAt ?? _left) * 10).round();
    }
    if (rivalOk) {
      _rivalOk++;
      _rivalPts += 100 + ((_rivalAt ?? 0) * 10).round();
    }
    _audio.play(myOk ? 'applause' : 'groan', volume: 0.8);
    if (myOk) HapticFeedback.mediumImpact();
    setState(() => _reveal = true);
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      if (_i + 1 >= _qs.length) {
        _audio.play('whistle_end');
        setState(() => _done = true);
      } else {
        _i++;
        _start();
      }
    });
  }

  Widget _waitView() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: EmuColors.gold)),
        const SizedBox(height: 16),
        Text(
          _link?.connected == false ? 'Bağlanılıyor…' : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
        ),
        const SizedBox(height: 6),
        const Text(
          'İkiniz aynı soruları aynı anda cevaplayacaksınız',
          style: TextStyle(fontSize: 13, color: Color(0xAAFFFFFF)),
        ),
      ],
    ),
  );

  /// Sonuç: doğru sayısı; eşitse puanı yüksek olan bir fazla alır.
  (int, int) get _result {
    var a = _myOk, b = _rivalOk;
    if (a == b && _myPts != _rivalPts) _myPts > _rivalPts ? a++ : b++;
    return (a, b);
  }

  @override
  Widget build(BuildContext context) {
    final land = isLand(context);
    return Scaffold(
      backgroundColor: const Color(0xFF120E16),
      // Kategorinin kendi dokulu zemini (ana ekrandaki gibi), düz koyu renk değil.
      body: Stack(
        children: [
          Positioned.fill(child: TexturedSurface(
        theme: GroupTheme.forGroup(widget.category.group),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                _scoreBar(),
                const SizedBox(height: 8),
                Expanded(
                  child: _qs.isEmpty || (_online && !_begun)
                      ? _waitView()
                      : (_done ? _end() : (land ? _landBody() : _portraitBody())),
                ),
              ],
            ),
          ),
        ),
      )),
          if (widget.link != null && (_cut != null || _done))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = _result;
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  Widget _scoreBar() {
    Widget side(MatchTeam t, int pts, int ok, bool right) => Expanded(
      child: Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: t.color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.2))),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('$pts puan · $ok doğru', style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: cardDecoration(radius: 16),
      child: Row(
        children: [
          side(widget.me, _myPts, _myOk, false),
          const SizedBox(width: 10),
          Column(
            children: [
              Text(
                _done ? 'BİTTİ' : '${_i + 1}/${_qs.length}',
                style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, fontSize: 16),
              ),
              if (widget.tournament != null)
                Text(widget.tournament!, style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 10)),
            ],
          ),
          const SizedBox(width: 10),
          side(widget.rival, _rivalPts, _rivalOk, true),
        ],
      ),
    );
  }

  Widget _prompt() {
    final q = _qs[_i];
    final asset = q.answer.image?.asset;
    return Column(
      children: [
        Text(
          _question(widget.category, asset != null),
          style: const TextStyle(fontFamily: pixelFont, fontSize: 20, ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: _left / _seconds,
            minHeight: 6,
            backgroundColor: const Color(0x22FFFFFF),
            color: _left > 3 ? EmuColors.gold : const Color(0xFFE5484D),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          // Açık artırma kartlarındaki gibi altın çerçeve.
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: EmuColors.gold, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: asset != null
                ? Image.asset(asset, fit: BoxFit.cover, width: double.infinity)
                : Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    color: const Color(0xFF1E1924),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Sprite('mystery', size: 48, shadow: false),
                        const SizedBox(height: 10),
                        Text(
                          q.answer.hint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, height: 1.35, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
          ),
          ),
        ),
      ],
    );
  }

  Widget _options() {
    final q = _qs[_i];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final o in q.options)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _OptionButton(
              label: o.name,
              state: !_reveal
                  ? (_myPick == o ? _Opt.picked : _Opt.idle)
                  : o == q.answer
                  ? _Opt.right
                  : (_myPick == o ? _Opt.wrong : _Opt.idle),
              rival: _reveal && _rivalPick == o,
              rivalColor: widget.rival.color,
              onTap: () => _pick(o),
            ),
          ),
      ],
    );
  }

  Widget _portraitBody() => Column(
    children: [
      Expanded(child: _prompt()),
      _options(),
    ],
  );

  Widget _landBody() => Row(
    children: [
      Expanded(flex: 5, child: _prompt()),
      const SizedBox(width: 14),
      Expanded(flex: 4, child: Center(child: SingleChildScrollView(child: _options()))),
    ],
  );

  Widget _end() {
    final (a, b) = _result;
    final win = a > b;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Sprite(win ? 'trophy' : 'medal', size: 72, shadow: false),
          const SizedBox(height: 12),
          Text(
            win ? 'KAZANDIN!' : 'KAYBETTİN',
            style: TextStyle(fontFamily: pixelFont, fontSize: 23, color: win ? EmuColors.gold : Colors.white),
          ),
          const SizedBox(height: 6),
          Text('$_myOk – $_rivalOk doğru  ·  $_myPts – $_rivalPts puan', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_result),
            style: FilledButton.styleFrom(
              backgroundColor: EmuColors.gold,
              foregroundColor: const Color(0xFF15110A),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            ),
            child: const Text('DEVAM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
          ),
        ],
      ),
    );
  }
}

enum _Opt { idle, picked, right, wrong }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.state,
    required this.rival,
    required this.rivalColor,
    required this.onTap,
  });
  final String label;
  final _Opt state;
  final bool rival;
  final Color rivalColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Uygulamadaki kabarık düğmeler gibi: üstten alta geçiş + altta koyu kenar.
    final (top, bottom, edge) = switch (state) {
      _Opt.idle => (const Color(0x8C000000), const Color(0x8C000000), const Color(0x59000000)),
      _Opt.picked => (const Color(0xFF8A6A1E), const Color(0xFF5E4612), const Color(0xFF3A2B0A)),
      _Opt.right => (const Color(0xFF2E9A5C), const Color(0xFF1E6E40), const Color(0xFF0F4024)),
      _Opt.wrong => (const Color(0xFFC0424A), const Color(0xFF8E2A31), const Color(0xFF55161B)),
    };
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: edge,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontFamily: 'PixelifySans', fontSize: 18, height: 1.1, color: Colors.white)),
              ),
              if (state == _Opt.right) Sprite('check', size: 22, shadow: false),
              if (rival)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: rivalColor, borderRadius: BorderRadius.circular(8)),
                  child: const Text('RAKİP', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
