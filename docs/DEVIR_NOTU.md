# Devir notu: EMU Pro aboneliği (2026-12-08)

Yeni bir hesapta/oturumda buradan devam et. Kurulumun ayrıntısı: `docs/ABONELIK_KURULUM.md`.

## Durum özeti
- Kod: `main`, son commit **9956eb6** (Pro ekranı yeniden düzenlendi: planlar ve fiyatlar ilk ekranda).
- Supabase projesi: `nhbaodkiztfgclwmetsu`, şema `emu_aa`.
- Google Play hesabı yok, şimdilik yalnız App Store.

## Yapılanlar
### Uygulama
- `lib/core/store.dart`: satın alma ve geri yükleme sonrası sunucuda doğrulama (`verify-purchase`), makbuz saklama, günde bir yeniden kontrol. Sunucuya ulaşılamazsa 24 saatlik geçici Pro verilir. Geri yükle sonuç mesajları var.
- `lib/core/wallet.dart`: Pro artık bitiş tarihi (`proUntil`) ile tutuluyor.
- `lib/screens/pro_screen.dart`: üstte "Planını seç" ve avantaj cümlesi, ardından Haftalık/Aylık/Yıllık fiyatları (yalnız mağazadan gelir, gelmezse "—"), her planda yenileme süresi, yıllıkta indirim rozeti, altta avantajlar, ABONE OL ve otomatik yenileme açıklaması, Geri yükle / Koşullar / Gizlilik.
- Ret riski taşıyanlar kaldırıldı: "Reklam izle" satırı, "Reklamsız" avantajı, mağazada olmayan set satış düğmesi.
- Yasal metinler 1.1: abonelik koşulları ve AI paylaşımı eklendi. `docs/privacy.html` ve `docs/terms.html` siteye yayınlandı (halilcuneytturhan.github.io/emuacikartirma/).

### Sunucu (Supabase)
- Migration'lar SQL Editor'de çalıştırıldı:
  - `20261213000000_subscriptions.sql`: `emu_aa.subscriptions` tablosu.
  - `20261214000000_subscription_retention.sql`: abonelik kayıtları bitişten 1 yıl sonra silinir.
- `supabase/functions/verify-purchase` deploy edildi. Apple App Store Server API'yi çağırıyor; uygulama yayında değilken canlı ortam 401 verdiğinde sandbox'a düşüyor. Testler: `verify_core.test.ts` (Deno, 5 test).
- Sırlar Supabase'te girili: APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, APPLE_IAP_PRIVATE_KEY.
  - Anahtar RFBZNWG3DR, dosyası `Downloads\SubscriptionKey_RFBZNWG3DR.p8`.
  - GOOGLE_SERVICE_ACCOUNT_JSON yok.
- Deploy komutu: `npx -y supabase functions deploy verify-purchase --project-ref nhbaodkiztfgclwmetsu --use-api`.
  - CLI başka hesaba giriş yapmışsa önce `npx -y supabase login --no-browser` çalıştır.
  - CLI ile DB sorgusu yetkisi yok, SQL'ler Dashboard'daki SQL Editor'de çalıştırılır.

### App Store Connect
- Abonelik grubu **EMU Pro**: Yıllık (seviye 1), Aylık (2), Haftalık (3). Türkçe yerelleştirme, fiyatlar, inceleme görseli ve notları girili.
- Kimlikler: `emu_pro_weekly`, `emu_pro_monthly`, `emu_pro_yearly`.
- Paid Apps, banka ve vergi tamam.

## Sıradaki adım: Sandbox testi
1. Codemagic'te **main**'den build al ve build'in commit'inin **9956eb6** (ya da daha yeni) olduğunu kontrol et.
2. TestFlight'tan kur. TestFlight satın alımları otomatik sandbox'tır, ücret alınmaz. Normal Apple Kimliği yeterli, sandbox test hesabı gerekmez.
3. Pro ekranında kontrol et:
   - fiyatlar ₺ ile görünüyor mu,
   - üstte avantaj cümlesi var mı,
   - "Reklamsız" satırı yok mu,
   - Geri yükle bir mesaj veriyor mu.
4. Bir plan seç, **ABONE OL**, satın al. Beklenen sonuç: ekranda "Pro üyeliğin aktif" yazar, jeton sınırsız olur.
5. Supabase'te kontrol et: SQL Editor'de şunu çalıştır.

   ```sql
   select * from emu_aa.subscriptions order by updated_at desc;
   ```

   Satırda `active = true`, `environment = Sandbox` ve ileri bir `expires_at` olmalı. Sandbox'ta haftalık plan yaklaşık 3 dakikada, aylık yaklaşık 5 dakikada yenilenir.
6. Hata olursa: Dashboard > Edge Functions > verify-purchase > Logs. Olası yanıtlar:
   - `store_not_configured`: sırlar eksik.
   - `store_unreachable`: Apple'a ulaşılamadı, `detail` alanına bak.

## Gönderim günü yapılacaklar
- App Privacy: "Purchases" veri türünü ekle.
- Uygulama açıklamasına Kullanım Koşulları (EULA) ve Gizlilik bağlantıları.
- Sürüm sayfasında 3 aboneliği sürüme ekle ("In-App Purchases and Subscriptions").
- İnceleme notu ve abonelik akışının cihaz ekran kaydı.
- İnceleme görselini yeni Pro ekranıyla güncelle: `docs/magaza/pro_yeni.png`, 1290x2796.
- Riskler:
  - 4.3: benzer uygulama.
  - 5.2.2: 23 futbolcu fotoğrafı, telif ve izin.

## Bekleyenler
- Davet kodu özelliği: kullanıcı ayrıntılı tarifini yazacak.
- Google Play: hesap açılınca abonelik ürünleri ve GOOGLE_SERVICE_ACCOUNT_JSON.
- **Ücretsiz katman (karar verildi, 2026-12-09):** jeton sistemi kalır, günlük ücretsiz jeton 3 (`Wallet.dailyTokens`). Reklam 2 maçta bir, ödüllü reklam 1 jeton.

## Yerel çalışma notları
- Yerel Flutter eski. Analiz veya test için `pubspec.yaml` içindeki `sdk:` satırını geçici olarak `^3.13.0` yap; sonra geri al ve `git checkout pubspec.lock` çalıştır. Bu değişikliği asla commit etme.
- Aynı klasörde başka bir oturum fotoğraf commit'leri atıyor, yerel main ile origin ayrışabilir. Push gerekirse:
  - commit'i geçici bir worktree'de `origin/main` üstüne cherry-pick edip `HEAD:main` push et;
  - `assets/items/*.jpg`, `credits.json` ve `tool/openverse_*.json` dosyalarına dokunma.
