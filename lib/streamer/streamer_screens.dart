import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app/theme.dart';
import 'creator.dart';
import 'overlay.dart';
import 'stream_hub.dart';
import 'streamer.dart';

/// Yayıncı modu ayarları: ekran, kayıt, canlı izleyici ve yayıncı kodu.
class StreamerScreen extends StatefulWidget {
  const StreamerScreen({super.key});
  @override
  State<StreamerScreen> createState() => _StreamerScreenState();
}

class _StreamerScreenState extends State<StreamerScreen> {
  final _codeCtl = TextEditingController();
  final _redeemCtl = TextEditingController();
  String? _msg;
  bool _busy = false;
  int? _total;

  @override
  void dispose() {
    _codeCtl.dispose();
    _redeemCtl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() f) async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    String? m;
    try {
      m = await f();
    } catch (e) {
      m = _clean(e);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _msg = m;
      });
    }
  }

  String _clean(Object e) {
    final s = e.toString();
    final i = s.indexOf('message: ');
    if (i >= 0) return s.substring(i + 9).split(',').first;
    return 'İşlem yapılamadı. İnternet bağlantını kontrol et.';
  }

  Widget _section(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w900, color: EmuColors.gold)),
          const SizedBox(height: 8),
          ...children,
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Streamer.instance, StreamHub.instance]),
        builder: (context, _) {
          final st = Streamer.instance, hub = StreamHub.instance;
          final mine = CreatorCodes.myCode;
          return Scaffold(
            appBar: AppBar(title: const Text('Yayıncı modu')),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              _section('EKRAN', [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Yayıncı modu', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Kamera yeri, logo, kayıt düğmesi; oda kodları gizlenir.'),
                  value: st.enabled,
                  onChanged: (v) => st.enabled = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ön kamera baloncuğu'),
                  subtitle: const Text('Kapalıysa yalnızca "KAMERA" yeri ayrılır (OBS vb. için).'),
                  value: st.camera,
                  onChanged: st.enabled ? (v) => st.camera = v : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Logo ve QR'),
                  value: st.showQr,
                  onChanged: st.enabled ? (v) => st.showQr = v : null,
                ),
                Text('Kamera baloncuğunu parmağınla istediğin köşeye sürükleyebilirsin.',
                    style: TextStyle(fontSize: 12.5, color: EmuColors.grey)),
              ]),
              _section('KAYIT', [
                Text(
                    'Sağ üstteki KAYDET düğmesi oyunu, kamerayı ve sesini kaydeder. Heyecanlı anlar '
                    '(son saniye teklifleri, pahalı satışlar) zamanıyla işaretlenir; video '
                    '"Sen de oyna" kartıyla biter ve tek dokunuşla paylaşılır.',
                    style: TextStyle(fontSize: 13.5, color: EmuColors.grey, height: 1.35)),
              ]),
              _section('CANLI İZLEYİCİ', [
                if (!hub.hosting) ...[
                  Text('İzleyiciler kodla katılır, her ürünü kimin alacağını tahmin eder ve emoji atar. '
                      'Doğru bilen elmas kazanır (günde en fazla $kDailyPredictionGems).',
                      style: TextStyle(fontSize: 13.5, color: EmuColors.grey, height: 1.35)),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _busy || !st.enabled ? null : () => _run(hub.host),
                    child: Text(st.enabled ? 'İzleyici odası aç' : 'Önce yayıncı modunu aç'),
                  ),
                ] else ...[
                  Center(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: QrImageView(data: streamLink(hub.code!), size: 150, padding: EdgeInsets.zero),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text('İZLEME KODU: ${hub.code}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  ),
                  Center(child: Text('${hub.viewers} izleyici', style: TextStyle(color: EmuColors.grey))),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: hub.leave, child: const Text('İzleyici odasını kapat')),
                ],
              ]),
              _section('YAYINCI KODU', [
                if (mine == null) ...[
                  Text('Kendine bir kod al. Kodunu kullanan her izleyici ${CreatorCodes.viewerGems} elmas, '
                      'sen de her kullanım için ${CreatorCodes.creatorGemsPerUse} elmas kazanırsın.',
                      style: TextStyle(fontSize: 13.5, color: EmuColors.grey, height: 1.35)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _codeCtl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 12,
                    decoration: const InputDecoration(hintText: 'Örn. EMUCAN', counterText: ''),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                              final bad = CreatorCodes.validate(_codeCtl.text);
                              if (bad != null) return bad;
                              final c = await CreatorCodes.create(_codeCtl.text);
                              return 'Kodun hazır: $c';
                            }),
                    child: const Text('Kodumu al'),
                  ),
                ] else ...[
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(6)),
                      child: Text('YAYINCI',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: EmuColors.bordoDark)),
                    ),
                    const SizedBox(width: 10),
                    Text(mine, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
                    const Spacer(),
                    if (_total != null) Text('$_total kullanım', style: TextStyle(color: EmuColors.grey)),
                  ]),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                              final r = await CreatorCodes.claim();
                              if (r == null) return 'Kod bulunamadı.';
                              _total = r.total;
                              return r.fresh > 0
                                  ? '${r.fresh} yeni kullanım: +${r.fresh * CreatorCodes.creatorGemsPerUse} elmas!'
                                  : 'Yeni kullanım yok.';
                            }),
                    child: const Text('Ödüllerimi al'),
                  ),
                ],
                const Divider(height: 28),
                Text('Bir yayıncının kodunu kullan', style: TextStyle(fontWeight: FontWeight.w800, color: EmuColors.ink)),
                const SizedBox(height: 6),
                if (CreatorCodes.usedCode != null)
                  Text('Kullandığın kod: ${CreatorCodes.usedCode}', style: TextStyle(color: EmuColors.grey))
                else ...[
                  TextField(
                    controller: _redeemCtl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 12,
                    decoration: const InputDecoration(hintText: 'Yayıncı kodu', counterText: ''),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                              final bad = CreatorCodes.validate(_redeemCtl.text);
                              if (bad != null) return bad;
                              await CreatorCodes.redeem(_redeemCtl.text);
                              return '+${CreatorCodes.viewerGems} elmas kazandın!';
                            }),
                    child: Text('Kullan (+${CreatorCodes.viewerGems} elmas)'),
                  ),
                ],
              ]),
              if (_msg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(_msg!, textAlign: TextAlign.center, style: TextStyle(color: EmuColors.goldSheen)),
                ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WatchScreen())),
                child: const Text('Bir yayını izle (kodla)'),
              ),
            ]),
          );
        },
      );
}

