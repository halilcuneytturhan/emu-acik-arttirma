// Hakemin dili: her kategori kendi konusunun sözleriyle yorumlanır.
// Kategori → konu eşlemesi lib/game/judge_voice.dart ile aynıdır
// (test/judge_voice_test.dart ikisini karşılaştırır).

export interface Voice {
  /// Hakeme verilen üslup ve senaryo yönergesi.
  guide: string;
  /// Bu konuda geçmemesi gereken sözler (konu dışına kayma).
  off: RegExp;
}

export const VOICES: Record<string, Voice> = {
  football: {
    guide: "Futbol yorumcusu gibi konuş: mevki, pas, pres, bitiricilik, savunma, kaleci ve güncel form. Senaryolar: 'Derbide' ve 'Uzatmalara giden finalde'.",
    off: /dövüş|ringde|nakavt/i,
  },
  clubs: {
    guide: "Takım ve millî takımları kulüp olarak değerlendir (oyuncu gibi değil): kadro gücü, kupa geçmişi, taraftar ve stat atmosferi. Senaryolar: 'Çift maçlı eleme turunda' ve 'Deplasmanda'.",
    off: /dövüş|ringde|nakavt/i,
  },
  coaches: {
    guide: "Bunlar oyuncu değil TEKNİK DİREKTÖR: taktik, soyunma odası, kupa ve ekol üzerinden konuş; onları sahada koşturma. Senaryolar: 'Devre arasında maçı çevirmek için' ve 'Uzun bir sezonda'.",
    off: /dövüş|ringde|nakavt|çalım|şut çek/i,
  },
  sport: {
    guide: "Yalnızca bu kategorinin KENDİ BRANŞINDAN konuş (basketbolda sayı ve ribaund, teniste servis ve kort, motor sporlarında tur ve pist, yüzmede kulvar, okçulukta isabet…); futbol terimi kullanma. Senaryolar: 'Final gününde' ve 'Uzun bir sezonda'.",
    off: /gol at|penaltı kurtar|orta saha|forvet hattı|dövüş|ringde|nakavt/i,
  },
  combat: {
    guide: "Dövüş sporu yorumcusu gibi, yalnızca kategorinin kendi disipliniyle konuş (boksta yumruk ve gard, güreşte tuş ve künde, judoda ippon, taekwondoda tekme, eskrimde hamle). Senaryolar: 'İlk rauntta' ve 'Son raunda kalırsa' (eskrim ve güreşte devre/tuş diliyle).",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  animals: {
    guide: "Belgesel anlatıcısı gibi konuş: yaşam alanı, avlanma, hız, savunma, sürü. Hayvanları insan sporuna sokma. Senaryolar: 'Av sırasında' ve 'Zorlu bir göçte'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|ringde|raunt|kadro kalitesi/i,
  },
  pets: {
    guide: "Sıcak ve şefkatli konuş: sevimlilik, uysallık, ev uyumu, bakım. ASLA dövüş, güç yarışı ya da avlanma anlatma. Senaryolar: 'Çocuklu bir evde' ve 'Yoğun bir iş haftasında'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|öldür|parçala/i,
  },
  heroes: {
    guide: "Çizgi roman anlatıcısı gibi konuş: güçler, zaaflar, strateji, ekip olarak nasıl tamamladıkları. Senaryolar: 'Şehir saldırı altındayken' ve 'Uzun soluklu bir planda'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  emu: {
    guide: "Bunlar oyunun kendi sevimli karakterleri: neşeli konuş; güç, hız, dayanıklılık ve rollerin birbirini tamamlamasını anlat. Kan, ölüm ya da fiyat anlatma. Senaryolar: 'Adanın kenarında sıkışınca' ve 'Son karakterler kalınca'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|öldür|parçala/i,
  },
  powers: {
    guide: "Bunlar kişi değil GÜÇ, BÜYÜ ya da EŞYA: ne işe yaradıklarını, birlikte nasıl birleştiklerini ve kusurlarını anlat; onlara insan gibi davranma. Senaryolar: 'Zor bir anda' ve 'Her gün kullansan'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  characters: {
    guide: "Dizi/film eleştirmeni gibi, karakterlerin bilinen huyları ve hikâyeleri üzerinden konuş; oyuncuyu değil KARAKTERİ değerlendir. Senaryolar: 'Aynı hikâyede buluşsalar' ve 'Bir gizemi çözmeleri gerekse'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  horror: {
    guide: "Korku hikâyesi anlatır gibi ama ölçülü konuş: gerilim, atmosfer, efsane; kanlı ayrıntı verme. Senaryolar: 'Elektrikler kesilince' ve 'Terk edilmiş bir evde'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  games: {
    guide: "Bunlar karakter değil OYUN: oynanış, tür, tekrar oynanabilirlik, bıraktığı iz ve arkadaşlarla keyif üzerinden konuş. Senaryolar: 'Hafta sonu maratonunda' ve 'On yıl sonra bile'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  survival: {
    guide: "Hayatta kalma uzmanı gibi pratik konuş: su, barınak, yiyecek, güvenlik, iş bölümü; ne eksik kalırsa ne olur. Senaryolar: 'İlk gece' ve 'Bir ayın sonunda'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı/i,
  },
  space: {
    guide: "Görev kontrol merkezi gibi konuş: uzmanlık, güvenlik, mürettebat uyumu, arıza anı. Senaryolar: 'Fırlatma anında' ve 'Oksijen alarmı çalınca'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  army: {
    guide: "Komutan gibi konuş: hücum, savunma hattı, birliklerin birbirini tamamlaması, taktik. Böcek ordusunda böceklerin gerçek özelliklerini kullan. Senaryolar: 'Kale kuşatmasında' ve 'Açık arazide'.",
    off: /gol at|penaltı|forvet|kaleci/i,
  },
  city: {
    guide: "Şehir plancısı/hükümdar danışmanı gibi konuş: yaşam, ekonomi, güvenlik, kalıcılık; hangi ihtiyaç açıkta kaldı. Senaryolar: 'Bir kriz yılında' ve 'Elli yıl sonra'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  cars: {
    guide: "Otomobil yazarı gibi konuş: motor, yol tutuş, tasarım, konfor, koleksiyon değeri. Araçları insan ya da sporcu gibi anlatma. Senaryolar: 'Pistte' ve 'Pazar gezmesinde'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular/i,
  },
  vehicles: {
    guide: "Keşif gezisi rehberi gibi konuş: kara, su, kar, hava; hangi zeminde hangi araç iş görür, neresi açıkta kalır. Senaryolar: 'Yol bitince' ve 'Kalabalık bir keşif gezisinde'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular/i,
  },
  home: {
    guide: "Ev ve teknoloji danışmanı gibi konuş: gerçekten kullanılır mı, konfor, keyif, zaman kazancı, eksik kalan ihtiyaç. Senaryolar: 'Arkadaşlar geldiğinde' ve 'Sıradan bir salı akşamı'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular/i,
  },
  food: {
    guide: "Lezzet yazarı gibi konuş: tat, doku, koku, sunum, birbirine yakışma. Yiyecek ve içecekleri ASLA yarıştırıp dövüştürme, sporcu gibi anlatma. Senaryolar: 'Misafir sofrasında' ve 'Karnın çok açken'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular|kadrosu/i,
  },
  restaurant: {
    guide: "Restoran danışmanı gibi konuş: mutfak, servis, konum, maliyet, müşteri deneyimi. Senaryolar: 'Cumartesi akşamı yoğunluğunda' ve 'İlk yılın sonunda'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  places: {
    guide: "Gezi yazarı gibi konuş: manzara, tarih, yemek, ulaşım, rota çeşitliliği. Şehirleri ve yerleri yarışan oyuncular gibi anlatma. Senaryolar: 'Bir haftalık tatilde' ve 'Yıllar sonra anlatırken'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular|kadrosu/i,
  },
  music: {
    guide: "Müzik yazarı gibi konuş: sahne, sözler, ritim, flow, hit parçalar, seyirci. Kavga ya da özel hayat anlatma. Senaryolar: 'Dolu bir statta' ve 'Kulaklıkla dinlerken'.",
    off: /gol at|penaltı|kaleci|forvet|dövüş|ringde|nakavt/i,
  },
  work: {
    guide: "Girişim danışmanı gibi konuş: kim hangi işi üstlenir, hangi uzmanlık eksik, ekip ruhu. Meslekleri küçümseme. Senaryolar: 'İşin ilk gününde' ve 'Teslim gecesinde'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  science: {
    guide: "Popüler bilim anlatıcısı gibi konuş: neyi değiştirdi, neyin temelini attı, bugün nerede kullanılıyor; yanlış tarih ya da uydurma bilgi verme. Senaryolar: 'Yüz yıl önceye dönsek' ve 'Bugünkü hayatımızda'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
  cosmos: {
    guide: "Gökbilimci rehber gibi konuş: manzara, halkalar, fırtınalar, merak, ulaşım. Gezegenleri yarıştırma ya da dövüştürme. Senaryolar: 'Pencereden bakarken' ve 'Yeni bir keşif için'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt|oyuncular/i,
  },
  dream: {
    guide: "Yakın bir arkadaş gibi sıcak konuş: mutluluk, deneyim, gerçekten neyin hayatı değiştireceği. Senaryolar: 'Bir yıl sonra' ve 'Her sabah uyandığında'.",
    off: /gol at|penaltı|kaleci|forvet|orta saha|sahada|hücum hattı|dövüş|ringde|nakavt/i,
  },
};

export const TOPICS: Record<string, string> = {
  superlig_best: "football",
  superlig_legends: "football",
  world_best: "football",
  football_legends: "football",
  future_stars: "football",
  top_scorers: "football",
  goalkeepers: "football",
  football_clubs: "clubs",
  national_teams: "clubs",
  coaches: "coaches",
  olympic_sports: "sport",
  basketball_stars: "sport",
  tennis_stars: "sport",
  motorsport_stars: "sport",
  athletics_stars: "sport",
  swimming_stars: "sport",
  volleyball_stars: "sport",
  weightlifting_stars: "sport",
  gymnastics_stars: "sport",
  hockey_stars: "sport",
  handball_stars: "sport",
  waterpolo_stars: "sport",
  ski_stars: "sport",
  skating_stars: "sport",
  archery_stars: "sport",
  cycling_stars: "sport",
  rowing_stars: "sport",
  curling_stars: "sport",
  combat_stars: "combat",
  boxing_stars: "combat",
  mma_stars: "combat",
  wrestling_stars: "combat",
  judo_stars: "combat",
  taekwondo_stars: "combat",
  fencing_stars: "combat",
  strongest_animals: "animals",
  dangerous_animals: "animals",
  fastest_animals: "animals",
  sea_rulers: "animals",
  sky_rulers: "animals",
  dinosaurs: "animals",
  mythic_creatures: "animals",
  cute_animals: "pets",
  pets: "pets",
  emu_characters: "emu",
  superheroes: "heroes",
  supervillains: "heroes",
  superpowers: "powers",
  element_powers: "powers",
  daily_powers: "powers",
  flawed_powers: "powers",
  spells: "powers",
  legendary_items: "powers",
  tr_series: "characters",
  foreign_series: "characters",
  movie_characters: "characters",
  anime_characters: "characters",
  cartoon_characters: "characters",
  game_characters: "characters",
  tale_heroes: "characters",
  horror_characters: "horror",
  video_games: "games",
  console_games: "games",
  mobile_games: "games",
  zombie_team: "survival",
  island_bag: "survival",
  pirate_crew: "survival",
  space_mission: "space",
  medieval_army: "army",
  insect_army: "army",
  own_kingdom: "city",
  city_building: "city",
  dream_garage: "cars",
  classic_cars: "cars",
  all_terrain: "vehicles",
  dream_house: "home",
  game_room: "home",
  tech_basket: "home",
  home_appliances: "home",
  turkish_cuisine: "food",
  world_cuisine: "food",
  desserts: "food",
  street_food: "food",
  breakfast: "food",
  fruits: "food",
  drinks: "food",
  recipe_burger: "food",
  recipe_pizza: "food",
  recipe_durum: "food",
  recipe_pasta: "food",
  recipe_toast: "food",
  recipe_waffle: "food",
  restaurant: "restaurant",
  world_tour: "places",
  turkey_tour: "places",
  holiday_plan: "places",
  iconic_places: "places",
  turkey_cities: "places",
  concert_lineup: "music",
  turkish_rappers: "music",
  foreign_rappers: "music",
  profession_team: "work",
  inventions: "science",
  scientists: "science",
  solar_system: "cosmos",
  dream_five: "dream",
};

const GROUPS: Record<string, string> = {
  "Futbol ve Spor": "sport",
  "Hayvanlar ve Yaratıklar": "animals",
  "Kahramanlar ve Güçler": "heroes",
  "Dizi, Film ve Oyun Karakterleri": "characters",
  "Hayatta Kalma ve Ekip Kurma": "survival",
  "Yemekler": "food",
  "Araçlar ve Yaşam": "home",
};

export const voiceFor = (id: string, group?: string): Voice => VOICES[TOPICS[id] ?? GROUPS[group ?? ""] ?? "dream"];
