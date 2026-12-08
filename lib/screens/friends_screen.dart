import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../social/friends.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

Future<void> showFriends(BuildContext context, {String? roomCode}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FriendsScreen(roomCode: roomCode)));

/// Arkadaşlar: ekle, WhatsApp'tan ya da numaradan (SMS) davet et.
/// [roomCode] verilirse davet o odaya çağırır.
class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key, this.roomCode});
  final String? roomCode;

  String get _text => Friends.inviteText(roomCode: roomCode);

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmuColors.panel,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Arkadaş ekle', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              TextField(
                controller: name,
                autofocus: true,
                maxLength: 24,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Adı',
                  counterText: '',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: 'Telefon (ör. 0532 123 45 67)',
                  prefixIcon: Icon(Icons.phone_rounded),
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final e = Friends.instance.add(name.text, phone.text);
                  if (e != null) return set(() => err = e);
                  Navigator.pop(ctx);
                },
                child: const Text('Ekle'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _invite(BuildContext context, Friend f) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: EmuColors.panel,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${f.name} adlı arkadaşını davet et',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            if (roomCode != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Oda kodu: $roomCode',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w800),
                ),
              ),
            const SizedBox(height: 14),
            _InviteButton(
              icon: Icons.chat_rounded,
              color: const Color(0xFF25D366),
              label: 'WhatsApp\'tan davet et',
              onTap: () async {
                Navigator.pop(ctx);
                if (!await Friends.inviteWhatsApp(_text, phone: f.phone) && context.mounted) {
                  _snack(context, 'WhatsApp açılamadı.');
                }
              },
            ),
            if (f.phone.isNotEmpty)
              _InviteButton(
                icon: Icons.sms_rounded,
                color: const Color(0xFF4F8DF0),
                label: 'Numarasına SMS gönder',
                onTap: () async {
                  Navigator.pop(ctx);
                  if (!await Friends.inviteSms(_text, f.phone) && context.mounted) {
                    _snack(context, 'Mesajlar uygulaması açılamadı.');
                  }
                },
              ),
            _InviteButton(
              icon: Icons.ios_share_rounded,
              color: const Color(0xFF6E6B78),
              label: 'Başka uygulamayla paylaş',
              onTap: () {
                Navigator.pop(ctx);
                Friends.shareOther(_text);
              },
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Friends.instance,
    builder: (context, _) {
      final list = Friends.instance.all;
      final bottom = MediaQuery.paddingOf(context).bottom;
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          title: Text(
            roomCode == null ? 'ARKADAŞLAR' : 'ODAYA DAVET ET',
            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 18),
          ),
          centerTitle: true,
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + bottom),
          child: _GoldButton(
            icon: Icons.person_add_alt_1_rounded,
            label: 'Arkadaş ekle',
            onTap: () => _add(context),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
          children: [
            _InviteHero(
              roomCode: roomCode,
              onWhatsApp: () async {
                if (!await Friends.inviteWhatsApp(_text) && context.mounted) _snack(context, 'WhatsApp açılamadı.');
              },
              onShare: () => Friends.shareOther(_text),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 12),
              child: Text(
                list.isEmpty ? 'ARKADAŞ LİSTEN' : 'ARKADAŞ LİSTEN · ${list.length}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
              ),
            ),
            if (list.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFF16151C),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [EmuColors.gold.withValues(alpha: 0.3), EmuColors.gold.withValues(alpha: 0.06)],
                        ),
                      ),
                      child: const Icon(Icons.group_rounded, size: 32, color: EmuColors.gold),
                    ),
                    const SizedBox(height: 14),
                    const Text('Listen henüz boş', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    const Text(
                      'Arkadaşının adını ve numarasını bir kez kaydet,\nsonra tek dokunuşla maça çağır.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0x8CFFFFFF), height: 1.45, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            for (final f in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16151C),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFC98E1F)]),
                        ),
                        child: Text(
                          f.name.characters.first.toUpperCase(),
                          style: const TextStyle(color: Color(0xFF1A1206), fontWeight: FontWeight.w900, fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(f.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                            if (f.phone.isNotEmpty)
                              Text(
                                '+${f.phone}',
                                style: const TextStyle(color: Color(0x8CFFFFFF), fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                      ),
                      _SmallGold(label: 'Davet et', onTap: () => _invite(context, f)),
                      IconButton(
                        tooltip: 'Sil',
                        onPressed: () => Friends.instance.remove(f),
                        icon: const Icon(Icons.close_rounded, size: 20, color: Color(0x66FFFFFF)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Üstteki davet kartı: kısa başlık, WhatsApp ve paylaş düğmeleri yan yana.
class _InviteHero extends StatelessWidget {
  const _InviteHero({required this.roomCode, required this.onWhatsApp, required this.onShare});
  final String? roomCode;
  final VoidCallback onWhatsApp, onShare;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B2140), Color(0xFF16121F)],
      ),
      border: Border.all(color: const Color(0x337F6BFF)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0x337F6BFF), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.sports_esports_rounded, color: Color(0xFFB9AEFF)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roomCode == null ? 'Arkadaşlarını oyuna çağır' : 'Odana arkadaş çağır',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    roomCode == null ? 'Davet linki tek dokunuşla gider' : 'Oda kodu: $roomCode',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: roomCode == null ? const Color(0x99FFFFFF) : EmuColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _InviteButton(
                icon: Icons.chat_rounded,
                color: const Color(0xFF25D366),
                label: 'WhatsApp',
                onTap: onWhatsApp,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _InviteButton(
                icon: Icons.ios_share_rounded,
                color: const Color(0x26FFFFFF),
                label: 'Paylaş',
                onTap: onShare,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Ink(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE6B53A), Color(0xFFC98E1F)]),
        boxShadow: const [BoxShadow(color: Color(0x55E6B53A), blurRadius: 18, spreadRadius: -6, offset: Offset(0, 6))],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF1A1206)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF1A1206))),
          ],
        ),
      ),
    ),
  );
}

class _SmallGold extends StatelessWidget {
  const _SmallGold({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFC98E1F)]),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Color(0xFF1A1206))),
    ),
  );
}

class _InviteButton extends StatelessWidget {
  const _InviteButton({required this.icon, required this.color, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
