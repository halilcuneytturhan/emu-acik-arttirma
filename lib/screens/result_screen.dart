import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/history.dart';
import '../game/evaluator.dart';
import '../game/local_session.dart';
import '../game/session.dart';
import '../widgets/arena.dart';
import '../widgets/common.dart';
import '../widgets/result_card.dart';
import '../widgets/sprites.dart';
import '../online/backend.dart';
import '../online/online_session.dart';
import 'game_flow.dart';
import 'online_screens.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  AuctionSession get s => widget.session;
  int _view = 0;

  @override
  void initState() {
    super.initState();
    s.addListener(_on);
    if (s.verdict == null) s.requestJudge();
    _record();
  }

  void _on() {
    _record();
    if (mounted) setState(() {});
  }

  /// Sonuç belli olunca maç bir kez geçmişe yazılır (yalnızca bu telefonda).
  bool _recorded = false;
  void _record() {
    final v = s.verdict;
    if (_recorded || v == null) return;
    _recorded = true;
    final kind = !widget.isLocal ? 'online' : (s.seats.any((x) => x.isBot) ? 'bots' : 'local');
    MatchHistory.add(MatchRecord.from(s, v, kind: kind));
  }

  @override
  void dispose() {
    s.removeListener(_on);
    s.dispose();
    if (widget.isLocal && s.verdict != null) LocalSession.clearSaved();
    super.dispose();
  }

  bool _rematchBusy = false;

  /// Online rövanş: oda lobiye döner, aynı oyuncular yeniden hazır olur.
  Future<void> _rematch() async {
    final online = s as OnlineSession;
    final roomId = online.roomId!;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _rematchBusy = true);
    try {
      await Backend.instance.rpc('rematch', {'p_room': roomId});
      nav.pushReplacement(MaterialPageRoute(builder: (_) => LobbyScreen(catalog: online.catalog, roomId: roomId)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
      if (mounted) setState(() => _rematchBusy = false);
    }
  }

  void _home() => Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final v = s.verdict;
    final seats = s.seats;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(s.category.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: TexturedSurface(
        theme: GroupTheme.forGroup(s.category.group),
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              if (v == null) _pending() else _winner(v),
              const SizedBox(height: 16),
              if (v != null) ...[
                _scores(v),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => showResultCard(context, s, v),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('Sonucu paylaş'),
                ),
                const SizedBox(height: 16),
              ],
              SegmentedButton<int>(
                segments: [
                  for (var i = 0; i < seats.length; i++)
                    ButtonSegment(value: i, label: Text(seats[i].name, overflow: TextOverflow.ellipsis)),
                ],
                selected: {_view},
                showSelectedIcon: false,
                onSelectionChanged: (x) => setState(() => _view = x.first),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 250,
                child: ArenaView(category: s.category, items: s.picks(_view), color: seatColor(seats[_view])),
              ),
              if (v != null) ...[
                const SizedBox(height: 10),
                _teamNotes(v.teams.firstWhere((t) => t.team == _view, orElse: () => v.teams.first)),
              ],
              const SizedBox(height: 22),
              if (widget.isLocal)
                FilledButton(
                  onPressed: () {
                    final nav = Navigator.of(context);
                    final catalog = (s as LocalSession).catalog;
                    final category = s.category;
                    popToCategories(nav);
                    startWithCategory(nav.context, catalog, category);
                  },
                  child: const Text('Tekrar oyna'),
                )
              else if (s is OnlineSession && (s as OnlineSession).roomId != null)
                FilledButton.icon(
                  onPressed: _rematchBusy ? null : _rematch,
                  icon: const Icon(Icons.replay_rounded, size: 20),
                  label: const Text('Rövanş: aynı odada tekrar oyna'),
                ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => popToCategories(Navigator.of(context)), child: const Text('Kategori değiştir')),
              const SizedBox(height: 10),
              TextButton(onPressed: _home, child: const Text('Kuruluma dön')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pending() {
    final loading = s.judgeState == JudgeState.loading || s.judgeState == JudgeState.idle;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        if (loading) ...[
          const CircularProgressIndicator(color: EmuColors.gold),
          const SizedBox(height: 14),
          Text(AppConfig.aiJudge ? 'Yapay zekâ hakemi kadroları değerlendiriyor…' : 'Puanlar hesaplanıyor…',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ] else ...[
          const Sprite('cloud', size: 44, cells: 20),
          const SizedBox(height: 10),
          Text(s.judgeMessage ?? 'AI değerlendirmesi alınamadı.', textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: s.requestJudge, child: const Text('Tekrar dene')),
          if (s.canUseLocalEvaluation) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: s.useLocalEvaluation,
              child: const Text('Yerel kural değerlendirmesini göster'),
            ),
            const SizedBox(height: 6),
            const Text('Yerel değerlendirme yapay zekâ değildir; ilan edilen ölçütlerle cihazda hesaplanır.',
                textAlign: TextAlign.center, style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12)),
          ],
        ],
      ]),
    );
  }

  Widget _winner(Verdict v) {
    final seats = s.seats;
    final names = v.winners.map((i) => seats[i].name).join(' ve ');
    final ai = v.source == JudgeSource.ai;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ai ? 'YAPAY ZEKÂ DEĞERLENDİRMESİ' : (AppConfig.aiJudge ? 'YEREL KURAL DEĞERLENDİRMESİ' : 'SONUÇ'),
            style: const TextStyle(color: EmuColors.bordoSheen, fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
          v.isDraw
              ? 'Berabere: $names'
              : ai
                  ? 'Yapay zekâ değerlendirmesine göre kazanan: $names'
                  : 'Kazanan: $names',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.2),
        ),
        if (v.tieBrokenBy != null && !v.isDraw)
          Text('Eşitlik "${v.tieBrokenBy}" ölçütüyle bozuldu.', style: const TextStyle(color: EmuColors.bordoSheen, fontSize: 13)),
        if (v.tieBrokenBy != null && v.isDraw)
          Text('"${v.tieBrokenBy}" ölçütünde de eşitlik var.', style: const TextStyle(color: EmuColors.bordoSheen, fontSize: 13)),
        const SizedBox(height: 8),
        Text(v.summary, style: const TextStyle(height: 1.35)),
        const SizedBox(height: 6),
        const Text('Puanlar ilan edilen oyun ölçütlerine göre eğlence amaçlıdır.',
            style: TextStyle(color: EmuColors.bordoSheen, fontSize: 11.5)),
        if (!ai && AppConfig.aiJudge && s.canUseLocalEvaluation == false && s.judgeState != JudgeState.loading)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: s.requestJudge, child: const Text('AI değerlendirmesini dene')),
          ),
      ]),
    );
  }

  Widget _scores(Verdict v) {
    final seats = s.seats;
    final teams = [...v.teams]..sort((a, b) => b.total.compareTo(a.total));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        for (final t in teams)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              PlayerBadge(seat: seats[t.team], size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(seats[t.team].name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (t.total / 100).clamp(0, 1),
                      minHeight: 8,
                      backgroundColor: EmuColors.line,
                      color: seatColor(seats[t.team]),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Text(t.total.toStringAsFixed(1), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ]),
          ),
      ]),
    );
  }

  Widget _teamNotes(TeamScore t) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final cr in s.category.criteria)
              Chip(label: Text('${cr.label}: ${(t.criteria[cr.key] ?? 0).toStringAsFixed(1)}')),
          ]),
          const SizedBox(height: 8),
          if (t.strength.isNotEmpty) Text('Güçlü yön: ${t.strength}'),
          if (t.weakness.isNotEmpty) Text('Zayıf yön: ${t.weakness}', style: const TextStyle(color: EmuColors.grey)),
        ]),
      );
}
