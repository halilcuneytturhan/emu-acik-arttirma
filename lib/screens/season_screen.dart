import 'package:flutter/material.dart';

import '../core/season.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';

Future<void> showSeason(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SeasonScreen()));

const _gold = Color(0xFFE6B53A);
const _violet = Color(0xFF8B5CF6);

/// Sezon kartı: üstte seviye ve XP, altta iki yollu ödül listesi.
class SeasonScreen extends StatefulWidget {
  const SeasonScreen({super.key});
  @override
  State<SeasonScreen> createState() => _SeasonScreenState();
}

class _SeasonScreenState extends State<SeasonScreen> {
  final _store = Store.instance;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void _claim(int lv, bool prem) {
    if (Season.claim(lv, prem)) {
      final r = prem ? Season.premium(lv) : Season.free(lv);
      _snack('${r.label} kazandın!');
      setState(() {});
    }
  }

  void _buyPass() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF15131C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('SEZON KARTI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, color: _gold, fontSize: 16)),
            const SizedBox(height: 8),
            const Text(
              '4 özel karakter, her seviyede ekstra elmas ve jeton. Seviyeye ulaştığın tüm ödüller hemen açılır.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, padding: const EdgeInsets.all(14)),
                onPressed: _store.busy
                    ? null
                    : () {
                        Navigator.pop(c);
                        if (_store.price(Store.seasonPassId) == null) {
                          _snack('Mağazaya şu an bağlanılamadı. Biraz sonra tekrar dene.');
                        } else {
                          _store.buy(Store.seasonPassId);
                        }
                      },
                child: Text('${_store.displayPrice(Store.seasonPassId)} ile al', style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14), side: const BorderSide(color: Color(0x557FD8FF))),
                onPressed: () {
                  Navigator.pop(c);
                  if (Season.buyWithGems()) {
                    _snack('Sezon Kartı açıldı!');
                    setState(() {});
                  } else {
                    _snack('Yeterli elmasın yok (${Wallet.instance.gems}/${Season.gemPrice}).');
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Sprite('gem', size: 16, cells: 16, shadow: false),
                    const SizedBox(width: 6),
                    Text('${Season.gemPrice} elmasla al', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Wallet.instance, _store]),
    builder: (context, _) {
      final xp = Season.xp();
      final lv = Season.level();
      final inLv = lv >= Season.levels ? Season.xpPerLevel : xp % Season.xpPerLevel;
      final left = Season.timeLeft();
      final pass = Season.hasPass;
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: const Text('SEZON KARTI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, fontSize: 18)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(colors: [Color(0xFF2A1B4F), Color(0xFF5B2A86), Color(0xFFB0486F)]),
                boxShadow: const [BoxShadow(color: Color(0x558B5CF6), blurRadius: 26, offset: Offset(0, 10))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(Season.name(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white)),
                      const Spacer(),
                      const Icon(Icons.timer_outlined, size: 14, color: Colors.white70),
                      const SizedBox(width: 3),
                      Text('${left.inDays} gün kaldı', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$lv', style: const TextStyle(fontSize: 48, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 6),
                        child: Text('/ ${Season.levels} seviye', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: inLv / Season.xpPerLevel,
                      minHeight: 10,
                      backgroundColor: const Color(0x33FFFFFF),
                      valueColor: const AlwaysStoppedAnimation(_gold),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    lv >= Season.levels
                        ? 'Sezonu tamamladın!'
                        : '$inLv / ${Season.xpPerLevel} XP · Galibiyet +${Season.winXp}, her maç +${Season.playXp}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  if (!pass) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, padding: const EdgeInsets.all(13)),
                        onPressed: _buyPass,
                        icon: const Icon(Icons.workspace_premium),
                        label: const Text('Sezon Kartını aç', style: TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: Center(child: Text('ÜCRETSİZ', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: Colors.white54, fontSize: 12)))),
                SizedBox(width: 44),
                Expanded(child: Center(child: Text('SEZON KARTI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: _gold, fontSize: 12)))),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 1; i <= Season.levels; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: _RewardTile(reward: Season.free(i), lv: i, prem: false, onClaim: () => _claim(i, false))),
                    SizedBox(
                      width: 44,
                      child: Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i <= lv ? _violet : const Color(0xFF221F2C),
                            border: Border.all(color: i <= lv ? Colors.white : const Color(0x33FFFFFF)),
                          ),
                          child: Text('$i', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
                        ),
                      ),
                    ),
                    Expanded(child: _RewardTile(reward: Season.premium(i), lv: i, prem: true, onClaim: () => _claim(i, true))),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.reward, required this.lv, required this.prem, required this.onClaim});
  final SeasonReward reward;
  final int lv;
  final bool prem;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final claimed = Season.claimed(lv, prem);
    final can = Season.canClaim(lv, prem);
    final locked = prem && !Season.hasPass;
    final ch = reward.character == null ? null : characterById(reward.character!);
    return GestureDetector(
      onTap: can ? onClaim : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: ch != null ? 92 : 58,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: prem ? const Color(0xFF241C10) : const Color(0xFF16151C),
          border: Border.all(
            color: can ? _gold : (prem ? const Color(0x66E6B53A) : const Color(0x1FFFFFFF)),
            width: can ? 2 : 1,
          ),
          boxShadow: can ? const [BoxShadow(color: Color(0x66E6B53A), blurRadius: 14)] : null,
        ),
        child: Row(
          children: [
            if (ch != null)
              CharacterAvatar(ch, size: 52, aura: false)
            else
              Sprite(reward.gems > 0 ? 'gem' : 'bolt', size: 24, cells: 16, shadow: false),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                reward.label,
                maxLines: 2,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: claimed ? Colors.white38 : Colors.white,
                  decoration: claimed ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (claimed)
              const Icon(Icons.check_circle, size: 18, color: Color(0xFF4CC26A))
            else if (locked)
              const Icon(Icons.lock, size: 16, color: Color(0x99E6B53A))
            else if (can)
              const Icon(Icons.card_giftcard, size: 18, color: _gold),
          ],
        ),
      ),
    );
  }
}
