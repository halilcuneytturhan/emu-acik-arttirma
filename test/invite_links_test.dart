import 'package:emu_acik_artirma/online/invite_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uygulama bağlantısından kod', () {
    expect(InviteLinks.codeFrom(Uri.parse('emuacikartirma://katil/CZS6W')), 'CZS6W');
    expect(InviteLinks.codeFrom(Uri.parse('emuacikartirma://katil/czs6w')), 'CZS6W');
  });
  test('web bağlantısından kod', () {
    expect(InviteLinks.codeFrom(Uri.parse(InviteLinks.webLinkFor('AB2CD'))), 'AB2CD');
  });
  test('geçersiz kodlar reddedilir', () {
    expect(InviteLinks.codeFrom(Uri.parse('emuacikartirma://katil/AB0CD')), isNull);
    expect(InviteLinks.codeFrom(Uri.parse('emuacikartirma://katil/ABC')), isNull);
    expect(InviteLinks.codeFrom(Uri.parse('https://example.com/?kod=AB2CD')), isNull);
  });
}
