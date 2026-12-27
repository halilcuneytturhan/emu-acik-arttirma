import 'player_card_sheet.dart';
import 'pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ads.dart';
import '../core/cloud_save.dart';
import '../match/tv_score.dart';
import '../core/leaderboard.dart';
import '../core/missions.dart';
import '../core/notifs.dart';
import '../core/wallet.dart';
import '../online/backend.dart';
import '../screens/shop_screen.dart' show SpinningGem;
import 'ad_offer.dart';
import 'reward_burst.dart';
import 'sprites.dart';
import 'toast.dart';

const _panel = Color(0xFF1C1418);
const _gold = Color(0xFFE6B53A);

/// Bugünün 3 görevi: ilerleme çubuğu, ödülü hazırsa AL düğmesi.
class MissionsCard extends StatelessWidget {
  const MissionsCard({super.key});

  /// Ödül hazır: hak varsa reklamla 2 katı önerilir.
  Future<void> _claim(BuildContext context, Mission x) async {
    final m = Missions.instance;
    if (!Ads.instance.canOffer(AdSlot.mission)) return m.claim(x);
    final ok = await offerAd(
      context,
      title: L('GÖREV TAMAM!'),
      text: Lf('Kısa bir reklam izle, {0} yerine {1} elmas al.', {'0': x.gems, '1': x.gems * 2}),
      label: Lf('REKLAM İZLE, {0} ELMAS AL', {'0': x.gems * 2}),
      skip: Lf('Reklamsız {0} elmas al', {'0': x.gems}),
    );
    if (ok == null) return;
    if (!ok) return m.claim(x);
    final got = await Ads.instance.watchFor(AdSlot.mission, () => m.claim(x, doubled: true));
    if (!context.mounted) return;
    if (!got) return showNoAd(context);
    showRewardBurst(context, sprite: 'gem', text: '+${x.gems * 2}', title: L('ÖDÜL 2 KATI!'));
  }

  Future<void> _swap(BuildContext context, Mission x) async {
    final pro = Wallet.instance.pro;
    final ok = await offerAd(
      context,
      title: L('GÖREVİ DEĞİŞTİR'),
      text: Lf('"{0}" yerine başka bir görev gelir. Günde 1 kez.', {'0': x.text}),
      label: pro ? L('DEĞİŞTİR') : L('REKLAM İZLE, DEĞİŞTİR'),
    );
    if (ok != true) return;
    final got = await Ads.instance.watchFor(AdSlot.swap, () => Missions.instance.swap(x));
    if (!got && context.mounted) showNoAd(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Missions.instance,
    builder: (context, _) {
      final m = Missions.instance;
      final now = DateTime.now();
      final left = DateTime(now.year, now.month, now.day + 1).difference(now);
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x22FFFFFF)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Sprite('hourglass', size: 14, shadow: false),
                const SizedBox(width: 5),
                Text(Lf('Yenilenmesine {0} sa {1} dk', {'0': left.inHours, '1': left.inMinutes % 60}),
                    style: const TextStyle(fontSize: 11.5, color: Colors.white60, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            for (final x in m.today())
              _Row(
                // Tik yalnız biten görevde; öncesinde görevin kendi simgesi.
                sprite: m.progress(x) >= x.goal
                    ? 'check'
                    : switch (x.event) {
                        'win' => 'trophy',
                        'sport' => 'ball',
                        'online' => 'people',
                        'bots' => 'smile',
                        _ => 'bolt',
                      },
                title: x.text,
                value: m.progress(x),
                goal: x.goal,
                gems: x.gems,
                done: m.claimed(x),
                onClaim: m.canClaim(x) ? () => _claim(context, x) : null,
                onSwap: m.canSwap(x) && Ads.instance.canOffer(AdSlot.swap) ? () => _swap(context, x) : null,
              ),
          ],
        ),
      );
    },
  );
}

/// Başarımlar: kalıcı rozetler; tamamlananın ödülü bir kez alınır.
class AchievementsCard extends StatelessWidget {
  const AchievementsCard({super.key, this.all = false});