/// İzleyici ekranı: yayının güncel ürünü, tahmin ve emoji.
class WatchScreen extends StatefulWidget {
  const WatchScreen({super.key, this.code});
  final String? code;
  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final _ctl = TextEditingController(text: widget.code ?? '');
  String? _err;

  @override
  void initState() {
    super.initState();
    if (widget.code != null) _join();
  }

  Future<void> _join() async {
    final e = await StreamHub.instance.watch(_ctl.text);
    if (mounted) setState(() => _err = e);
  }

  @override
  void dispose() {
    _ctl.dispose();
    if (!StreamHub.instance.hosting) StreamHub.instance.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: StreamHub.instance,
        builder: (context, _) {
          final hub = StreamHub.instance;
          final s = hub.state;
          return Scaffold(
            appBar: AppBar(title: const Text('Yayın izle')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              if (!hub.live || hub.hosting) ...[
                TextField(
                  controller: _ctl,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 5,
                  decoration: const InputDecoration(hintText: 'İzleme kodu', counterText: ''),
                ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _join, child: const Text('Yayına katıl')),
              ] else if (s == null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Yayıncı bekleniyor… (${hub.code})',
                      textAlign: TextAlign.center, style: TextStyle(color: EmuColors.grey)),
                )
              else ...[
                Text(s.category.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                const SizedBox(height: 6),
                Text(s.finished ? 'Maç bitti!' : 'Ürün ${s.lot + 1}/${s.total}: ${s.item}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                if (!s.finished) ...[
                  Text(hub.myPickLot == s.lot ? 'Tahminin alındı!' : 'Bu ürünü kim alacak?',
                      textAlign: TextAlign.center, style: TextStyle(color: EmuColors.grey)),
                  const SizedBox(height: 8),
                  for (var i = 0; i < s.seats.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EmuColors.players[s.seats[i].color % EmuColors.players.length],
                          foregroundColor: Colors.white,
                        ),
                        onPressed: hub.myPickLot == s.lot ? null : () => hub.predict(i),
                        child: Text(s.seats[i].name + (hub.myPickLot == s.lot && hub.myPick == i ? '  ✓' : '')),
                      ),
                    ),
                ],
                if (hub.lastCorrect != null)
                  Text(hub.lastCorrect! ? 'Doğru bildin! +1 elmas' : 'Bu sefer olmadı.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: hub.lastCorrect! ? const Color(0xFF4ADE80) : const Color(0xFFF87171))),
                const SizedBox(height: 16),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                  for (final e in kReactions)
                    GestureDetector(
                      onTap: () => hub.react(e),
                      child: Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: EmuColors.panel, shape: BoxShape.circle),
                        child: Text(e, style: const TextStyle(fontSize: 26)),
                      ),
                    ),
                ]),
              ],
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_err!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFF87171))),
                ),
            ]),
          );
        },
      );
}
