"""Dizi / film / oyun / kahraman kartları: öğe -> motif, vurgu rengi.

Bu konularda telifli görsel kullanılmaz; kart, konuyu hatırlatan genel bir
nesneyle (kılıç, taç, joystick...) anlatılır. Biçim: "öğe:motif:renk ...".
"""

_T = {
    "superheroes": """superman:hero:blue wonder_woman:star:gold batman:bat:black orumcek_adam:web:red demir_adam:robot:red
kaptan_amerika:shield:blue thor:hammer:gray hulk:fist:green flash:bolt:yellow doktor_strange:portal:orange kara_panter:paw:purple
wolverine:claws:yellow yesil_fener:lantern:green aquaman:trident:gold kaptan_marvel:rocket:red scarlet_witch:orb:red black_widow:spider:black
hawkeye:bow:purple cyborg:robot:blue profesor_x:brain:blue storm:rain_cloud:white vision:gem:yellow karinca_adam:resize:red
shazam:bolt:gold daredevil:mask:red batgirl:bat:purple silver_surfer:surfboard:cyan ghost_rider:flame:orange doktor_manhattan:orb:blue
green_arrow:bow:green nightwing:mask:blue moon_knight:moon:white""",
    "supervillains": """thanos:gem:purple joker:cards:green lex_luthor:suit:green magneto:magnet:red doktor_doom:knight:green loki:horned:green
darkseid:volcano:gray ultron:robot:gray venom:spider:black yesil_cin_green_goblin:pumpkin:orange doktor_ahtapot:glasses:green
bane:dumbbell:gray harley_quinn:clown:pink kizil_kafatasi:skull:red avci_kraven:lion:brown galactus:saucer:purple brainiac:brain:green
mystique:theater:blue deathstroke:sword:orange sinestro:ring:yellow kingpin:suit:white hela:crown:green killmonger:claws:gold
ra_s_al_ghul:flask:green scarecrow_korkuluk:smoke:brown carnage:spider:red reverse_flash:clock:red cheetah:cat:orange mandarin:ring:red""",
    "tr_series": """polat_alemdar_kurtlar_vadisi:suit:black memati_bas_kurtlar_vadisi:wolf:gray abdulhey_coban_kurtlar_vadisi:shield:green
behzat_c_behzat_c:badge:gold ertugrul_bey_dirilis_ertugrul:sword:gold ramiz_dayi_ezel:hourglass:gold mecnun_leyla_ile_mecnun:heart:red
ismail_abi_leyla_ile_mecnun:ship:white kuzey_tekinoglu_kuzey_guney:compass:blue yamac_kocovali_cukur:house:red vartolu_cukur:flame:orange
husnu_coban_arka_sokaklar:handcuffs:gray feriha_adini_feriha_koydum:book:pink osman_bey_kurulus_osman:castle:gold
bihter_ziyagil_ask_i_memnu:gem:red cevdet_bey_cevdet_bey_ve_ogullari:clock:gold ali_riza_bey_yaprak_dokumu:leaf:orange
turgut_alp_dirilis_ertugrul:axe:gray bamsi_beyrek_dirilis_ertugrul:twins:red yavuz_karasu_soz:tank:green cemil_bulut_behzat_c:fist:red
cengiz_atay_ezel:cards:red hizir_cakirbeyli_eskiya_dunyaya_hukumdar:mountain:white
ezel_bayraktar_ezel:mask:purple erdal_bakkal_leyla_ile_mecnun:cart:green burhan_altintop_avrupa_yakasi:phone:orange""",
    "foreign_series": """sherlock_holmes_sherlock:magnifier:blue arya_stark_game_of_thrones:wolf:gray daenerys_targaryen_game_of_thrones:dragon:red
michael_scofield_prison_break:key:gold geralt_the_witcher:wolf:white ragnar_lothbrok_vikings:viking:gold lagertha_vikings:shield:brown
hannibal_lecter_hannibal:chef_hat:white lucifer_morningstar_lucifer:horned:red jesse_pinkman_breaking_bad:flask:blue
cersei_lannister_game_of_thrones:throne:red steve_harrington_stranger_things:neon:red joel_miller_the_last_of_us:note:brown
wednesday_addams_wednesday:hand:gray seong_gi_hun_squid_game:dice:pink dexter_morgan_dexter:drop:red logan_roy_succession:tv:gold
walter_white_breaking_bad:fedora:black tyrion_lannister_game_of_thrones:cup:red jon_snow_game_of_thrones:sword:white
eleven_stranger_things:brain:pink jim_hopper_stranger_things:badge:gold professor_la_casa_de_papel:glasses:red
tokyo_la_casa_de_papel:mask:red rick_grimes_the_walking_dead:cowboy_hat:brown daryl_dixon_the_walking_dead:bow:brown
thomas_shelby_peaky_blinders:clock:gray mike_ehrmantraut_breaking_bad:crosshair:gray saul_goodman_better_call_saul:scales:gold
sheldon_cooper_the_big_bang_theory:couch:blue joey_tribbiani_friends:cup:orange""",
    "movie_characters": """indiana_jones:fedora:brown james_bond:suit:black ellen_ripley_alien:spaceman:white neo_matrix:glasses:green
gandalf_yuzuklerin_efendisi:wizard_hat:gray aragorn_yuzuklerin_efendisi:crown:gold hermione_granger_harry_potter:book:red
darth_vader_star_wars:rocket:black yoda_star_wars:orb:green han_solo_star_wars:rocket:gray jack_sparrow_karayip_korsanlari:pirate_hat:gold
doc_brown_gelecege_donus:clock:blue lara_croft_tomb_raider:map:teal terminator_t_800:robot:red tosun_pasa_tosun_pasa:fez:red
arif_g_o_r_a:saucer:green inek_saban_hababam_sinifi:book:blue katniss_everdeen_aclik_oyunlari:bow:orange maximus_gladyator:knight:red
ethan_hunt_gorevimiz_tehlike:spring:red frodo_baggins_yuzuklerin_efendisi:ring:gold legolas_yuzuklerin_efendisi:bow:green
luke_skywalker_star_wars:star:blue kevin_mccallister_evde_tek_basina:house:green mad_max_max_rockatansky:wheel:gray
kel_mahmut_hababam_sinifi:scroll:brown
john_wick:pen:black harry_potter:bolt:gold marty_mcfly_gelecege_donus:skateboard:pink rocky_balboa:glove:red
forrest_gump:shoe:white vito_corleone_baba:throne:brown""",
    "anime_characters": """goku_dragon_ball:orb:orange vegeta_dragon_ball:crown:blue naruto_uzumaki:ninja:orange sasuke_uchiha:bolt:blue
monkey_d_luffy_one_piece:fist:red roronoa_zoro_one_piece:sword:green levi_ackerman_attack_on_titan:wing:blue
eren_yeager_attack_on_titan:key:gold light_yagami_death_note:pen:red l_death_note:magnifier:gray saitama_one_punch_man:fist:yellow
gon_freecss_hunter_x_hunter:fish:green killua_zoldyck_hunter_x_hunter:skateboard:cyan edward_elric_fullmetal_alchemist:flask:red
tanjiro_kamado_demon_slayer:sword:teal gojo_satoru_jujutsu_kaisen:eye:cyan itachi_uchiha_naruto:bird:black sailor_moon:moon:pink
all_might_my_hero_academia:hero:yellow izuku_midoriya_my_hero_academia:fist:green spike_spiegel_cowboy_bebop:rocket:red
lelouch_code_geass:crown:purple totoro:tree:green kakashi_hatake_naruto:book:orange ichigo_kurosaki_bleach:sword:orange
mikasa_ackerman_attack_on_titan:wing:red senku_ishigami_dr_stone:flask:green vash_trigun:crosshair:red
yuji_itadori_jujutsu_kaisen:hand:pink kirito_sword_art_online:monitor:black anya_forger_spy_x_family:brain:pink""",
    "cartoon_characters": """bugs_bunny:rabbit:gray mickey_mouse:mouse:black spongebob:sponge:yellow scooby_doo:dog:brown homer_simpson:couch:brown
bart_simpson:skateboard:red shrek:mountain_house:green temel_reis:anchor:blue pink_panther:magnifier:pink tom_tom_ve_jerry:cat:gray
jerry_tom_ve_jerry:mouse:brown rick_sanchez_rick_and_morty:portal:green aang_avatar:wind:cyan kral_julien_madagaskar:crown:green
pepee:note:green hayri_rafadan_tayfa:bulb:yellow kral_sakir:lion:orange woody_oyuncak_hikayesi:cowboy_hat:brown buzz_lightyear:spaceman:green
elsa_karlar_ulkesi:snowflake:cyan simba_aslan_kral:lion:yellow garfield:cat:orange ben_10:alien:green mufasa_aslan_kral:lion:red
patrick_sungerbob:star:pink marge_simpson:house:pink shaggy_scooby_doo:lantern:green fred_cakmaktas:dino:purple dora:map:pink
kung_fu_panda_po:panda:black niloya:clover:green""",
    "game_characters": """mario:mushroom:red link_zelda:sword:green master_chief_halo:spaceman:green kratos_god_of_war:axe:red
lara_croft_tomb_raider:compass:teal sonic:shoe:blue pikachu:bolt:yellow solid_snake_metal_gear:envelope:brown
ezio_auditore_assassin_s_creed:feather:white geralt_the_witcher_3:wolf:gray arthur_morgan_red_dead_redemption_2:cowboy_hat:black
doom_slayer_doom:horned:red samus_aran_metroid:orb:orange steve_minecraft:pickaxe:blue pac_man:ghost:yellow
cloud_strife_final_fantasy_vii:sword:blue ryu_street_fighter:fist:white nathan_drake_uncharted:map:brown aloy_horizon:bow:orange
gordon_freeman_half_life:crowbar:orange ellie_the_last_of_us:note:green zelda:crown:gold kirby:star:pink donkey_kong:barrel:brown
leon_s_kennedy_resident_evil:zombie:blue agent_47_hitman:suit:red tracer_overwatch:clock:orange yoshi:dino:green
crash_bandicoot:melon:orange sub_zero_mortal_kombat:ninja:blue mega_man:robot:blue""",
    "horror_characters": """frankenstein_in_canavari:bolt:green jason_voorhees:hockey_mask:white samara_halka:tv:gray chucky:doll:orange
hannibal_lecter:cup:red ghostface_ciglik:phone:gray kurt_adam:wolf:brown mumya:mummy:white zombi:zombie:green xenomorph_alien:alien:gray
the_nun_valak:candle:gold babadook:top_hat:black slender_man:tree:gray siccin_deki_cin:smoke:purple regan_seytan_the_exorcist:bed:green
candyman:candy:pink kayako_ju_on_kin:ghost_lady:white mothman:moth:black krampus:horned:brown la_llorona:ghost_lady:blue
wendigo:skull:white damien_kehanet_the_omen:eye:red pazuzu:wing:brown
drakula:bat:red freddy_krueger:claws:red michael_myers:mask:white pennywise:clown:red annabelle:doll:red
leatherface:axe:brown pinhead_hellraiser:cube:gold jigsaw_testere:spinner:red""",
    "video_games": """gta_5:car:green gta_san_andreas:palm_sea:orange minecraft:cube:green fortnite:parachute:blue pubg:parachute:orange
call_of_duty_modern_warfare:crosshair:green counter_strike_2:crosshair:orange valorant:crosshair:red league_of_legends:tower:blue
dota_2:tower:red the_witcher_3:wolf:gray elden_ring:ring:gold skyrim:dragon:gray among_us:spaceman:red fall_guys:trophy:pink
age_of_empires_ii:castle:gold mount_blade_ii_bannerlord:knight:red hollow_knight:mosquito:white stardew_valley:sprout:green
the_sims:house:green tetris:tetromino:blue rocket_league:football:orange world_of_warcraft:axe:gold starcraft_ii:saucer:blue
half_life_2:crowbar:orange cyberpunk_2077:neon:yellow baldur_s_gate_3:dice:red civilization_vi:compass:blue football_manager:football:green
euro_truck_simulator_2:truck:blue terraria:pickaxe:green diablo_iv:horned:red portal_2:portal:blue apex_legends:shield:red rust:hammer:brown""",
    "console_games": """gta_6:palm_sea:pink red_dead_redemption_2:cowboy_hat:red fifa_ea_sports_fc:football:green pes_efootball:trophy:blue
nba_2k:basketball:orange the_legend_of_zelda_breath_of_the_wild:shield:blue super_mario_bros:mushroom:red pokemon:paw:yellow
god_of_war:axe:cyan the_last_of_us:leaf:green uncharted_4:map:gold marvel_s_spider_man:web:red ghost_of_tsushima:wind:white
horizon_zero_dawn:dino:gray gran_turismo_7:racecar:blue mario_kart_8:racecar:red super_smash_bros_ultimate:trophy:gold
animal_crossing_new_horizons:tree:green halo:spaceman:green gears_of_war:wheel:red forza_horizon_5:car:pink bloodborne:moon:red
crash_bandicoot:melon:orange sonic_the_hedgehog:shoe:blue metal_gear_solid:envelope:brown final_fantasy_vii:gem:green
resident_evil_4:zombie:red mortal_kombat:dragon:yellow tekken:fist:red street_fighter:fist:blue super_mario_odyssey:top_hat:red
it_takes_two:twins:green""",
    "mobile_games": """clash_of_clans:castle:orange subway_surfers:train:orange brawl_stars:star:purple pac_man:ghost:cyan
clash_royale:crown:blue candy_crush_saga:candy:pink angry_birds:bird:red fruit_ninja:melon:red temple_run:arch:gold
pubg_mobile:parachute:yellow free_fire:flame:orange call_of_duty_mobile:tank:green mobile_legends:tower:purple pokemon_go:map:green
roblox:cube:blue minecraft_mobil:pickaxe:cyan hay_day:tractor:red plants_vs_zombies:zombie:green geometry_dash:neon:cyan
stumble_guys:shoe:yellow hill_climb_racing:mountain:green asphalt_9:car:red 8_ball_pool:billiard:black okey_plus:cards_tile:red
genshin_impact:wand:teal monument_valley:tower:pink flappy_bird:bird:yellow pou:drop:brown among_us_mobil:spaceman:cyan
shadow_fight_2:ninja:black""",
}
MAP2 = {c: {k: (m, a) for k, m, a in (x.split(":") for x in t.split())} for c, t in _T.items()}

