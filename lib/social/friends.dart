import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/config.dart';
import '../creator/app_qr.dart';
import '../online/invite_links.dart';

/// Arkadaş: ad ve (isteğe bağlı) telefon numarası. Yalnızca bu telefonda saklanır.
class Friend {
  const Friend(this.name, this.phone);
  final String name;
  final String phone;

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};
  static Friend fromJson(Map<String, dynamic> j) => Friend('${j['name'] ?? ''}', '${j['phone'] ?? ''}');
}

class Friends extends ChangeNotifier {
  Friends._();
  static final instance = Friends._();

  static const _key = 'friends';

  List<Friend> get all {
    final raw = AppSettings.instance.prefs.getString(_key);
    if (raw == null) return const [];
    try {
      return [for (final e in jsonDecode(raw) as List) Friend.fromJson(Map<String, dynamic>.from(e as Map))];
    } catch (_) {
      return const [];
    }
  }

  void _write(List<Friend> l) {
    AppSettings.instance.prefs.setString(_key, jsonEncode([for (final f in l) f.toJson()]));
    notifyListeners();
  }

  /// Ekler; uygunsa null, değilse kullanıcıya gösterilecek mesaj döner.
  String? add(String name, String phone) {
    final n = name.trim();
    final p = normalizePhone(phone);
    if (n.isEmpty) return 'Arkadaşının adını yaz.';
    if (phone.trim().isNotEmpty && p == null) return 'Telefon numarası geçerli değil.';
    if (all.any((f) => f.name.toLowerCase() == n.toLowerCase())) return 'Bu adla bir arkadaşın zaten var.';
    _write([...all, Friend(n, p ?? '')]);
    return null;
  }

  void remove(Friend f) => _write(all.where((x) => x.name != f.name).toList());

  /// "0532 123 45 67", "+90 532...", "532..." → "905321234567". Geçersizse null.
  static String? normalizePhone(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (d.startsWith('+')) {
      d = d.substring(1);
    } else if (d.startsWith('00')) {
      d = d.substring(2);
    } else if (d.startsWith('0') && d.length == 11) {
      d = '90${d.substring(1)}';
    } else if (d.length == 10 && d.startsWith('5')) {
      d = '90$d';
    }
    if (!RegExp(r'^[0-9]{10,15}$').hasMatch(d)) return null;
    return d;
  }

  /// Davet metni: oda kodu varsa odaya, yoksa uygulamaya çağırır.
  static String inviteText({String? roomCode}) => roomCode != null
      ? InviteLinks.shareText(roomCode)
      : 'Emu Açık Artırma\'da benimle oyna! Kategoriyi seç, açık artırmada en iyi kadroyu kur.\n$kAppSiteUrl';

  /// WhatsApp ile davet (numara varsa doğrudan o kişiye).
  static Future<bool> inviteWhatsApp(String text, {String phone = ''}) {
    final uri = Uri.parse('https://wa.me/${phone.isEmpty ? '' : phone}?text=${Uri.encodeComponent(text)}');
    return launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  /// SMS ile davet (numaraya).
  static Future<bool> inviteSms(String text, String phone) {
    final uri = Uri(scheme: 'sms', path: '+$phone', queryParameters: {'body': text});
    return launchUrl(uri).catchError((_) => false);
  }

  static Future<void> shareOther(String text) =>
      SharePlus.instance.share(ShareParams(text: text, subject: 'Emu Açık Artırma daveti'));
}
