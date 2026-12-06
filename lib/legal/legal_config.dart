/// Veri sorumlusu, iletişim ve yasal metin adresleri (diğer EMU uygulamalarıyla aynı).
abstract final class LegalConfig {
  /// KVKK veri sorumlusu (kişisel geliştirici hesabının sahibi).
  static const String controllerName = 'Emrullah Memduhoğlu';

  /// Kullanıcı desteği ve KVKK başvuruları.
  static const String contactEmail = 'm.oglu34@icloud.com';

  /// Barındırılan metinler (kaynak: docs/privacy.html, docs/terms.html;
  /// site reposu halilcuneytturhan/halilcuneytturhan.github.io).
  static const String privacyUrl = 'https://halilcuneytturhan.github.io/emuacikartirma/privacy.html';
  static const String termsUrl = 'https://halilcuneytturhan.github.io/emuacikartirma/terms.html';
}