# Fotoğrafı konuyu anlatmayan soyut öğeler (tabela, sunum slaydı, sahte fotoğraf...)
ABSTRACT = {
    "profession_team": {"insan_kaynaklari_uzmani": ("handshake", "orange"), "tasarimci": ("pen", "pink"),
                        "sosyal_medya_yoneticisi": ("phone", "blue")},
    "space_mission": {"iletisim_uzmani": ("headphones", "blue")},
    "city_building": {"teknoloji_parki": ("server", "blue"), "toplanma_alanlari_ve_siginak": ("tent", "green")},
    "legendary_items": {"sihirli_ayna": ("mirror", "purple"),
                        "gokkusagi_koprusu_bifrost_anahtari": ("key", "cyan")},
    "island_bag": {"plastik_siseler_10_adet": ("bottle", "blue")},
    "pirate_crew": {"dumenci": ("ship_wheel", "brown")},
    "tale_heroes": {"dede_korkut": ("scroll", "brown"), "bamsi_beyrek_dede_korkut": ("bow", "orange")},
    "mythic_creatures": {"tulpar": ("pegasus", "cyan"), "zumruduanka": ("phoenix", "red")},
    "inventions": {"penisilin": ("flask", "green")},
    # Hakkı şüpheli (reklam taraması, firma logolu) ya da yanlış model fotoğraflar
    "classic_cars": {"cadillac_eldorado_1959": ("car", "pink"), "ferrari_250_gto": ("car", "red"), "datsun_240z": ("car", "orange")},
    "dream_garage": {"tesla_model_s_plaid": ("car", "blue"), "range_rover": ("car", "green")},
    "solar_system": {"miranda": ("moon", "gray")},
}

