# EMU Pro aboneliğini açma (adım adım)

Kod hazır: satın alma → `verify-purchase` fonksiyonu mağazaya sorar → Pro, mağazanın
verdiği bitiş tarihine kadar açık kalır, iptal edilince kapanır. Aşağıdakiler panellerde yapılır.

Ürün kimlikleri iki mağazada da **aynen** şunlar olmalı:
`emu_pro_weekly`, `emu_pro_monthly`, `emu_pro_yearly` (+ tek seferlik `emu_pack_forest`, `emu_pack_space`).

## A. Supabase (bir kez)
1. SQL Editor → `supabase/migrations/20261213000000_subscriptions.sql` dosyasının tamamını çalıştır.
2. Terminalde: `npx supabase login` (doğru hesapla), sonra
   `npx supabase functions deploy verify-purchase --project-ref nhbaodkiztfgclwmetsu`

## B. App Store Connect (iOS)
1. **Sözleşme:** Business → *Paid Apps* sözleşmesi, banka ve vergi bilgileri "Active" olmalı (yoksa ürünler cihazda hiç görünmez).
2. Uygulama → **Monetization → Subscriptions** → *Create* abonelik grubu: `EMU Pro`.
3. Grubun içinde 3 abonelik: Reference Name serbest, **Product ID** yukarıdaki kimlikler; süre 1 hafta / 1 ay / 1 yıl.
4. Her birine fiyat (Türkiye ve diğer ülkeler otomatik), en az bir dil için görünen ad + açıklama, inceleme için ekran görüntüsü (Pro ekranının görüntüsü yeterli).
5. Grubun *Localization* kısmına grup adı (Türkçe) ekle.
6. **Users and Access → Integrations → In-App Purchase** → *Generate In-App Purchase Key*. `.p8` dosyasını indir (bir kez inebilir), **Key ID**'yi ve sayfadaki **Issuer ID**'yi not al.
7. Supabase → Edge Functions → Secrets:
   - `APPLE_IAP_KEY_ID` = Key ID
   - `APPLE_IAP_ISSUER_ID` = Issuer ID
   - `APPLE_IAP_PRIVATE_KEY` = .p8 dosyasının tüm metni (`-----BEGIN PRIVATE KEY-----` dahil)
8. Test: Users and Access → **Sandbox → Test Accounts** ile sandbox hesabı aç; TestFlight build'inde satın al (sandbox'ta haftalık abonelik ~3 dakikada yenilenir).
9. İlk abonelikler **yeni bir sürümle birlikte** incelemeye gönderilir: sürüm sayfasında "In-App Purchases and Subscriptions" bölümünden üçünü seç.

## C. Google Play Console (Android)
1. **Ödeme profili** (Setup → Payments profile) açık olmalı.
2. Abonelik ürünleri için uygulamanın `BILLING` izinli bir build'inin (in_app_purchase bunu ekliyor) en az bir test kanalına (Internal testing) yüklenmiş olması gerekir. AAB'yi internal testing'e yükle.
3. **Monetize → Products → Subscriptions** → *Create subscription*: Product ID yukarıdaki kimlikler. Her birine bir **base plan** ekle (Auto-renewing, 1 hafta / 1 ay / 1 yıl), fiyat ver, *Activate*.
4. **Hizmet hesabı:** Google Cloud Console (Play Console'a bağlı proje) → IAM → Service Accounts → yeni hesap → *Keys → Add key → JSON* indir. Projede **Google Play Android Developer API**'yi etkinleştir.
5. Play Console → **Users and permissions** → *Invite new user* → hizmet hesabının e-postası → uygulama izinlerinde "View financial data" ve "Manage orders and subscriptions" ver.
6. Supabase Secrets: `GOOGLE_SERVICE_ACCOUNT_JSON` = indirilen JSON dosyasının tamamı.
   (İzinlerin etkinleşmesi birkaç saat sürebilir; o arada 401/403 normal.)
7. Test: Setup → **License testing** → kendi Gmail'ini ekle; internal testing linkinden kurup satın al (test kartı, ücret alınmaz).

## Kontrol
- Satın aldıktan sonra Supabase → Table editor → `emu_aa.subscriptions` satırı görünmeli.
- Fonksiyon logları: Edge Functions → verify-purchase → Logs (`store_not_configured` = sır eksik).
- Sunucuya ulaşılamazsa uygulama 24 saatlik geçici Pro verir, sonra yeniden doğrular.
