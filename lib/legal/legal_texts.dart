// Yasal metinler. docs/privacy.html ve docs/terms.html bu dosyadan
// tool/build_legal_html.py ile üretilir; metni burada değiştirin.

import 'legal_document.dart';

/// Metin sürümü. Metin değişince artar; kullanıcıdan yeniden onay istenir.
const legalTextsVersion = '1.0';

const LegalDocument privacyPolicy = LegalDocument(
  title: 'Emu Açık Artırma Gizlilik Politikası ve KVKK Aydınlatma Metni',
  version: 'Sürüm 1.0 · Yürürlük tarihi: 6 Aralık 2026',
  sections: [
    (
      'Giriş',
      'Bu metin, Emu Açık Artırma uygulamasını ("Uygulama") kullanırken hangi bilgilerin işlendiğini, nerede saklandığını, hangi amaçla ve hangi hukuki sebeple işlendiğini, kimlere aktarıldığını ve 6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamındaki haklarını açıklar. Veri sorumlusu, Uygulamanın geliştiricisi ve yayıncısı Emrullah Memduhoğlu\'dur.\n\nUygulamanın kullanılması veya bu metnin okunması tek başına açık rıza anlamına gelmez.',
    ),
    (
      'Hesap gerekmez; çevrimdışı modlarda bilgiler cihazında kalır',
      'Uygulamayı kullanmak için ad, e-posta veya telefon numarasıyla hesap açman gerekmez.\n\n• "Botlara karşı" ve "Aynı telefonda" modlarında yazdığın oyuncu adları, oyun ayarları (ses, titreşim), yarım kalan maç ve maç geçmişin yalnızca cihazında saklanır; hiçbir sunucuya gönderilmez.\n\n• Bu bilgiler Uygulamayı sildiğinde cihazından silinir. Cihazının işletim sistemi yedekleme hizmeti (iCloud, Google) bu bilgileri kendi ayarlarına göre senin bulut hesabına yedekleyebilir; bu yedeklere erişimimiz yoktur.',
    ),
    (
      'Online modda bize ulaşan bilgiler',
      'Yalnızca "Online" modu kullandığında aşağıdaki bilgiler sunucumuza ulaşır:\n\n• Anonim kullanıcı kimliği: Online modu ilk açtığında cihazına ad veya e-posta içermeyen rastgele bir kimlik atanır. Bu kimlik odaya katılmanı ve maçta sıranın sende olduğunu doğrulamak için kullanılır.\n\n• Takma ad: Odadaki diğer oyuncuların seni tanıması için yazdığın takma ad. Takma adında gerçek adını, iletişim bilgini veya başka kişisel bilgi kullanmaman önerilir. Küfür ve hakaret içeren takma adlar kabul edilmez.\n\n• Oyun hareketleri: Oda kodu, seçilen kategori, verdiğin teklifler, pas geçmeler ve maç sonucu.\n\n• Şikâyetler: Bir oyuncuyu şikâyet ettiğinde şikâyet sebebi, oda kodu, senin ve şikâyet edilen oyuncunun anonim kimliği ile şikâyet edilen takma adın o anki hâli kaydedilir. Bir oyuncuyu engellediğinde bu bilgi yalnızca cihazında tutulur; sunucuya gönderilmez.\n\n• Teknik bilgiler: Sunucuya yapılan her istekte IP adresin hizmet sağlayıcının sunucusuna ulaşır ve kısa süreli erişim kayıtlarında tutulabilir.\n\nHukuki sebep: Online oyun hizmetinin sunulması için sözleşmenin kurulması ve ifasıyla doğrudan ilgili ve gerekli olması (KVKK m. 5/2-c); teknik kayıtlar için sistem güvenliğine yönelik meşru menfaat (KVKK m. 5/2-f).',
    ),
    (
      'Kullanma amaçlarımız',
      '• Online odaları kurmak, oyuncuları eşleştirmek ve maçı herkes için aynı kurallarla yürütmek,\n\n• Hile ve kötüye kullanımı önlemek, hizmetin güvenliğini sağlamak,\n\n• Yasal yükümlülükleri yerine getirmek (KVKK m. 5/2-ç).\n\nUygulamada reklam, profilleme, pazarlama analizi veya kullanıcı izleme (tracking) aracı yoktur. Bilgilerini satmayız ve pazarlama amacıyla kullanmayız.',
    ),
    (
      'Hizmet sağlayıcılar ve yurt dışına aktarım',
      '• Supabase (veri işleyen): Online oda, maç ve anonim kullanıcı kimliği bilgilerini veri sorumlusunun talimatıyla barındırır. Sunucular Türkiye dışındadır.\n\n• GitHub Pages (altyapı sağlayıcısı): Bu metnin yayınlandığı web sayfasıdır; sayfayı ziyaret ettiğinde IP adresin GitHub sunucularına ulaşır.\n\nSunucuların Türkiye dışında bulunması nedeniyle online modda işlenen sınırlı veriler (anonim kimlik, takma ad, oyun hareketleri, IP adresi) KVKK\'nın 9. maddesine uygun olarak yurt dışına aktarılır. Çevrimdışı modlardaki bilgiler hiçbir yere aktarılmaz.\n\nYetkili bir kamu kurumu veya adli merci mevzuata uygun olarak talep ettiğinde ilgili bilgileri yalnızca talep edilen kapsamla sınırlı olarak paylaşabiliriz.',
    ),
    (
      'Saklama ve silme',
      '• Online odalar ve maç kayıtları oluşturulduktan 30 gün sonra otomatik olarak silinir.\n\n• Şikâyet kayıtları incelendikten sonra, en geç oluşturulmalarından 30 gün sonra silinir.\n\n• 30 gün boyunca kullanılmayan anonim kullanıcı kimlikleri otomatik olarak silinir.\n\n• Hakkında > "Online verilerimi sil" seçeneği, bulunduğun odaları, bu odalardaki maç kayıtlarını ve anonim kimliğini derhal siler. Odalar arkadaşlar arasında geçici oyunlar için kurulduğundan, aynı odadaki maç kaydı diğer oyuncular için de silinir.\n\n• Cihazındaki bilgiler (oyuncu adları, ayarlar, yarım kalan maç, maç geçmişi ve istatistikler, engellediğin oyuncular) Uygulamayı sildiğinde silinir.\n\n• Sunucu erişim kayıtları hizmet sağlayıcının güvenlik amacıyla tuttuğu kısa süre boyunca saklanır.',
    ),
    (
      'Güvenlik',
      '• Cihazın ile sunucu arasındaki tüm bağlantılar şifrelidir (HTTPS/TLS).\n\n• Veritabanında satır düzeyinde erişim kuralları uygulanır; her oyuncu yalnızca kendi bulunduğu odanın bilgilerini görebilir. Gizemli moddaki gerçek öğe kimlikleri maç bitene kadar oyunculara açılmaz.\n\n• Olası bir kişisel veri ihlalinde, durumu öğrendiğimiz andan itibaren gecikmeksizin Kişisel Verileri Koruma Kurulu\'na ve etkilenen kişilere yasal bildirimleri yaparız.',
    ),
    (
      'Çocuklar',
      'Uygulama genel kitleye yönelik bir kelime ve strateji oyunudur; gerçek para, kumar veya satın alma içermez. 13 yaşından küçük çocukların online modu ebeveyn gözetiminde kullanmasını öneririz. 13 yaşından küçük bir çocuğa ait online verinin işlendiğini fark eden ebeveynler aşağıdaki adresten silinmesini isteyebilir.',
    ),
    (
      'Haklarınız',
      'KVKK\'nın 11. maddesi uyarınca kişisel verilerinin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme, yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme, eksik veya yanlış işlenmişse düzeltilmesini, KVKK m. 7 şartlarında silinmesini veya yok edilmesini isteme, bu işlemlerin aktarıldığı üçüncü kişilere bildirilmesini isteme, münhasıran otomatik sistemlerle analiz sonucu aleyhine bir sonuca itiraz etme ve kanuna aykırı işleme nedeniyle zararının giderilmesini talep etme haklarına sahipsin.\n\nBaşvurularını aşağıdaki e-posta adresine iletebilirsin. Hesap kullanmadığımız için başvurunda oda kodunu ve takma adını belirtmen kaydını bulmamıza yardımcı olur. Başvurular en geç 30 gün içinde ücretsiz olarak sonuçlandırılır. Başvurunun reddedilmesi veya süresinde cevap verilmemesi hâlinde Kişisel Verileri Koruma Kurulu\'na şikâyet hakkın saklıdır.',
    ),
    (
      'Değişiklikler',
      'Bu metni veri işleme süreçlerimizdeki veya mevzuattaki değişikliklere göre güncelleyebiliriz. Önemli değişikliklerde Uygulama içinde bilgi verir ve yeniden onayını isteriz.',
    ),
    (
      'İletişim ve veri sorumlusu',
      'Veri Sorumlusu: Emrullah Memduhoğlu\nE-posta: m.oglu34@icloud.com',
    ),
  ],
);

