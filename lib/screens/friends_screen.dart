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
      return Scaffold(
        backgroundColor: EmuColors.page,
        appBar: AppBar(
          backgroundColor: EmuColors.page,
          title: Text(
            roomCode == null ? 'ARKADAŞLAR' : 'ODAYA DAVET ET',
            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
          ),
          centerTitle: true,
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: EmuColors.gold,
          foregroundColor: const Color(0xFF17120A),
          onPressed: () => _add(context),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Arkadaş ekle', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            // Listede olmayan biri: WhatsApp'ta kişi seçerek davet.
            _InviteButton(
              icon: Icons.chat_rounded,
              color: const Color(0xFF25D366),
              label: 'WhatsApp\'tan herhangi birini davet et',
              onTap: () => Friends.inviteWhatsApp(_text),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'Henüz arkadaş eklemedin.\n"Arkadaş ekle" ile ad ve numarasını kaydet, tek dokunuşla davet et.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0x99FFFFFF), height: 1.4),
                ),
              ),
            for (final f in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: EmuColors.gold,
                        child: Text(
                          f.name.characters.first.toUpperCase(),
                          style: const TextStyle(color: Color(0xFF17120A), fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(f.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            if (f.phone.isNotEmpty)
                              Text('+${f.phone}', style: TextStyle(color: EmuColors.grey, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      FilledButton(onPressed: () => _invite(context, f), child: const Text('Davet et')),
                      IconButton(
                        tooltip: 'Sil',
                        onPressed: () => Friends.instance.remove(f),
                        icon: const Icon(Icons.close_rounded, color: Color(0x88FFFFFF)),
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
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
