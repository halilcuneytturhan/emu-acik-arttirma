/// Uygulama içinde gösterilen bir yasal metin (Gizlilik, Kullanım Koşulları).
/// Bölüm gövdelerinde paragraflar boş satırla ayrılır; "• " ile başlayan
/// paragraflar madde işaretlidir.
class LegalDocument {
  const LegalDocument({
    required this.title,
    required this.version,
    required this.sections,
  });

  final String title;

  /// "Sürüm 1.0 · Yürürlük tarihi: …"
  final String version;

  final List<(String, String)> sections;
}
