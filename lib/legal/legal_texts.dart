// Yasal metinler. docs/privacy.html ve docs/terms.html bu dosyadan
// tool/build_legal_html.py ile üretilir; metni burada değiştirin.

import 'legal_document.dart';

/// Metin sürümü. Metin değişince artar; kullanıcıdan yeniden onay istenir.
const legalTextsVersion = '1.6';

const LegalDocument privacyPolicy = LegalDocument(
  title: 'Emu Açık Artırma Gizlilik Politikası ve KVKK Aydınlatma Metni',
  version: 'Sürüm 1.5 · Yürürlük tarihi: 19 Aralık 2026',
  sections: [
    (
      'Giriş',
      'Bu metin, Emu Açık Artırma uygulamasını ("Uygulama") kullanırken hangi bilgilerin işlendiğini, nerede saklandığını, hangi amaçla ve hangi hukuki sebeple işlendiğini, kimlere aktarıldığını ve 6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamındaki haklarını açıklar. Veri sorumlusu, Uygulamanın geliştiricisi ve yayıncısı Emrullah Memduhoğlu\'dur.\n\nUygulamanın kullanılması veya bu metnin okunması tek başına açık rıza anlamına gelmez.',
    ),
    (
      'Hesap gerekmez; çevrimdışı modlarda bilgiler cihazında kalır',
      'Uygulamayı kullanmak için ad, e-posta veya telefon numarasıyla hesap açman gerekmez.\n\n• "Botlara karşı" ve "Aynı telefonda" modlarında yazdığın oyuncu adları, oyun ayarları (ses, titreşim), yarım kalan maç ve maç geçmişin yalnızca cihazında saklanır; hiçbir sunucuya gönderilmez.\n\n• Bu bilgiler Uygulamayı sildiğinde cihazından silinir. Cihazının işletim sistemi yedekleme hizmeti bu bilgileri kendi ayarlarına göre senin bulut hesabına yedekleyebilir; bu yedeklere erişimimiz yoktur.',
    ),
    (
      'Online modda bize ulaşan bilgiler',
      'Yalnızca "Online" modu kullandığında aşağıdaki bilgiler sunucumuza ulaşır:\n\n• Anonim kullanıcı kimliği: Online modu ilk açtığında cihazına ad veya e-posta içermeyen rastgele bir kimlik atanır. Bu kimlik odaya katılmanı ve maçta sıranın sende olduğunu doğrulamak için kullanılır.\n\n• Takma ad: Odadaki diğer oyuncuların seni tanıması için yazdığın takma ad. Takma adında gerçek adını, iletişim bilgini veya başka kişisel bilgi kullanmaman önerilir. Küfür ve hakaret içeren takma adlar kabul edilmez.\n\n• Oyun hareketleri: Oda kodu, seçilen kategori, verdiğin teklifler, pas geçmeler ve maç sonucu.\n\n• Şikâyetler: Bir oyuncuyu şikâyet ettiğinde şikâyet sebebi, oda kodu, senin ve şikâyet edilen oyuncunun anonim kimliği ile şikâyet edilen takma adın o anki hâli kaydedilir. Bir oyuncuyu engellediğinde bu bilgi yalnızca cihazında tutulur; sunucuya gönderilmez.\n\n• Teknik bilgiler: Sunucuya yapılan her istekte IP adresin hizmet sağlayıcının sunucusuna ulaşır ve kısa süreli erişim kayıtlarında tutulabilir.\n\nHukuki sebep: Online oyun hizmetinin sunulması için sözleşmenin kurulması ve ifasıyla doğrudan ilgili ve gerekli olması (KVKK m. 5/2-c); teknik kayıtlar için sistem güvenliğine yönelik meşru menfaat (KVKK m. 5/2-f).',
    ),
    (
      'EMU Pro aboneliği',
      'EMU Pro aboneliği satın aldığında ödeme tamamen Apple (App Store) veya Google (Google Play) tarafından alınır; kart veya ödeme bilgilerini hiçbir zaman görmeyiz ve saklamayız.\n\n• Aboneliğinin geçerli olduğunu doğrulamak için mağazanın verdiği işlem numarası (iOS) veya satın alma anahtarı (Android) sunucumuza gönderilir. Sunucumuz bu numarayla mağazaya aboneliğin durumunu sorar.\n\n• Sunucuda yalnızca şu bilgiler tutulur: platform, işlem numarası/satın alma anahtarı, abonelik ürünü, bitiş tarihi, aboneliğin etkin olup olmadığı ve anonim kullanıcı kimliğin.\n\n• Bu bilgiler aboneliğin sona ermesinden en geç 1 yıl sonra silinir. "Online verilerimi sil" seçeneği anonim kimliğini siler; abonelik kaydı kimliksiz kalır ve abonelik sürdüğü sürece "Geri yükle" ile yeniden bağlanabilir.\n\nHukuki sebep: Satın aldığın hizmetin sunulması için sözleşmenin ifası (KVKK m. 5/2-c).',
    ),
    (
      'Klanlar',
      'Bir klan kurarsan veya bir klana katılırsan klanın adı, kısaltması, rengi, rozeti ve kodu ile senin takma adın, klan XP\'n ve klan emotların sunucumuzda saklanır. Bu bilgileri aynı klandaki diğer oyuncular görür; klan dışındakiler göremez.\n\n• Klandan ayrıldığında veya kurucu seni çıkardığında üyelik kaydın silinir. Son üye ayrılınca klan da silinir.\n\n• "Online verilerimi sil" seçeneği ve 30 gün kullanılmayan anonim kimliklerin silinmesi klan üyeliğini de siler.',
    ),
    (
      'Arkadaşlar',
      'Arkadaşlar ekranını açtığında takma adın sunucumuzda saklanır; böylece diğer oyuncular seni bu adla bulup arkadaşlık isteği gönderebilir. Uygulama açıkken son görülme zamanın kaydedilir ve yalnızca arkadaşlarına "çevrimiçi" ya da "çevrimdışı" olarak gösterilir. Arkadaşlık istekleri, onaylanan arkadaşlıklar ve oda davetleri de sunucuda tutulur.\n\n• Bir isteği reddettiğinde, bir arkadaşını sildiğinde veya bir daveti kapattığında ilgili kayıt silinir. Oda davetleri en geç bir gün sonra silinir.\n\n• "Online verilerimi sil" seçeneği ve 30 gün kullanılmayan anonim kimliklerin silinmesi takma adını, arkadaşlıklarını ve davetlerini de siler.',
    ),
    (
      'Maç puanlaması ve yapay zekâ',
      'Maç sonunda kadroların puanlanması için yalnızca seçilen kategori ile kadrolardaki öğelerin adları ve açıklamaları yapay zekâ hizmet sağlayıcılarına (Google Gemini, yedek olarak Groq) gönderilir. Takma adın, anonim kimliğin veya başka bir kişisel bilgin bu hizmetlere gönderilmez. Hizmete ulaşılamazsa puanlar önceden ilan edilen kurallarla hesaplanır.',
    ),
    (
      'Hata kayıtları',
      'Uygulama beklenmedik bir hata verirse hatanın teknik özeti (hata mesajı ve kod konumu), uygulama sürümü ve işletim sisteminin adı (iOS/Android) sunucumuza gönderilir. Kayda takma adın, anonim kimliğin veya oyun bilgilerin eklenmez.\n\n• Bu kayıtlar yalnızca hatayı bulup düzeltmek için kullanılır ve en geç 30 gün sonra silinir.\n\n• Online modu hiç kullanmadıysan kayıt gönderilmez, cihazında bekler; online modu kullanırsan gönderilir.\n\nHukuki sebep: Uygulamanın düzgün ve güvenli çalışmasına yönelik meşru menfaat (KVKK m. 5/2-f).',
    ),
    (
      'Kullanma amaçlarımız',
      '• Online odaları kurmak, oyuncuları eşleştirmek ve maçı herkes için aynı kurallarla yürütmek,\n\n• EMU Pro aboneliğini doğrulamak ve sana tanımlamak,\n\n• Hile ve kötüye kullanımı önlemek, hizmetin güvenliğini sağlamak,\n\n• Yasal yükümlülükleri yerine getirmek (KVKK m. 5/2-ç).\n\nÜcretsiz sürümde Google AdMob aracılığıyla kişiselleştirilmemiş reklam gösterilir; EMU Pro\'da reklam yoktur. Kişiselleştirilmiş reklam, profilleme veya kullanıcı izleme (tracking) yapmayız ve reklam kimliğini izleme amacıyla kullanmayız. Bilgilerini satmayız.',
    ),
    (
      'Hizmet sağlayıcılar ve yurt dışına aktarım',
      '• Supabase (veri işleyen): Online oda, maç, klan, arkadaşlık, abonelik doğrulama, hata kayıtları ve anonim kullanıcı kimliği bilgilerini veri sorumlusunun talimatıyla barındırır. Sunucular Türkiye dışındadır.\n\n• Apple ve Google: Abonelik ödemesini kendi koşullarıyla alır; aboneliğin durumu doğrulama için bu şirketlerin sunucularına sorulur.\n\n• Google (Gemini) ve Groq: Maç puanlaması için yalnızca kategori ve öğe adları gönderilir; kişisel veri gönderilmez.\n\n• Google (AdMob): Ücretsiz sürümde reklam göstermek için cihaz ve uygulama bilgisi, IP adresi ve reklam etkileşimlerini kendi gizlilik politikasıyla (policies.google.com/privacy) işler. Avrupa gibi izin gereken bölgelerde önce Google\'ın izin formu gösterilir.\n\n• GitHub Pages (altyapı sağlayıcısı): Bu metnin yayınlandığı web sayfasıdır; sayfayı ziyaret ettiğinde IP adresin GitHub sunucularına ulaşır.\n\nSunucuların Türkiye dışında bulunması nedeniyle online modda işlenen sınırlı veriler (anonim kimlik, takma ad, oyun hareketleri, abonelik doğrulama bilgileri, IP adresi) KVKK\'nın 9. maddesine uygun olarak yurt dışına aktarılır. Çevrimdışı modlardaki bilgiler hiçbir yere aktarılmaz.\n\nYetkili bir kamu kurumu veya adli merci mevzuata uygun olarak talep ettiğinde ilgili bilgileri yalnızca talep edilen kapsamla sınırlı olarak paylaşabiliriz.',
    ),
    (
      'Saklama ve silme',
      '• Online odalar ve maç kayıtları oluşturulduktan 30 gün sonra otomatik olarak silinir.\n\n• Şikâyet kayıtları incelendikten sonra, en geç oluşturulmalarından 30 gün sonra silinir.\n\n• 30 gün boyunca kullanılmayan anonim kullanıcı kimlikleri otomatik olarak silinir.\n\n• Hakkında > "Online verilerimi sil" seçeneği, bulunduğun odaları, bu odalardaki maç kayıtlarını, klan üyeliğini ve anonim kimliğini derhal siler. Odalar arkadaşlar arasında geçici oyunlar için kurulduğundan, aynı odadaki maç kaydı diğer oyuncular için de silinir.\n\n• Cihazındaki bilgiler (oyuncu adları, ayarlar, yarım kalan maç, maç geçmişi ve istatistikler, engellediğin oyuncular) Uygulamayı sildiğinde silinir.\n\n• Sunucu erişim kayıtları hizmet sağlayıcının güvenlik amacıyla tuttuğu kısa süre boyunca saklanır.',
    ),
    (
      'Güvenlik',
      '• Cihazın ile sunucu arasındaki tüm bağlantılar şifrelidir (HTTPS/TLS).\n\n• Veritabanında satır düzeyinde erişim kuralları uygulanır; her oyuncu yalnızca kendi bulunduğu odanın bilgilerini görebilir. Gizemli moddaki gerçek öğe kimlikleri maç bitene kadar oyunculara açılmaz.\n\n• Olası bir kişisel veri ihlalinde, durumu öğrendiğimiz andan itibaren gecikmeksizin Kişisel Verileri Koruma Kurulu\'na ve etkilenen kişilere yasal bildirimleri yaparız.',
    ),
    (
      'Çocuklar',
      'Uygulama genel kitleye yönelik bir kelime ve strateji oyunudur; kumar veya bahis içermez. İsteğe bağlı EMU Pro aboneliği ile tek seferlik satın almalar (ör. elmas paketleri, hediye elmas, setler, sezon kartı) vardır; tüm satın almalar mağazanın ebeveyn denetimlerine (ör. Satın Almak İçin Sor) tabidir. 13 yaşından küçük çocukların online modu ebeveyn gözetiminde kullanmasını öneririz. 13 yaşından küçük bir çocuğa ait online verinin işlendiğini fark eden ebeveynler aşağıdaki adresten silinmesini isteyebilir.',
    ),
    (
      'Haklarınız',
      'KVKK\'nın 11. maddesi uyarınca kişisel verilerinin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme, yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme, eksik veya yanlış işlenmişse düzeltilmesini, KVKK m. 7 şartlarında silinmesini veya yok edilmesini isteme, bu işlemlerin aktarıldığı üçüncü kişilere bildirilmesini isteme, münhasıran otomatik sistemlerle analiz sonucu aleyhine bir sonuca itiraz etme ve kanuna aykırı işleme nedeniyle zararının giderilmesini talep etme haklarına sahipsin.\n\nBaşvurularını aşağıdaki e-posta adresine iletebilirsin. Hesap kullanmadığımız için başvurunda oda kodunu ve takma adını belirtmen kaydını bulmamıza yardımcı olur. Başvurular en geç 30 gün içinde ücretsiz olarak sonuçlandırılır. Başvurunun reddedilmesi veya süresinde cevap verilmemesi hâlinde Kişisel Verileri Koruma Kurulu\'na şikâyet hakkın saklıdır.',
    ),
    (
      'Değişiklikler',
      'Bu metni veri işleme süreçlerimizdeki veya mevzuattaki değişikliklere göre güncelleyebiliriz. Önemli değişikliklerde Uygulama içinde bilgi verir ve yeniden onayını isteriz.',
    ),
    ('İletişim ve veri sorumlusu', 'Veri Sorumlusu: Emrullah Memduhoğlu\nE-posta: m.oglu34@icloud.com'),
  ],
);