# Gerçek kişi fotoğrafları AÇIK (kullanıcının kararı, 2026-12-22). Uygulama 20-30 bin
# kullanıcıya ulaşınca False yapılıp katalog yeniden üretilir: kişiler branş simgesi +
# baş harf kartına döner. Hazır hâli `claude/unlu-fotografsiz-yedek` dalında.
PEOPLE_PHOTOS = True
# Lisansı Commons'ta onaylanmamış fotoğraflar: anahtar açıkken de kart kalır.
UNCLEAR = {"mauro_icardi", "ridvan_yilmaz", "oh_hyeon_gyu", "ice_cube", "khabib_nurmagomedov", "terence_crawford",
           "khamzat_chimaev", "leon_edwards", "tatiana_kashirina", "ibrahim_colak", "jordan_stolz"}

# Kişi kategorileri ve kart simgeleri (sırayla döner).
_FOOT = ("football", "shirt", "shoe", "trophy")
_FIGHT = ("glove", "fist", "medal", "trophy")
PEOPLE = {
    "superlig_best": _FOOT, "superlig_legends": _FOOT, "world_best": _FOOT, "football_legends": _FOOT,
    "future_stars": _FOOT, "top_scorers": _FOOT, "goalkeepers": ("hand", "shirt", "football", "trophy"),
    "coaches": ("chart", "suit", "clock", "trophy"),
    "concert_lineup": ("note", "mic", "headphones", "star"), "turkish_rappers": ("mic", "headphones", "note"),
    "foreign_rappers": ("mic", "headphones", "note"),
    "basketball_stars": ("basketball", "shirt", "shoe", "trophy"), "tennis_stars": ("paddle", "shoe", "trophy", "medal"),
    "motorsport_stars": ("racecar", "wheel", "trophy", "medal"),
    "combat_stars": _FIGHT, "boxing_stars": _FIGHT, "mma_stars": _FIGHT, "wrestling_stars": ("singlet", "medal", "trophy"),
    "judo_stars": ("gi", "medal", "trophy"), "taekwondo_stars": ("gi", "medal", "trophy"),
    "athletics_stars": ("shoe", "medal", "clock"), "swimming_stars": ("goggles", "medal", "drop"),
    "volleyball_stars": ("volley", "shirt", "medal"), "fencing_stars": ("foil", "medal", "trophy"),
    "weightlifting_stars": ("dumbbell", "medal", "trophy"), "gymnastics_stars": ("medal", "star", "trophy"),
    "hockey_stars": ("hockey_mask", "snowflake", "trophy"), "handball_stars": ("handball", "shirt", "medal"),
    "waterpolo_stars": ("waterball", "goggles", "medal"), "ski_stars": ("mountain", "snowflake", "goggles", "medal"),
    "skating_stars": ("snowflake", "star", "medal"), "archery_stars": ("bow", "crosshair", "medal"),
    "cycling_stars": ("bike", "wheel", "medal"), "rowing_stars": ("kayak", "medal", "trophy"),
    "curling_stars": ("curl_stone", "broom", "medal"), "scientists": ("flask", "bulb", "book"),
}
# PEOPLE_PHOTOS kapalıyken bilim insanlarında yalnız tarihî portreler kalır; yakın dönem kişiler kart olur.
RECENT_SCIENTISTS = {"albert_einstein", "cahit_arf", "aziz_sancar", "gazi_yasargil", "stephen_hawking",
                     "katalin_kariko", "jane_goodall", "carl_sagan"}


