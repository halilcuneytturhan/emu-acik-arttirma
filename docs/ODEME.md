# Ödeme altyapısı (App Store / Google Play)

Uygulama resmi `in_app_purchase` paketini kullanır (`lib/core/store.dart`).
Ek bir hizmet ya da API anahtarı gerekmez; ürünleri iki mağazada tanımlaman yeterli.

## Ürün kimlikleri (iki mağazada da birebir aynı)

| Kimlik | Tür | Önerilen fiyat |
|---|---|---|
| `emu_pro_weekly` | Otomatik yenilenen abonelik | ₺29,99 / hafta |
| `emu_pro_monthly` | Otomatik yenilenen abonelik | ₺79,99 / ay |
| `emu_pro_yearly` | Otomatik yenilenen abonelik | ₺399,99 / yıl |
| `emu_pack_forest` | Tek seferlik (tüketilmeyen) | ₺24,99 |
| `emu_pack_space` | Tek seferlik (tüketilmeyen) | ₺39,99 |
| `emu_gems_50` | Tüketilebilir (50 elmas) | ₺29,99 |
| `emu_gems_150` | Tüketilebilir (150 elmas) | ₺79,99 |
| `emu_gems_400` | Tüketilebilir (400 elmas) | ₺149,99 |
| `emu_char_vak`, `emu_char_vrak`, `emu_char_kizil`, `emu_char_zibo`, `emu_char_bip`, `emu_char_roket` | Tek seferlik (tüketilmeyen), tek karakter | ₺4,99 |

Ekrandaki fiyatlar ve indirim yüzdeleri mağazadan otomatik gelir.

## App Store Connect
1. Anlaşmalar, Vergi ve Bankacılık: Ücretli Uygulamalar anlaşmasını imzala, banka/vergi bilgisini gir.
2. Uygulama → Abonelikler: "EMU Pro" adında bir abonelik grubu aç, üç aboneliği bu gruba ekle.
3. Uygulama → Uygulama İçi Satın Almalar: iki seti "Tüketilmeyen" olarak ekle.
4. Xcode → Runner → Signing & Capabilities → **In-App Purchase** yeteneğini ekle.
5. Test için Sandbox test kullanıcısı oluştur.

## Google Play Console
1. Ödeme profili oluştur.
2. Uygulamanın en az bir sürümünü (dahili test kanalı yeterli) yükle; ürün ekranı ancak ondan sonra açılır.
3. Para kazanma → Abonelikler: üç aboneliği ekle (her birine bir temel plan).
4. Para kazanma → Uygulama içi ürünler: iki seti ekle.
5. Lisans testi listesine kendi Google hesabını ekle.

## Bilinen sınırlar
- Satın alma doğrulaması cihazda yapılıyor. Pro ve setler telefonda saklanıyor;
  abonelik iptal edilip süresi dolsa bile uygulama bunu kendiliğinden fark etmez.
  Gerçek kullanıcıya açmadan önce sunucu tarafında makbuz doğrulaması
  (ya da RevenueCat gibi bir hizmet) eklenmesi önerilir.
- "Geri yükle" yeni telefonda ya da yeniden kurulumda satın alımları geri getirir.