const LegalDocument termsOfUse = LegalDocument(
  title: 'Emu Açık Artırma Kullanım Koşulları',
  version: 'Sürüm 1.5 · Yürürlük tarihi: 13 Aralık 2026',
  sections: [
    (
      'Giriş',
      'Bu Kullanım Koşulları ("Koşullar"), Emu Açık Artırma mobil uygulamasının ("Uygulama") kullanımını düzenler. Koşullar, Uygulamayı sunan Emrullah Memduhoğlu ("biz") ile Uygulamayı kullanan kişi ("sen") arasında, ilk açılışta onay vermenle kurulur.',
    ),
    (
      'Hizmetin kapsamı',
      'Emu Açık Artırma; oyuncuların sanal "EMU" jetonlarıyla bir kategorinin öğeleri için açık artırmaya girdiği ve kadro kurduğu bir eğlence oyunudur. Botlara karşı, aynı telefonda veya oda koduyla online oynanabilir.\n\n• Maçta teklif verilen EMU\'ların gerçek para karşılığı yoktur; satın alınamaz, satılamaz, çekilemez ve hiçbir ödüle dönüştürülemez. Uygulama kumar veya bahis içermez.\n\n• Maç sonundaki puanlar, her kategori için önceden ilan edilen ölçütlere göre eğlence amacıyla hesaplanır; herhangi bir kişi, takım, ürün veya marka hakkında gerçek bir değerlendirme veya tavsiye değildir.',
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
      'Ücretler ve EMU Pro aboneliği',
      'Uygulamayı indirmek ve oynamak ücretsizdir. İsteğe bağlı olarak EMU Pro aboneliği satın alınabilir.\n\n• EMU Pro; haftalık, aylık ve yıllık seçenekleri olan, otomatik yenilenen bir aboneliktir. Fiyatlar satın alma ekranında, ülkendeki para birimiyle ve vergiler dahil gösterilir.\n\n• Ödeme, satın almayı onayladığında Apple Kimliğinden (App Store) veya Google hesabından (Google Play) alınır.\n\n• Abonelik, dönem bitiminden en az 24 saat önce iptal edilmediği sürece aynı süre ve fiyatla otomatik olarak yenilenir; yenileme ücreti dönem bitiminden önceki 24 saat içinde alınır.\n\n• Aboneliğini cihazının mağaza ayarlarından (iOS: Ayarlar > [adın] > Abonelikler; Android: Google Play > Ödemeler ve abonelikler) dilediğin zaman yönetebilir ve iptal edebilirsin. İptal, içinde bulunulan dönemin sonunda geçerli olur.\n\n• İade talepleri mağazanın kurallarına göre Apple veya Google tarafından değerlendirilir.\n\n• Uygulamayı silmek aboneliği iptal etmez. Yeni bir cihazda veya yeniden kurulumda "Geri yükle" ile aboneliğini geri getirebilirsin.\n\n• Pro avantajları (sınırsız maç hakkı, günde iki çark, efsane karakter seti, kendi para adını belirleme) abonelik süresince geçerlidir ve abonelik bitince sona erer.\n\nUygulamada isteğe bağlı tek seferlik satın almalar da vardır: elmas paketleri, arkadaşa hediye elmas, karakterler, setler, sezon kartı ve süreli teklifler. Fiyatları satın alma ekranında gösterilir; ödeme, satın almayı onayladığında Apple Kimliğinden veya Google hesabından alınır.\n\n• Elmaslar, karakterler, setler, maç jetonları ve çark ödülleri yalnızca bu Uygulamada kullanılabilen sanal öğelerdir. Gerçek para karşılığı yoktur; paraya, ödüle veya başka bir değere dönüştürülemez, satılamaz ve başka bir hesaba devredilemez.\n\n• Harcanan elmaslar geri alınamaz. Satın almalarla ilgili iade talepleri mağazanın kurallarına göre Apple veya Google tarafından değerlendirilir.\n\n• Karakterler ve setler gibi kalıcı satın almalar "Geri yükle" ile yeni cihaza taşınabilir; elmaslar tüketilebilir olduğundan geri yüklenmez.',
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