  /// false: profilde yalnızca en önemli 3 başarım (alınabilir/sıradaki).
  final bool all;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Missions.instance,
    builder: (context, _) {
      final list = [...Missions.achievements]
        ..sort((a, b) {
          int rank(Achievement x) => Missions.canClaimAch(x) ? 0 : (Missions.achClaimed(x) ? 2 : 1);
          return rank(a).compareTo(rank(b));
        });
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x22FFFFFF)),
        ),
        child: Column(
          children: [
            for (final a in (all ? list : list.take(3)))
              _Row(
                sprite: a.sprite,
                title: a.title,
                sub: a.text,
                value: a.progress().clamp(0, a.goal),
                goal: a.goal,
                gems: a.gems,
                done: Missions.achClaimed(a),
                onClaim: Missions.canClaimAch(a) ? () => Missions.instance.claimAch(a) : null,
              ),
            if (!all)
              PxTextButton(
                onPressed: () => showPixelSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: const Color(0xFF15110A),
                  builder: (_) => SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: const AchievementsCard(all: true),
                    ),
                  ),
                ),
                child: Text(
                  Lf('Tümünü gör ({0}/{1})', {'0': list.where(Missions.achClaimed).length, '1': list.length}),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.sprite,
    required this.title,
    required this.value,
    required this.goal,
    required this.gems,
    required this.done,
    this.sub,
    this.onClaim,
    this.onSwap,
  });
  final String sprite, title;
  final String? sub;
  final int value, goal, gems;
  final bool done;
  final VoidCallback? onClaim, onSwap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Opacity(
      opacity: done ? 0.5 : 1,
      child: Row(
        children: [
          Sprite(sprite, size: 26, shadow: false),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                if (sub != null)
                  Text(sub!, style: const TextStyle(fontSize: 11.5, color: Colors.white60, fontWeight: FontWeight.w600)),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: goal == 0 ? 1 : value / goal,
                    minHeight: 6,
                    backgroundColor: const Color(0x22FFFFFF),
                    valueColor: AlwaysStoppedAnimation(done || value >= goal ? const Color(0xFF34D399) : _gold),
                  ),
                ),
              ],
            ),
          ),
          if (onSwap != null)
            IconButton(
              tooltip: L('Görevi değiştir'),
              onPressed: onSwap,
              icon: const Icon(Icons.autorenew_rounded, size: 22, color: _gold),
            )
          else
            const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: done
                ? Center(child: Text(L('Alındı'), style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white60)))
                : FilledButton(
                    onPressed: onClaim,
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: const Color(0xFF15110A),
                      disabledBackgroundColor: const Color(0x22FFFFFF),
                      disabledForegroundColor: Colors.white70,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(84, 34),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SpinningGem(size: 14),
                        const SizedBox(width: 3),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(onClaim != null ? 'AL $gems' : '$value/$goal',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

/// Hesabım: bulut yedeği ve başka telefona taşıma.
class CloudCard extends StatefulWidget {
  const CloudCard({super.key});
  @override
  State<CloudCard> createState() => _CloudCardState();
}

class _CloudCardState extends State<CloudCard> {
  bool _busy = false;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } on BackendUnavailable {
      _snack(L('Sunucuya bağlanılamadı. İnternetini kontrol et.'));
    } catch (e) {
      _snack(Lf('İşlem yapılamadı: {0}', {'0': e.toString().split('\n').first}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCode() => _run(() async {
    final code = await CloudSave.instance.transferCode();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => PixelAlertDialog(
        title: Text(L('Taşıma kodun')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(code, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3, color: _gold)),
            const SizedBox(height: 10),
            Text(L('Yeni telefonda Profil > Hesabım > "Kodla geri yükle"ye bu kodu yaz. Kodu kimseyle paylaşma.')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Navigator.pop(c);
              _snack(L('Kod kopyalandı'));
            },
            child: Text(L('Kopyala')),
          ),
        ],
      ),
    );
  });

  Future<void> _restore() async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => PixelAlertDialog(
        title: Text(L('Kodla geri yükle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L('Bu telefondaki ilerleme, koddaki ilerlemeyle değiştirilir.')),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(hintText: L('ABCDE-12345')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(L('Vazgeç'))),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: Text(L('Geri yükle'))),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    await _run(() async {
      await CloudSave.instance.claim(code);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => PixelAlertDialog(
          title: Text(L('Geri yüklendi')),
          content: Text(L('İlerlemen bu telefona alındı. Görmek için uygulamayı kapatıp yeniden aç.')),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final last = CloudSave.instance.lastBackup;
    final on = Backend.instance.available;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Sprite('cloud', size: 26, shadow: false),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  !on
                      ? L('Bulut yedeği bu sürümde kapalı.')
                      : last == null
                          ? L('Henüz yedek alınmadı. Maç bitince otomatik yedeklenir.')
                          : 'Son yedek: ${last.day}.${last.month}.${last.year} ${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white70),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: on && !_busy ? _showCode : null,
                  child: Text(L('Taşıma kodu al')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: on && !_busy ? _restore : null,
                  child: Text(L('Kodla geri yükle')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L('Hatırlatma bildirimleri'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                    Text(L('Görevler, sezon sonu ve haftanın karakteri'),
                        style: TextStyle(fontSize: 11.5, color: Colors.white60)),
                  ],
                ),
              ),
              Switch(
                value: Notifs.enabled,
                activeThumbColor: _gold,
                onChanged: (v) async {
                  await Notifs.instance.setEnabled(v);
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Haftalık sıralama kartı: dokununca ilk 50 açılır.
class LeaderboardCard extends StatelessWidget {
  const LeaderboardCard({super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => showPixelSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF14101A),
      showDragHandle: true,
      builder: (_) => const LeaderSheet(),
    ),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFF3A2A08), Color(0xFF1C1408)]),
        border: Border.all(color: _gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Sprite('trophy', size: 34, shadow: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(L('HAFTALIK SIRALAMA'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4, color: _gold)),
                SizedBox(height: 2),
                Text(L('Çevrimiçi maçlar sayılır: galibiyet +3, maç +1. Pazartesi sıfırlanır.'),
                    style: TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: _gold),
        ],
      ),
    ),
  );
}

/// Haftalık sıralama penceresi: ne olduğu üstte yazar, liste kadar uzar.
class LeaderSheet extends StatefulWidget {
  const LeaderSheet({super.key, this.load = Leaderboard.top});

  /// Testlerde hazır liste verilir.
  final Future<(List<LeaderRow>, LeaderRow?)> Function() load;

  @override
  State<LeaderSheet> createState() => _LeaderSheetState();
}

class _LeaderSheetState extends State<LeaderSheet> {
  late final Future<(List<LeaderRow>, LeaderRow?)> _f = widget.load();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: Row(
            children: [
              const Sprite('trophy', size: 38, shadow: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L('HAFTALIK SIRALAMA'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: _gold)),
                    const SizedBox(height: 2),
                    Text(
                      L('Bu hafta çevrimiçi maçlarda en çok puan toplayanlar. Kazanan 3, kazanamayan 1 puan alır. Her pazartesi sıfırlanır.'),
                      style: const TextStyle(fontSize: 12.5, height: 1.3, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Flexible(child: _table()),
      ],
    ),
  );

  Widget _table() => FutureBuilder(
    future: _f,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
      }
      if (snap.hasError || snap.data!.$1.isEmpty) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Text(
            snap.hasError ? L('Sıralama yüklenemedi. İnternetini kontrol edip tekrar dene.') : L('Bu hafta henüz kimse oynamadı. İlk sen ol!'),
            textAlign: TextAlign.center,
          ),
        );
      }
      final (rows, me) = snap.data!;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TvTableRow(rank: '#', name: L('Oyuncu'), cells: [L('Maç'), L('Galibiyet'), L('Puan')], widths: _leaderCols, head: true),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              itemCount: rows.length,
              itemBuilder: (_, i) => _LeaderTile(rows[i]),
            ),
          ),
          if (me != null && !rows.any((r) => r.me))
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), child: _LeaderTile(me)),
        ],
      );
    },
  );
}

const _leaderCols = [36.0, 60.0, 42.0];

class _LeaderTile extends StatelessWidget {
  const _LeaderTile(this.r);
  final LeaderRow r;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: r.user == null && !r.me ? null : () => showPlayerCard(context, user: r.user, nickname: r.name, me: r.me),
    child: TvTableRow(
      rank: '${r.rank}',
      name: r.name,
      cells: ['${r.matches}', '${r.wins}', '${r.points}'],
      widths: _leaderCols,
      me: r.me,
      mark: r.rank == 1 ? Tv.mint : (r.rank <= 3 ? const Color(0xFF5FC8F0) : null),
    ),
  );
}
