import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam;
import 'landscape.dart';
import 'match_audio.dart';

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
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => QuizMatchScreen(category: category, me: me, rival: rival, tournament: tournament)),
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
  const QuizMatchScreen({super.key, required this.category, required this.me, required this.rival, this.tournament});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<QuizMatchScreen> createState() => _QuizMatchScreenState();
}

class _QuizMatchScreenState extends State<QuizMatchScreen> {
  static const _rounds = 8;
  static const _seconds = 10.0;

  final _rng = Random();
  final _audio = MatchAudio();
  late final List<_Q> _qs = _build();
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

  @override
  void initState() {
    super.initState();
    allowLandscape();
    _audio.start();
    _audio.play('whistle');
    _start();
  }

  @override
  void dispose() {
    portraitOnly();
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
    _left = _seconds;
    _reveal = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    setState(() {});
  }

  void _tick() {
    if (_reveal) return;
    setState(() => _left = max(0, _left - 0.1));
    if (_left <= 0) _finishRound();
  }

  void _pick(Item o) {
    if (_reveal || _myPick != null) return;
    HapticFeedback.selectionClick();
    _myPick = o;
    _finishRound();
  }

  void _finishRound() {
    if (_reveal) return;
    _timer?.cancel();
    final q = _qs[_i];
    final myOk = _myPick == q.answer;
    final rivalAnswered = _left <= (_rivalAt ?? 0);
    final rivalOk = rivalAnswered && _rivalPick == q.answer;
    if (!rivalAnswered) _rivalPick = null;
    if (myOk) {
      _myOk++;
      _myPts += 100 + (_left * 10).round();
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            children: [
              _scoreBar(),
              const SizedBox(height: 8),
              Expanded(child: _done ? _end() : (land ? _landBody() : _portraitBody())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scoreBar() {
    Widget side(MatchTeam t, int pts, int ok, bool right) => Expanded(
      child: Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            t.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.color, fontWeight: FontWeight.w900, fontSize: 14),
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
      decoration: BoxDecoration(
        color: const Color(0xFF1E1924),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: EmuColors.gold.withValues(alpha: 0.35)),
      ),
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
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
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
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: win ? EmuColors.gold : Colors.white),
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
    final (bg, border) = switch (state) {
      _Opt.idle => (const Color(0xFF221C29), const Color(0x33FFFFFF)),
      _Opt.picked => (const Color(0xFF3A2F18), EmuColors.gold),
      _Opt.right => (const Color(0xFF1C4A2C), const Color(0xFF3DD68C)),
      _Opt.wrong => (const Color(0xFF4A1C22), const Color(0xFFE5484D)),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: border, width: 1.6)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