const LegalDocument termsOfUse = LegalDocument(
  title: 'Emu Açık Artırma Kullanım Koşulları',
  version: 'Sürüm 1.0 · Yürürlük tarihi: 6 Aralık 2026',
  sections: [
    (
      'Giriş',
      'Bu Kullanım Koşulları ("Koşullar"), Emu Açık Artırma mobil uygulamasının ("Uygulama") kullanımını düzenler. Koşullar, Uygulamayı sunan Emrullah Memduhoğlu ("biz") ile Uygulamayı kullanan kişi ("sen") arasında, ilk açılışta onay vermenle kurulur.',
    ),
    (
      'Hizmetin kapsamı',
      'Emu Açık Artırma; oyuncuların sanal "EMU" jetonlarıyla bir kategorinin öğeleri için açık artırmaya girdiği ve kadro kurduğu bir eğlence oyunudur. Botlara karşı, aynı telefonda veya oda koduyla online oynanabilir.\n\n• EMU jetonlarının gerçek para karşılığı yoktur; satın alınamaz, satılamaz, çekilemez ve hiçbir ödüle dönüştürülemez. Uygulama kumar veya bahis içermez.\n\n• Maç sonundaki puanlar, her kategori için önceden ilan edilen ölçütlere göre eğlence amacıyla hesaplanır; herhangi bir kişi, takım, ürün veya marka hakkında gerçek bir değerlendirme veya tavsiye değildir.',
    ),
    (
      'Kategoriler, isimler ve görseller',
      '• Kategorilerde geçen gerçek kişi, takım, marka, eser ve karakter adları yalnızca oyun içinde tanımlayıcı olarak kullanılır. Bu adların sahipleriyle herhangi bir bağlantımız, ortaklığımız veya onların onayı yoktur; tüm marka ve isim hakları sahiplerine aittir.\n\n• Uygulamadaki fotoğraflar, açık lisanslı (Creative Commons, kamu malı) kaynaklardan alınmıştır. Fotoğrafçı, kaynak ve lisans bilgileri Hakkında > Görsel kaynakları bölümünde gösterilir.\n\n• Bir içeriğin hakkını ihlal ettiğini düşünüyorsan aşağıdaki adresten bize yazabilirsin; inceleyip gerekirse kaldırırız.',
    ),
    (
      'Online oyun kuralları',
      'Online modu kullanırken aşağıdakileri yapmamayı kabul edersin:\n\n• Küfür, hakaret, nefret söylemi, cinsel içerik veya başkasının kimliğine bürünme içeren takma ad kullanmak,\n\n• Takma adında kendinin veya başkalarının iletişim bilgisini paylaşmak,\n\n• Hile yapmak, Uygulamanın kodunu çözmeye, güvenlik önlemlerini aşmaya veya sunuculara yetkisiz erişmeye çalışmak, otomatik araçlarla oyun oynamak.\n\nOdalar yalnızca oda kodunu bilenlere açıktır; kodu yalnızca tanıdığın kişilerle paylaşmanı öneririz. Uygunsuz bir takma ad veya davranışı odada ve maç ekranında oyuncunun yanındaki bayrak simgesiyle şikâyet edebilir, oyuncuyu engelleyebilir ya da aşağıdaki adrese bildirebilirsin. Oda sahibi oyuncuları lobiden çıkarabilir. Şikâyetler 24 saat içinde incelenir; kurallara aykırı kullanımlarda online moda erişimi engelleyebiliriz.',
    ),
    (
      'Ücretler',
      'Uygulama ücretsizdir; kullanımı için senden hiçbir ücret alınmaz.',
    ),
    (
      'Fikri mülkiyet',
      'Uygulamanın tasarımı, yazılımı, logosu, sesleri ve oyun içerikleri bize veya lisans verenlerine aittir. Açık lisanslı fotoğraflar ve yazı tipleri kendi lisanslarına tabidir (Hakkında > Görsel kaynakları ve Lisanslar). Bu Koşullar sana Uygulamayı yalnızca kişisel ve ticari olmayan amaçla kullanma hakkı verir.',
    ),
    (
      'Hizmetin sürekliliği',
      'Uygulamanın kesintisiz veya hatasız çalışacağını garanti etmeyiz. Bakım, güncelleme veya teknik sorunlar nedeniyle online mod geçici olarak durabilir. Özellikleri ve kategorileri değiştirebilir, ekleyebilir veya kaldırabiliriz.',
    ),
    (
      'Sorumluluğun sınırlandırılması',
      'Yürürlükteki mevzuatın izin verdiği ölçüde; online maçlarda diğer oyuncuların davranışlarından, bağlantı kopmasından, cihazındaki veri kaybından veya dolaylı zararlardan sorumlu tutulamayız. Bu madde, kast veya ağır ihmalden doğan sorumluluğu ve tüketici mevzuatından doğan zorunlu hakları sınırlamaz.',
    ),
    (
      'Sona erme',
      'Uygulamayı silerek ve Hakkında > "Online verilerimi sil" ile online verilerini silerek Koşulları dilediğin zaman sona erdirebilirsin.',
    ),
    (
      'Değişiklikler',
      'Bu Koşulları güncelleyebiliriz. Önemli değişikliklerde Uygulama içinde bildirim yapar ve yeniden onayını isteriz.',
    ),
    (
      'Uygulanacak hukuk',
      'Bu Koşullar Türkiye Cumhuriyeti hukukuna tabidir. Tüketici sıfatıyla, yasal parasal sınırlar içinde Tüketici Hakem Heyetlerine, bu sınırların üzerindeki uyuşmazlıklarda Tüketici Mahkemelerine başvurabilirsin.',
    ),
    ('İletişim', 'Emrullah Memduhoğlu\nE-posta: m.oglu34@icloud.com'),
  ],
);