# PEOPLE_PHOTOS açıkken de kart kalanlar (kullanıcının kararı, 2026-12-22): küçük spor
# dalları (dünyaca ünlüler hariç) ve Türk ünlüler (kullanıcının
# fotoğrafı kalsın dedikleri hariç: Arda Güler, Kenan Yıldız, Fatih Terim, Okan Buruk).
SMALL_SPORTS = {"judo_stars", "taekwondo_stars", "wrestling_stars", "fencing_stars", "weightlifting_stars", "gymnastics_stars",
                "handball_stars", "waterpolo_stars", "ski_stars", "skating_stars", "archery_stars", "cycling_stars",
                "rowing_stars", "curling_stars", "hockey_stars", "volleyball_stars"}
FAMOUS = set("""simone_biles nadia_comaneci wayne_gretzky sidney_crosby alexander_ovechkin lance_armstrong eddy_merckx
tadej_pogacar teddy_riner aleksandr_karelin yuzuru_hanyu lindsey_vonn""".split())
# Karma dövüş kategorisindeki küçük dal sporcuları
SMALL_KEYS = set("mijain_lopez kaori_icho yasuhiro_yamashita ryoko_tani tadahiro_nomura steven_lopez".split())
TURKISH = set("""alpay_ozalan arif_erdem baris_alper_yilmaz bulent_korkmaz emre_belozoglu feyyaz_ucar hami_mandirali
kerem_akturkoglu lefter_kucukandonyadis mert_gunok metin_oktay ogun_temizkanoglu oguz_cetin ridvan_dilmen
rustu_recber semih_kilicsoy senol_gunes sergen_yalcin tugay_kerimoglu ugurcan_cakir volkan_demirel ilkay_gundogan
caglar_soyuncu eren_elmali ismail_yuksek mert_muldur orkun_kokcu salih_ozcan yunus_akgun fatih_akyel hakan_sukur hakan_unsal
recep_cetin riza_calimbay selcuk_inan servet_cetin umit_karan burak_yilmaz omer_catkic mustafa_denizli
ramil_guliyev yasemin_can elvan_abeylegesse alperen_sengun cedi_osman hidayet_turkoglu ibrahim_kutluay mehmet_okur
buse_naz_cakiroglu busenaz_surmeneli hamza_yerlikaya taha_akgul riza_kayaalp yasemin_adar_yigit servet_tazegul
cem_bolukbasi kenan_sofuoglu toprak_razgatlioglu emre_sakci kuzey_tuncelli merve_tuncel cagla_buyukakcay marsel_ilhan
zeynep_sonmez aziz_sancar cahit_arf ajda_pekkan baris_manco duman ezhel ferdi_tayfur manga mor_ve_otesi sezen_aksu tarkan
allame cakal ceza contra fuat_ergin killa_hakan lvbel_c5 norm_ender sagopa_kajmer saniser sansar_salvo
ezel_bayraktar_ezel erdal_bakkal_leyla_ile_mecnun burhan_altintop_avrupa_yakasi""".split())


def photo_allowed(cid, key):
    """Bu öğede gerçek kişi fotoğrafı kullanılabilir mi?"""
    if key in UNCLEAR or key in TURKISH or key in SMALL_KEYS or (cid in SMALL_SPORTS and key not in FAMOUS):
        return False
    if PEOPLE_PHOTOS:
        return True
    return cid not in MAP2 and (cid not in PEOPLE or (cid == "scientists" and key not in RECENT_SCIENTISTS))
