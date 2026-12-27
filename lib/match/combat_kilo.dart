part of 'combat_match.dart';

/// Dövüşçülerin yaklaşık maç kilosu (kg). Siklet farkı vuruşu, dayanmayı ve
/// atmayı değiştirir: hafif siklet ağır sikletin karşısında zayıf kalır.
final Map<String, double> _kilos = {
  for (final p in _kiloList.split(RegExp(r'\s+')))
    if (p.contains(':')) p.split(':').first: double.parse(p.split(':').last),
};

/// Kilosu bilinmeyen dövüşçü gücüne ve çevikliğine göre tartılır.
double fighterKilo(Item? f) {
  if (f == null) return 75;
  final v = f.scores.values.toList();
  return _kilos[f.id.split('.').last] ?? (75 + ((v.isEmpty ? 5 : v[0]) - (v.length > 1 ? v[1] : 5)) * 6).clamp(52, 115).toDouble();
}

/// Siklet adı ve kilosu, ör. "AĞIR SİKLET · 100 kg".
String fighterClass(Item f) {
  final k = fighterKilo(f);
  return '${k <= 66 ? L('HAFİF SİKLET') : (k <= 86 ? L('ORTA SİKLET') : L('AĞIR SİKLET'))} · ${k.round()} kg';
}

const _kiloList = '''
mike_tyson:100 muhammad_ali:97 floyd_mayweather_jr:67 manny_pacquiao:66 sugar_ray_robinson:70 joe_louis:95
rocky_marciano:85 canelo_alvarez:76 oleksandr_usyk:100 vasyl_lomachenko:61 busenaz_surmeneli:66 buse_naz_cakiroglu:50
joe_frazier:93 george_foreman:100 lennox_lewis:111 wladimir_klitschko:109 evander_holyfield:97 tyson_fury:121
naoya_inoue:55 terence_crawford:67 sugar_ray_leonard:67 marvin_hagler:72 jack_dempsey:85 jack_johnson:90
larry_holmes:96 julio_cesar_chavez:62 roberto_duran:64 thomas_hearns:70 oscar_de_la_hoya:68 bernard_hopkins:76
roy_jones_jr:78 pernell_whitaker:64 gennady_golovkin:73 anthony_joshua:111 deontay_wilder:100 vitali_klitschko:112
archie_moore:80 henry_armstrong:63 willie_pep:57 claressa_shields:75 katie_taylor:61 sinan_samil_sam:105
ricky_hatton:64 naseem_hamed:57 khabib_nurmagomedov:70 conor_mcgregor:70 jon_jones:98 georges_st_pierre:77
anderson_silva:84 israel_adesanya:84 alex_pereira:93 islam_makhachev:70 kamaru_usman:77 amanda_nunes:61
ronda_rousey:61 fedor_emelianenko:106 daniel_cormier:102 stipe_miocic:109 francis_ngannou:117 max_holloway:66
dustin_poirier:70 alexander_volkanovski:66 demetrious_johnson:57 valentina_shevchenko:57 charles_oliveira:70 henry_cejudo:60
cain_velasquez:109 brock_lesnar:120 chuck_liddell:93 randy_couture:100 b_j_penn:72 jose_aldo:65
khamzat_chimaev:82 tom_aspinall:116 ilia_topuria:67 leon_edwards:77 jiri_prochazka:93 zhang_weili:52
rose_namajunas:54 joanna_jedrzejczyk:52 holly_holm:61 nate_diaz:73 tony_ferguson:70 justin_gaethje:70
sean_o_malley:61 mirko_cro_cop:103 royce_gracie:80 merab_dvalishvili:61 aleksandr_karelin:130 hamza_yerlikaya:84
taha_akgul:125 riza_kayaalp:130 yasemin_adar_yigit:76 yasar_dogu:73 hamit_kaplan:110 ahmet_ayik:97
mithat_bayrak:73 gazanfer_bilge:62 nasuh_akar:57 celal_atik:70 mahmut_atalay:78 ramazan_sahin:66
recep_kara:120 mijain_lopez:130 buvaisar_saitiev:74 jordan_burroughs:74 kaori_icho:60 saori_yoshida:54
abdulrashid_sadulaev:97 dan_gable:68 yasar_erkan:61 mustafa_dagistanli:60 hasan_gemici:52 bayram_sit:62
ismet_atli:87 muzahir_sille:62 tevfik_kis:87 ahmet_bilek:52 mehmet_oktav:62 ahmet_kirecci:95
selcuk_cebi:74 metehan_basar:85 soner_demirtas:74 kurtdereli_mehmet_pehlivan:125 koca_yusuf:135 bruce_baumgartner:125
john_smith:62 kyle_snyder:97 helen_maroulis:55 gable_steveson:120 ivar_johansson:82 teddy_riner:135
yasuhiro_yamashita:127 tadahiro_nomura:60 ryoko_tani:48 kayla_harrison:78 shohei_ono:73 hitoshi_saito:140
david_douillet:125 ilias_iliadis:90 hifumi_abe:66 uta_abe:52 clarisse_agbegnenou:63 majlinda_kelmendi:52
peter_seisenbacher:86 anton_geesink:115 kosei_inoue:100 lukas_krpalek:110 jigoro_kano:60 daria_bilodid:52
aaron_wolf:100 masato_uchishiba:66 keiji_suzuki:105 satoshi_ishii:118 naohisa_takato:60 takanori_nagase:81
rafaela_silva:57 mayra_aguiar:78 distria_krasniqi:50 nora_gjakova:57 lasha_bekauri:90 beslan_mudranov:60
khasan_khalmurzaev:81 fabio_basile:66 kaori_matsumoto:57 mashu_baker:90 akira_sone:105 chizuru_arai:70
idalys_ortiz:110 driulis_gonzalez:57 robert_van_de_walle:95 wilhelm_ruska:110 hidehiko_yoshida:80 servet_tazegul:68
steven_lopez:78 hadi_saei:72 jade_jones:57 wu_jingyu:49 hwang_kyung_seon:67 moon_dae_sung:92
nur_tatar:67 bahri_tanrikulu:80 azize_tanrikulu:57 hatice_kubra_ilgun:57 zheng_shuyin:73 ahmad_abughaush:68
vito_dell_aquila:58 cheick_sallah_cisse:80 ulugbek_rashitov:66 lee_dae_hoon:65 chen_shih_hsin:49 joel_gonzalez:60
anastasija_zolotic:57 milica_mandic:73 bianca_walkden:73 kim_so_hui:49 oh_hye_ri:67 panipak_wongpattanakit:49
matea_jelic:67 maksim_khramtsov:80 vladislav_larin:90 sebastian_crismanich:80 carlo_molfetta:87 kim_kyong_hun:84
pascal_gentil:95 sarah_stevenson:67 angel_matos:82 zhao_shuai:65 chen_zhong:72 mark_lopez:70
diana_lopez:57 rohullah_nikpai:63 aaron_cook:78 lutalo_muhammad:80
''';
