import 'dart:math';

import 'package:flutter/material.dart';

import 'solid3d.dart';
import 'view3d.dart';

/// Dövüşen hayvanın gövde tipi.
enum BeastShape { quad, ape, serpent, lizard, bird, fish, octo, jelly, bug, rex, sauropod, brute, frog, turtle, snail }

/// Hayvanın görünüşü: gövde tipi, renkler, ölçüler ve ayırt edici parçalar.
class BeastLook {
  const BeastLook(this.shape, this.c, this.b, {this.a = const Color(0xFF1B1713), this.size = 1, this.l = 1, this.g = 1, this.h = 1, this.head = 1, this.f = ''});
  final BeastShape shape;

  /// Aynı hayvanın [k] kat boylusu: oranlar değişmez.
  BeastLook scaled(double k) => BeastLook(shape, c, b, a: a, size: size * k, l: l, g: g, h: h, head: head, f: f);

  /// Gövde, karın ve ayrıntı (yele, çizgi, benek, boynuz ucu) rengi.
  final Color c, b, a;

  /// Boy; gövde uzunluğu, kalınlığı, bacak boyu ve baş çarpanları.
  final double size, l, g, h, head;

  /// Boşlukla ayrılmış ayrıntılar: mane trunk tusk horn bull ram stripe spot hump…
  final String f;
  bool has(String k) => ' $f '.contains(' $k ');

  bool get swims => shape == BeastShape.fish || shape == BeastShape.octo || shape == BeastShape.jelly;
  bool get flies => shape == BeastShape.bird && !has('walk') || has('fly');

  /// Yerdeki yarı uzunluğu (dünya birimi): menzil buna göre.
  double get reach => size * switch (shape) {
    BeastShape.sauropod => 2.6,
    BeastShape.fish => 2.1 * l,
    BeastShape.serpent || BeastShape.brute || BeastShape.ape => 1.5,
    BeastShape.lizard => 2.1,
    BeastShape.rex => 2.0,
    _ => 1.75 * l,
  };

  static final _cache = <String, BeastLook>{};

  /// [id] kartın kimliği (kategori ön eki olmadan).
  static BeastLook of(String id) => _cache.putIfAbsent(id, () {
    for (final (keys, look) in _table) {
      if (keys.split(' ').any(id.contains)) return look;
    }
    return const BeastLook(BeastShape.quad, Color(0xFF9A7A55), Color(0xFFD8C4A0));
  });
}

const _k = Color(0xFF1C1B20), _w = Color(0xFFF1EEE6), _grey = Color(0xFF8B8F98), _brown = Color(0xFF6B4528);
const _red = Color(0xFFC8372D), _navy = Color(0xFF3B5674), _bone = Color(0xFFF3E7C8);
const _q = BeastShape.quad, _z = BeastShape.lizard, _s = BeastShape.serpent, _bd = BeastShape.bird, _fs = BeastShape.fish, _bg = BeastShape.bug, _rx = BeastShape.rex;

/// Sıra önemli: özel adlar genel adlardan önce gelir.
const _table = <(String, BeastLook)>[
  // Mitolojik
  ('kerberos', BeastLook(_q, Color(0xFF2B2328), Color(0xFF5A3030), a: Color(0xFFFF6A2A), size: 1.35, g: 1.1, f: 'dog threeheads glow')),
  ('fenrir', BeastLook(_q, Color(0xFF59616E), Color(0xFFAEB6C2), a: Color(0xFF9FE8FF), size: 1.45, g: 1.05, f: 'dog fur glow')),
  ('kitsune', BeastLook(_q, Color(0xFFF0E6DA), _w, a: _red, size: 1.0, f: 'dog fox ninetails glow')),
  ('sfenks', BeastLook(_q, Color(0xFFD9B25E), Color(0xFFF2DCA0), a: Color(0xFF2A5DA8), size: 1.4, f: 'nemes wings')),
  ('grifon', BeastLook(_q, Color(0xFFC08A45), Color(0xFFF2E8D0), a: Color(0xFF7A4A20), size: 1.35, f: 'beak wings')),
  ('pegasus', BeastLook(_q, Color(0xFFF4F4F6), _w, a: Color(0xFFCFD8E6), size: 1.3, h: 1.4, f: 'horse wings')),
  ('tulpar', BeastLook(_q, Color(0xFF6A4630), Color(0xFF8A6244), a: Color(0xFF231A16), size: 1.35, h: 1.4, f: 'horse wings')),
  ('tek_boynuz', BeastLook(_q, Color(0xFFF7F2F8), _w, a: Color(0xFFE79AD0), size: 1.25, h: 1.4, f: 'horse unicorn')),
  ('kentaur', BeastLook(_q, Color(0xFF8A5A34), Color(0xFFB98A5C), a: Color(0xFF2A1B12), size: 1.35, h: 1.35, f: 'horse centaur')),
  ('behemot', BeastLook(_q, Color(0xFF5B5F52), Color(0xFF8A8C78), a: _bone, size: 1.7, g: 1.55, f: 'heavy bull tusk')),
  ('genbu', BeastLook(BeastShape.turtle, Color(0xFF3E5E48), Color(0xFF7FA06A), a: Color(0xFF20342B), size: 1.5, f: 'glow')),
  ('ejderha', BeastLook(_z, Color(0xFFB2332A), Color(0xFFE8B45A), a: Color(0xFF4A1210), size: 1.6, g: 1.35, h: 1.8, f: 'dragon wings bull spine glow')),
  ('leviathan', BeastLook(_s, Color(0xFF23566E), Color(0xFF8FD0C8), a: Color(0xFF7FF0E0), size: 1.6, f: 'dragon spine glow')),
  ('hidra', BeastLook(_z, Color(0xFF3F7350), Color(0xFFC9D28A), a: Color(0xFF1E3B2A), size: 1.5, g: 1.4, h: 1.4, f: 'manyheads spine')),
  ('basilisk', BeastLook(_s, Color(0xFF56702E), Color(0xFFD9CE8A), a: Color(0xFFF2D43A), size: 1.4, f: 'crown glow')),
  ('sahmeran', BeastLook(_s, Color(0xFF2F8F7A), Color(0xFFF2C94C), a: Color(0xFFD0408A), size: 1.35, f: 'woman crown')),
  ('kraken', BeastLook(BeastShape.octo, Color(0xFF7A2F4A), Color(0xFFE08A9A), size: 1.65, f: 'glow')),
  ('simsek_kusu', BeastLook(_bd, Color(0xFF2F4F8A), Color(0xFFFFE36A), a: Color(0xFFFFD43A), size: 1.45, f: 'glow')),
  ('zumrudu simurg', BeastLook(_bd, Color(0xFF1F9A7A), Color(0xFFF2C94C), a: Color(0xFFB03A8A), size: 1.45, f: 'longtail crest glow')),
  ('anka', BeastLook(_bd, Color(0xFFE2512A), Color(0xFFFFC53A), a: Color(0xFFFFE27A), size: 1.4, f: 'longtail crest glow')),
  ('umay', BeastLook(_bd, Color(0xFFF4EFE2), Color(0xFFE8B94A), a: Color(0xFF5DA9E9), size: 1.35, f: 'longtail crest glow')),
  ('harpi_kartali', BeastLook(_bd, Color(0xFF4A505C), Color(0xFFEDEBE4), a: Color(0xFF23262D), size: 1.2, f: 'crest')),
  ('minotor', BeastLook(BeastShape.brute, Color(0xFF7A4A2C), Color(0xFFA56E44), a: _bone, size: 1.4, g: 1.25, f: 'bull snout belt')),
  ('tepegoz', BeastLook(BeastShape.brute, Color(0xFFB98A66), Color(0xFFD9B08A), a: Color(0xFF6A4A30), size: 1.55, g: 1.25, f: 'cyclops belt club')),
  ('golem', BeastLook(BeastShape.brute, Color(0xFF7C8088), Color(0xFF9CA2AC), a: Color(0xFF6BE3FF), size: 1.5, g: 1.45, f: 'stone glow')),
  ('yeti', BeastLook(BeastShape.brute, Color(0xFFE9EFF5), Color(0xFFC9D6E2), a: Color(0xFF7FA6C6), size: 1.5, g: 1.35, f: 'fur')),
  ('medusa', BeastLook(BeastShape.brute, Color(0xFF7FAE7A), Color(0xFF3E6E56), a: Color(0xFF2F7A3A), size: 1.15, g: .8, f: 'snakes dress')),
  ('bansi', BeastLook(BeastShape.brute, Color(0xFFD8E6EE), Color(0xFF8FA9BC), a: Color(0xFFE9F4FA), size: 1.15, g: .75, f: 'hair dress glow')),
  ('selkie', BeastLook(BeastShape.brute, Color(0xFFE3B99A), Color(0xFF55616E), a: Color(0xFF3A2A22), size: 1.15, g: .8, f: 'hair dress')),
  ('harpi', BeastLook(BeastShape.brute, Color(0xFFD9A98A), Color(0xFF7A5A3A), a: Color(0xFF3B2A1E), size: 1.2, g: .8, f: 'hair dress wings')),
  // Dinozorlar
  ('tyranno', BeastLook(_rx, Color(0xFF7A5A34), Color(0xFFD8BC86), a: Color(0xFF3E2C18), size: 1.65, head: 1.35, f: 'stripe')),
  ('giganoto albertos', BeastLook(_rx, Color(0xFF5F6B45), Color(0xFFC9C48E), a: Color(0xFF2E3620), size: 1.6, head: 1.25, f: 'stripe')),
  ('spinos', BeastLook(_rx, Color(0xFF4E6A66), Color(0xFFD2C48E), a: Color(0xFFC0552E), size: 1.6, head: 1.15, f: 'sail')),
  ('carno', BeastLook(_rx, Color(0xFFA5482E), Color(0xFFE2B284), a: Color(0xFF4E1E14), size: 1.45, head: 1.1, f: 'horns2')),
  ('allosaurus', BeastLook(_rx, Color(0xFF8A7038), Color(0xFFE0CE94), a: Color(0xFF453518), size: 1.45, head: 1.15, f: 'stripe')),
  ('baryonyx', BeastLook(_rx, Color(0xFF4F7480), Color(0xFFCFD6BE), a: Color(0xFF24404A), size: 1.4)),
  ('dilopho', BeastLook(_rx, Color(0xFF3F7A4C), Color(0xFFDFD594), a: Color(0xFFE05A2E), size: 1.2, f: 'crest frill')),
  ('therizino', BeastLook(_rx, Color(0xFF7C6A52), Color(0xFFD7C8A6), a: Color(0xFF3A2F22), size: 1.45, head: .7, f: 'claws')),
  ('gallimimus', BeastLook(_rx, Color(0xFFB48A52), Color(0xFFEBD9AE), a: Color(0xFF54401F), size: 1.2, head: .6, f: 'longneck')),
  ('parasaur edmonto iguanodon', BeastLook(_rx, Color(0xFF5E8A5A), Color(0xFFE2D8A0), a: Color(0xFFCB6A34), size: 1.45, g: 1.2, head: .95, f: 'duck crestback')),
  ('pachy', BeastLook(_rx, Color(0xFF7E7442), Color(0xFFE0D2A0), a: Color(0xFFC8864A), size: 1.2, head: .85, f: 'dome')),
  ('velociraptor deinonychus utahraptor', BeastLook(_rx, Color(0xFF9A6636), Color(0xFFEAD2A0), a: Color(0xFF2E3E54), size: 1.12, head: .9, f: 'feather stripe')),
  ('compsog', BeastLook(_rx, Color(0xFF5E9A4A), Color(0xFFE8E2A4), a: Color(0xFF2B4C22), size: .85, head: .85, f: 'stripe')),
  ('microraptor', BeastLook(_bd, Color(0xFF2A3350), Color(0xFF7FA0D8), a: Color(0xFF15192A), size: .9, f: 'longtail toothy')),
  ('pterano', BeastLook(_bd, Color(0xFF9A7448), Color(0xFFE8D2A2), a: Color(0xFFD0522E), size: 1.4, f: 'membrane crestback bigbill')),
  ('mosasaurus', BeastLook(_fs, Color(0xFF2F5566), Color(0xFFD5DEC8), a: Color(0xFF18323E), size: 1.6, l: 1.25, f: 'toothy flippers')),
  ('tricera', BeastLook(_q, Color(0xFF8A7A54), Color(0xFFD6C79A), a: Color(0xFFC05A34), size: 1.5, g: 1.35, h: .95, f: 'heavy trike')),
  ('styraco', BeastLook(_q, Color(0xFFA06A40), Color(0xFFE2C598), a: Color(0xFF5E2E1C), size: 1.4, g: 1.3, h: .95, f: 'heavy trike spikes')),
  ('ankylo', BeastLook(_q, Color(0xFF7D6C48), Color(0xFFD2C08E), a: Color(0xFF453A24), size: 1.35, g: 1.5, h: .7, f: 'heavy armor clubtail')),
  ('stegosaurus kentro', BeastLook(_q, Color(0xFF5F7A48), Color(0xFFD5D09A), a: Color(0xFFD2622E), size: 1.45, g: 1.25, h: .95, head: .7, f: 'heavy plates spiketail')),
  ('brachio argentino diplodocus apatosaurus', BeastLook(BeastShape.sauropod, Color(0xFF76876A), Color(0xFFD8D6B0), a: Color(0xFF45523E), size: 1.45)),
  // Böcekler ve zehirliler
  ('orumcegi orumcek', BeastLook(_bg, Color(0xFF4A3426), Color(0xFF7A5638), a: _red, size: 1.05, f: 'spider')),
  ('akrep', BeastLook(_bg, Color(0xFFC9A03E), Color(0xFFE6C878), a: Color(0xFF6A4A14), size: 1.1, f: 'scorpion')),
  ('peygamber', BeastLook(_bg, Color(0xFF6DB04A), Color(0xFFB8DE84), a: Color(0xFFE88AB0), size: 1.15, f: 'mantis thin')),
  ('gergedan_boceg geyik_boceg', BeastLook(_bg, Color(0xFF4A2B1C), Color(0xFF7A4A2C), a: Color(0xFF1E120C), size: 1.2, f: 'beetle hornbug')),
  ('goliath', BeastLook(_bg, Color(0xFF2C2420), Color(0xFFE8E0D0), a: Color(0xFFF2EEE4), size: 1.25, f: 'beetle')),
  ('ugur_boc', BeastLook(_bg, Color(0xFFD7322A), _k, a: _k, size: 1.0, f: 'beetle spot')),
  ('ates_boc', BeastLook(_bg, Color(0xFF3A2E28), Color(0xFFE8F26A), a: Color(0xFFE8602A), size: .95, f: 'beetle glowtail')),
  ('bok_boc diski bombard hamam su_boceg kaplan_boceg', BeastLook(_bg, Color(0xFF33383F), Color(0xFF6A5A3A), a: Color(0xFFD08A34), size: 1.05, f: 'beetle')),
  ('sivri tse_tse kum_sinegi', BeastLook(_bg, Color(0xFF5A4E46), Color(0xFFB8A898), a: Color(0xFF9C2E2A), size: .95, f: 'fly winged thin proboscis')),
  ('yusufcuk', BeastLook(_bg, Color(0xFF2A8FB0), Color(0xFF9FE0EC), a: Color(0xFF173E4E), size: 1.1, f: 'fly winged dragonfly thin')),
  ('kelebek', BeastLook(_bg, Color(0xFF2A2020), Color(0xFFE8842A), a: Color(0xFFE8842A), size: 1.1, f: 'fly butterfly thin')),
  ('arisi esek_ari', BeastLook(_bg, Color(0xFFF0B22A), Color(0xFF2A1E14), a: _k, size: 1.05, f: 'fly winged bee stinger')),
  ('karinca termit', BeastLook(_bg, Color(0xFF9A3E22), Color(0xFFC4663A), a: Color(0xFF3A1810), size: 1.05, f: 'ant thin')),
  ('cekirge agustos', BeastLook(_bg, Color(0xFF7CA04A), Color(0xFFCADB92), a: Color(0xFF4A5E28), size: 1.1, f: 'hopper')),
  ('degnek', BeastLook(_bg, Color(0xFF7A6240), Color(0xFFA98C5E), size: 1.2, f: 'thin hopper')),
  ('tirtil ipek', BeastLook(BeastShape.snail, Color(0xFF8CC04A), Color(0xFFE6E89A), a: Color(0xFFE05A2E), size: 1.05, f: 'worm')),
  ('salyangoz', BeastLook(BeastShape.snail, Color(0xFFD8B890), Color(0xFFF0DEC0), a: Color(0xFF9A5A2E), size: 1.05)),
  ('kurbaga', BeastLook(BeastShape.frog, Color(0xFFF2B71E), Color(0xFFFFE07A), a: _k, size: 1.0, f: 'spot')),
  // Deniz
  ('denizanasi', BeastLook(BeastShape.jelly, Color(0xFF9FD2F0), Color(0xFFE6A6DC), a: Color(0xFFF6F2FF), size: 1.2, f: 'glow')),
  ('mavi_halkali', BeastLook(BeastShape.octo, Color(0xFFE0B64A), Color(0xFFF2DC9A), a: Color(0xFF2E7BE8), size: 1.0, f: 'rings')),
  ('ahtapot murekkep kalamar sepya', BeastLook(BeastShape.octo, Color(0xFFB2472F), Color(0xFFF0B29A), size: 1.25)),
  ('tas_baligi', BeastLook(_fs, Color(0xFF6E5A46), Color(0xFFA88E6E), a: Color(0xFF3E3024), size: 1.0, l: .8, g: 1.25, f: 'spiny')),
  ('beyaz_kopek boga_kopek kopek_bal', BeastLook(_fs, Color(0xFF7A8996), _w, a: Color(0xFF4C5964), size: 1.45, l: 1.1, f: 'shark toothy')),
  ('orka', BeastLook(_fs, Color(0xFF17191F), _w, a: _w, size: 1.6, l: 1.1, g: 1.2, f: 'shark whale toothy orca')),
  ('yunus', BeastLook(_fs, Color(0xFF7D9AB4), Color(0xFFE4ECF2), a: Color(0xFF55708A), size: 1.15, f: 'shark whale snoutf')),
  ('japon_bal', BeastLook(_fs, Color(0xFFF28A2A), Color(0xFFFFD9A0), a: Color(0xFFE8602A), size: .9, l: .8, g: 1.2, f: 'fancy')),
  ('beta lepistes', BeastLook(_fs, Color(0xFF3A56C8), Color(0xFF8FA6F0), a: Color(0xFFD0386A), size: .85, l: .8, f: 'fancy')),
  ('bali', BeastLook(_fs, _navy, Color(0xFFD6E2EC), size: 1.1)),
  // Sürüngen
  ('timsah aligator', BeastLook(_z, Color(0xFF566B3A), Color(0xFFD8D0A0), a: Color(0xFF2F3C20), size: 1.45, g: 1.15, f: 'croc spine')),
  ('komodo', BeastLook(_z, Color(0xFF6E6A52), Color(0xFFB5AC88), a: Color(0xFF3E3C2C), size: 1.25, f: 'tongue')),
  ('sakalli_ejder', BeastLook(_z, Color(0xFFC99A54), Color(0xFFF0DCAC), a: Color(0xFF7A5424), size: .95, f: 'beard spine')),
  ('geko', BeastLook(_z, Color(0xFFE2C04E), Color(0xFFF6EDC0), a: _k, size: .9, f: 'spot')),
  ('kral_kobra', BeastLook(_s, Color(0xFF5E5A2E), Color(0xFFE0D292), a: Color(0xFF2A2814), size: 1.2, f: 'hood bands')),
  ('anakonda', BeastLook(_s, Color(0xFF55683A), Color(0xFFD9CC82), a: Color(0xFF1E2614), size: 1.45, f: 'spot thick')),
  ('taipan', BeastLook(_s, Color(0xFF9A7A3E), Color(0xFFF0DDA2), a: Color(0xFF3E2E16), size: 1.15)),
  ('mamba', BeastLook(_s, Color(0xFF4E5658), Color(0xFFB9BFB6), a: Color(0xFF15181A), size: 1.2)),
  ('engeregi yilan', BeastLook(_s, Color(0xFFB08A52), Color(0xFFE8D6A8), a: Color(0xFF4E3318), size: 1.1, f: 'bands thick')),
  ('kaplumbaga', BeastLook(BeastShape.turtle, Color(0xFF6E8A46), Color(0xFFD6CB8E), a: Color(0xFF6A4A2A), size: 1.05)),
  // Kuşlar
  ('kartal', BeastLook(_bd, Color(0xFF5A3C22), Color(0xFFF1E9DA), a: Color(0xFF2E1E12), size: 1.15)),
  ('penguen', BeastLook(_bd, Color(0xFF22262E), _w, a: Color(0xFFF2A72E), size: 1.05, g: 1.2, f: 'walk penguin')),
  ('ordek', BeastLook(_bd, Color(0xFFF6D34A), Color(0xFFFFE98A), a: Color(0xFFF2872E), size: .85, f: 'walk duckbill')),
  ('baykus', BeastLook(_bd, Color(0xFF9A8468), Color(0xFFEDE2CC), a: Color(0xFF5E4A36), size: .95, g: 1.25, f: 'owl')),
  ('muhabbet', BeastLook(_bd, Color(0xFF4AB04A), Color(0xFFF6E04A), a: Color(0xFF2A5EB0), size: .85)),
  ('jako', BeastLook(_bd, Color(0xFF8E959E), Color(0xFFC6CCD2), a: _red, size: .95)),
  ('sultan_pap kanarya', BeastLook(_bd, Color(0xFFF4DA4A), Color(0xFFFFF2B0), a: Color(0xFFF08A3A), size: .85, f: 'crest')),
  ('kolibri', BeastLook(_bd, Color(0xFF1FA27A), Color(0xFFE8F2E4), a: Color(0xFFC8385A), size: .8, f: 'bigbill')),
  // Memeliler
  ('fil', BeastLook(_q, Color(0xFF8A8D95), Color(0xFFA6A9B0), a: _bone, size: 1.75, g: 1.45, h: 1.3, f: 'heavy trunk tusk')),
  ('gergedan', BeastLook(_q, Color(0xFF85837C), Color(0xFFA5A298), a: _bone, size: 1.5, g: 1.4, h: .95, f: 'heavy rhino')),
  ('su_aygiri', BeastLook(_q, Color(0xFF80606A), Color(0xFFD09C9A), a: _bone, size: 1.45, g: 1.55, h: .7, head: 1.35, f: 'heavy wide')),
  ('mors', BeastLook(_q, Color(0xFF8E5F46), Color(0xFFB98766), a: _bone, size: 1.35, g: 1.5, h: .35, f: 'heavy tusk seal')),
  ('fok', BeastLook(_q, Color(0xFFDDE2E6), _w, a: _grey, size: .95, g: 1.35, h: .3, f: 'seal')),
  ('goril', BeastLook(BeastShape.ape, Color(0xFF2B2B30), Color(0xFF55555C), a: Color(0xFF1A1A1E), size: 1.35, g: 1.25)),
  ('kutup_ayisi', BeastLook(_q, Color(0xFFF1EFE6), _w, a: _k, size: 1.5, g: 1.3, f: 'bear fur')),
  ('boz_ayi', BeastLook(_q, Color(0xFF6E4629), Color(0xFF946540), a: _k, size: 1.5, g: 1.35, f: 'bear fur hump')),
  ('kirmizi_panda', BeastLook(_q, Color(0xFFB4502A), Color(0xFF2E1C16), a: _w, size: .95, g: 1.15, h: .8, f: 'bear fur ringtail')),
  ('panda', BeastLook(_q, Color(0xFFF2F0EA), _k, a: _k, size: 1.3, g: 1.4, f: 'bear panda')),
  ('koala tembel', BeastLook(_q, Color(0xFF9A9CA2), Color(0xFFDADCDF), a: _k, size: 1.0, g: 1.25, h: .8, f: 'bear bigears')),
  ('kaplan', BeastLook(_q, Color(0xFFE0842E), Color(0xFFF6E8D2), a: _k, size: 1.35, g: 1.05, f: 'cat stripe')),
  ('aslan', BeastLook(_q, Color(0xFFCB9A50), Color(0xFFEBD3A0), a: Color(0xFF6E3E1C), size: 1.35, g: 1.05, f: 'cat mane')),
  ('jaguar leopar', BeastLook(_q, Color(0xFFDDA548), Color(0xFFF4E3BE), a: _k, size: 1.2, f: 'cat spot')),
  ('sirtlan', BeastLook(_q, Color(0xFFA08A62), Color(0xFFC9B68C), a: Color(0xFF3A2C1E), size: 1.15, f: 'dog spot hump')),
  ('tekir british', BeastLook(_q, Color(0xFF8B8478), Color(0xFFD6CFC2), a: Color(0xFF3A352E), size: .9, f: 'cat stripe')),
  ('kedi', BeastLook(_q, Color(0xFFF0E6D6), _w, a: Color(0xFFC98A4A), size: .9, f: 'cat fur')),
  ('kurt', BeastLook(_q, Color(0xFF6E737C), Color(0xFFC6CAD0), a: Color(0xFF34383F), size: 1.15, f: 'dog fur')),
  ('kangal', BeastLook(_q, Color(0xFFD7B988), Color(0xFFF1E3C6), a: _k, size: 1.2, g: 1.1, f: 'dog mask')),
  ('pug', BeastLook(_q, Color(0xFFD8BC8E), Color(0xFFEBD8B4), a: _k, size: .85, g: 1.3, h: .8, f: 'dog mask')),
  ('beagle corgi', BeastLook(_q, Color(0xFFC07A3A), _w, a: Color(0xFF3A2618), size: .9, h: .75, f: 'dog')),
  ('collie', BeastLook(_q, _k, _w, a: _w, size: 1.0, f: 'dog fur')),
  ('golden retriever labrador pomeranian', BeastLook(_q, Color(0xFFDDAA5A), Color(0xFFF2D9A6), a: _k, size: 1.0, f: 'dog fur')),
  ('fenek tilki', BeastLook(_q, Color(0xFFE3BE86), Color(0xFFF8EBD2), a: _k, size: .9, f: 'dog fox bigears')),
  ('bizon yak', BeastLook(_q, Color(0xFF50341F), Color(0xFF6E4A2E), a: _bone, size: 1.45, g: 1.4, f: 'heavy bull hump fur')),
  ('okuz gaur manda', BeastLook(_q, Color(0xFF3A2C26), Color(0xFF6A5244), a: _bone, size: 1.4, g: 1.35, f: 'heavy bull hump')),
  ('domuz gine', BeastLook(_q, Color(0xFF5A4638), Color(0xFF8A7058), a: _bone, size: 1.1, g: 1.2, h: .8, f: 'heavy boar tusk')),
  ('deve', BeastLook(_q, Color(0xFFC79A5E), Color(0xFFE2C494), a: _brown, size: 1.4, h: 1.5, f: 'horse camel')),
  ('alpaka lama', BeastLook(_q, Color(0xFFEADBC2), Color(0xFFF6EDDC), a: _brown, size: 1.05, g: 1.2, h: 1.2, f: 'horse fur')),
  ('kuzu', BeastLook(_q, Color(0xFFF2EEE4), _w, a: _k, size: .9, g: 1.3, f: 'wool')),
  ('sincap', BeastLook(_q, Color(0xFFB4602C), Color(0xFFF4E3C8), a: _brown, size: .85, h: .7, f: 'fox bigtail')),
  ('tavsan cincilla chinchilla quokka kapibara', BeastLook(_q, Color(0xFFB9A48A), Color(0xFFEDE3D2), a: Color(0xFFE8A6A6), size: .9, g: 1.2, h: .7, f: 'rabbit')),
  ('kirpi', BeastLook(_q, Color(0xFF7C6248), Color(0xFFEBD8B6), a: Color(0xFF3E2E20), size: .85, g: 1.3, h: .5, f: 'quills')),
  ('hamster gelincik samur planor', BeastLook(_q, Color(0xFFC08A54), Color(0xFFF4E6CE), a: _brown, size: .85, g: 1.15, h: .5, f: 'bigears')),
  ('aksolotl', BeastLook(_z, Color(0xFFF2B6C0), Color(0xFFFBE0E2), a: Color(0xFFD8507A), size: .95, f: 'gills')),
];

/// Bir karede hayvanın duruşu; dövüş bunları doldurur.
class BeastPose {
  /// Yürüyüş ritmi (radyan), yürüyüş miktarı 0..1 ve genel saat.
  double gait = 0, walk = 0, t = 0;

  /// Isırma/uzanma, ağız açıklığı, şaha kalkma, kuyruk savurma (0..1).
  double bite = 0, jaw = 0, rear = 0, swipe = 0;

  /// Yana devrilme 0..1, yerden yükseklik, darbe parlaması, büzülme.
  double roll = 0, z = 0, flash = 0, crouch = 0;
  Color? tint;
}

typedef _P = (double, double, double);

/// Hayvanı kurar: gövde (x sağ, f ileri, z yukarı) halkalı tüplerden örülür.
void paintBeast(Canvas canvas, Cam3D cam, Offset p, double heading, BeastLook k, BeastPose o) {
  cam.decal(canvas, p, () {
    canvas.save();
    canvas.rotate(heading);
    final r = k.reach * groundRes, s = 1 - (o.z / 9).clamp(0.0, .6);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.1 * s, height: r * 1.1 * s * k.g), Paint()..color = const Color(0x55000000));
    canvas.restore();
  }, z: .03);
  final m = Mesh3D(cam);
  _Beast(Solid3D(m, p, heading, k.size * .78, z0: o.z + o.roll.abs() * k.size * .55 * k.g, roll: o.roll * 1.5), k, o).build();
  m.flush(canvas);
}

class _Beast {
  _Beast(this.s, this.k, this.o);
  final Solid3D s;
  final BeastLook k;
  final BeastPose o;

  /// Gövdenin öne-arkaya eğimi: [_pf],[_pz] çevresinde.
  double _pit = 0, _pf = 0, _pz = 0;

  P3 _b(_P q) {
    if (_pit == 0) return (q.$1, -q.$2, q.$3);
    final df = q.$2 - _pf, dz = q.$3 - _pz, c = cos(_pit), n = sin(_pit);
    return (q.$1, -(_pf + df * c - dz * n), _pz + df * n + dz * c);
  }

  Color _c(Color c) {
    if (o.tint case final t?) c = Color.lerp(c, t, .4)!;
    return o.flash > 0 ? Color.lerp(c, Colors.white, o.flash * .75)! : c;
  }

  /// Noktalardan geçen yumuşak uçlu tüp. [r] yarıçaplar, [sq] düşey oran.
  /// [belly] alt yarının rengi; [pat] (parça, dilim) deseni.
  void tube(List<_P> pts, List<double> r, Color c, {double sq = 1, Color? belly, Color? Function(int seg, int i)? pat, double bias = 0, bool pitch = true, int n = 8, bool round = true}) {
    final p = [for (final q in pts) pitch ? _b(q) : (q.$1, -q.$2, q.$3)];
    final rr = [...r];
    P3 mix(P3 a, P3 b, double t) => (a.$1 + (b.$1 - a.$1) * t, a.$2 + (b.$2 - a.$2) * t, a.$3 + (b.$3 - a.$3) * t);
    double len(P3 a, P3 b) => sqrt(pow(a.$1 - b.$1, 2) + pow(a.$2 - b.$2, 2) + pow(a.$3 - b.$3, 2));
    if (round) {
      // Uçlar yuvarlatılır.
      final a = mix(p[0], p[1], -rr[0] * .55 / max(.01, len(p[0], p[1])));
      final l = p.length - 1, b = mix(p[l], p[l - 1], -rr[l] * .55 / max(.01, len(p[l], p[l - 1])));
      p
        ..insert(0, a)
        ..add(b);
      rr
        ..insert(0, rr[0] * .55)
        ..add(rr.last * .55);
    }
    final rings = <List<P3>>[];
    P3? pu; // yan yön halkadan halkaya taşınır: bacak burkulmaz
    var flip = false;
    for (var i = 0; i < p.length; i++) {
      final a = p[max(0, i - 1)], b = p[min(p.length - 1, i + 1)];
      var d = (b.$1 - a.$1, b.$2 - a.$2, b.$3 - a.$3);
      final l = max(1e-6, sqrt(d.$1 * d.$1 + d.$2 * d.$2 + d.$3 * d.$3));
      d = (d.$1 / l, d.$2 / l, d.$3 / l);
      // Yan yön: x ekseninin tüpe dik bileşeni (dik x yoksa ileri).
      var u = pu ?? (d.$1.abs() > .92 ? (0.0, 1.0, 0.0) : (1.0, 0.0, 0.0));
      final dot = u.$1 * d.$1 + u.$2 * d.$2 + u.$3 * d.$3;
      u = (u.$1 - d.$1 * dot, u.$2 - d.$2 * dot, u.$3 - d.$3 * dot);
      final ul = max(1e-6, sqrt(u.$1 * u.$1 + u.$2 * u.$2 + u.$3 * u.$3));
      u = (u.$1 / ul, u.$2 / ul, u.$3 / ul);
      pu = u;
      var v = (d.$2 * u.$3 - d.$3 * u.$2, d.$3 * u.$1 - d.$1 * u.$3, d.$1 * u.$2 - d.$2 * u.$1);
      if (i == 0) flip = v.$3 < -.05;
      if (flip) v = (-v.$1, -v.$2, -v.$3);
      rings.add([
        for (var j = 0; j < n; j++)
          () {
            final t = (j + .5) * 2 * pi / n, cs = cos(t) * rr[i], sn = sin(t) * rr[i] * sq;
            return (p[i].$1 + u.$1 * cs + v.$1 * sn, p[i].$2 + u.$2 * cs + v.$2 * sn, p[i].$3 + u.$3 * cs + v.$3 * sn);
          }(),
      ]);
    }
    final cc = _c(c), bb = belly == null ? cc : _c(belly);
    for (var i = 0; i < p.length - 1; i++) {
      final mid = mix(p[i], p[i + 1], .5), a = rings[i], b = rings[i + 1];
      s.part(mid, () {
        if (i == 0) s.face(a, cc, mid);
        if (i == p.length - 2) s.face(b, cc, mid);
        for (var j = 0; j < n; j++) {
          final e = (j + 1) % n;
          final low = sin((j + 1) * 2 * pi / n) < -.35;
          final x = pat?.call(i, j);
          s.face([a[j], b[j], b[e], a[e]], x != null ? _c(x) : (low ? bb : cc), mid);
        }
      }, bias: bias);
    }
  }

  void ball(_P q, double r, Color c, {double bias = 0, bool pitch = true, int n = 8}) {
    final a = pitch ? _b(q) : (q.$1, -q.$2, q.$3);
    s.part(a, () => s.ball(a, r, _c(c), n: n), bias: bias);
  }

  void sheet(List<_P> f, Color c, {double bias = 0, bool pitch = true}) {
    final q = [for (final x in f) pitch ? _b(x) : (x.$1, -x.$2, x.$3)];
    var m = (0.0, 0.0, 0.0);
    for (final x in q) {
      m = (m.$1 + x.$1 / q.length, m.$2 + x.$2 / q.length, m.$3 + x.$3 / q.length);
    }
    s.part(m, () => s.sheet(q, _c(c)), bias: bias);
  }

  void spike(_P a, _P b, double r, Color c, {double bias = 0, bool pitch = true}) => tube([a, b], [r, r * .12], c, n: 6, bias: bias, pitch: pitch, round: false);

  void eyes(double x, double f, double z, double r, {Color? iris}) {
    for (final e in [-1.0, 1.0]) {
      ball((e * x, f, z), r, iris ?? (k.has('glow') ? k.a : const Color(0xFFFFD85A)), bias: .25, n: 6);
      ball((e * (x + r * .45), f + r * .5, z), r * .6, _k, bias: .4, n: 6);
    }
  }

  /// Beneklerin yeri sabit kalsın diye parça ve dilimden türetilir.
  Color? _pat(int seg, int i) {
    if (k.has('stripe') && seg.isOdd && sin((i + 1) * pi / 4) > -.4) return k.a;
    if (k.has('bands') && seg.isOdd) return k.a;
    if (k.has('spot') && (seg * 7 + i * 5 + seg * i) % 5 == 0 && sin((i + 1) * pi / 4) > -.4) return k.a;
    return null;
  }

  static List<_P> _fine(List<_P> p, int k) => [
    for (var i = 0; i < p.length - 1; i++)
      for (var j = 0; j < k; j++) (p[i].$1 + (p[i + 1].$1 - p[i].$1) * j / k, p[i].$2 + (p[i + 1].$2 - p[i].$2) * j / k, p[i].$3 + (p[i + 1].$3 - p[i].$3) * j / k),
    p.last,
  ];
  static List<double> _fineR(List<double> r, int k) => [
    for (var i = 0; i < r.length - 1; i++)
      for (var j = 0; j < k; j++) r[i] + (r[i + 1] - r[i]) * j / k,
    r.last,
  ];

  void build() {
    switch (k.shape) {
      case BeastShape.quad:
        _quad();
      case BeastShape.ape:
        _ape();
      case BeastShape.serpent:
        _serpent();
      case BeastShape.lizard:
        _lizard();
      case BeastShape.bird:
        _bird();
      case BeastShape.fish:
        _fish();
      case BeastShape.octo:
        _octo();
      case BeastShape.jelly:
        _jelly();
      case BeastShape.bug:
        _bug();
      case BeastShape.rex:
        _rex();
      case BeastShape.sauropod:
        _sauropod();
      case BeastShape.brute:
        _brute();
      case BeastShape.frog:
        _frog();
      case BeastShape.turtle:
        _turtle();
      case BeastShape.snail:
        _snail();
    }
    s.flush();
  }

  /// Bacak: kalça gövdeyle eğilir, pati yerde kalır; [lift] patiyi öne kaldırır.
  void leg(double x, double f, double z, double r, Color c, double ph, {double lift = 0, double stride = .55, double knee = .18, Color? paw, double foot = 1.15, int claws = 0}) {
    final g = sin(o.gait + ph) * o.walk, up = max(0.0, cos(o.gait + ph)) * o.walk;
    final hip = _b((x * .8, f, z)), h = (hip.$1, -hip.$2, hip.$3);
    var ft = (x, f + g * stride, .16 * r / .3 + up * z * .3);
    if (lift > 0) {
      final e = (x * .75, h.$2 + .95 + .5 * sin(o.swipe * pi), h.$3 - .15 + .65 * lift - .9 * o.swipe);
      ft = (ft.$1 + (e.$1 - ft.$1) * lift, ft.$2 + (e.$2 - ft.$2) * lift, ft.$3 + (e.$3 - ft.$3) * lift);
    }
    final kn = ((h.$1 + ft.$1) / 2 + x.sign * .04, (h.$2 + ft.$2) / 2 + knee + up * .3, (h.$3 + ft.$3) / 2 + up * .1);
    tube([h, kn, ft], [r * 1.35, r, r * .78], c, pitch: false);
    tube([(ft.$1, ft.$2 - r * .2, ft.$3), (ft.$1, ft.$2 + r * .75, ft.$3 - .02)], [r * foot * .85, r * foot * .75], paw ?? c, pitch: false, sq: .75, n: 6);
    for (var i = 0; i < claws; i++) {
      final cx = ft.$1 + (i - (claws - 1) / 2) * r * .55;
      spike((cx, ft.$2 + r * 1.1, ft.$3 - .02), (cx, ft.$2 + r * 1.75, ft.$3 - .12), r * .2, _bone, pitch: false);
    }
  }

  void _wings(double f, double z, double span, Color c, Color tip, {double beat = 9, bool membrane = false}) {
    final fl = sin(o.t * beat) * .75 + (o.z > .3 ? 0 : .35);
    for (final e in [-1.0, 1.0]) {
      final x1 = span * .5 * cos(fl * .7), z1 = z + span * .5 * sin(fl * .7) + .1, x2 = x1 + span * .55 * cos(fl), z2 = z1 + span * .55 * sin(fl);
      final a = (e * .2, f + .35, z), a2 = (e * .2, f - .9, z - .1), b = (e * x1, f + .5, z1), b2 = (e * x1, f - 1.05, z1 - .06), t = (e * x2, f - .35, z2), t2 = (e * x2 * .93, f - 1.2, z2 - .1);
      sheet([a, b, b2, a2], c);
      sheet([b, t, t2, b2], membrane ? Color.lerp(c, tip, .3)! : tip);
      tube([a, b, t], [.13, .1, .05], membrane ? tip : c, n: 6, bias: .1);
      if (!membrane) {
        for (var i = 0; i < 4; i++) {
          final u = i / 3, px = x1 + (x2 - x1) * u, pz = z1 + (z2 - z1) * u;
          sheet([(e * px, f - .9, pz - .03), (e * (px + .16), f - .9, pz - .03), (e * (px + .14), f - 1.55 + u * .2, pz - .14)], Mesh3D.shade(tip, .8));
        }
      }
    }
  }

  /// Ağız: üst ve alt çene, dişler. Döner: burun ucu.
  void _muzzle(double x, double f, double z, double len, double w, Color c, Color low, {bool teeth = true, double droop = .1, double thick = 1}) {
    final open = o.jaw * .55;
    tube([(x, f, z + .05), (x, f + len, z - droop + open * .25)], [w, w * .62], c, sq: .72 * thick, n: 8, bias: .05);
    tube([(x, f - .05, z - w * .55 - open * .15), (x, f + len * .88, z - droop - w * .55 - open * len * .8)], [w * .78, w * .45], low, sq: .45, n: 6);
    if (o.jaw > .1) sheet([(x - w * .6, f + .1, z - w * .3), (x + w * .6, f + .1, z - w * .3), (x + w * .35, f + len * .8, z - droop - w * .4 - open * len * .5), (x - w * .35, f + len * .8, z - droop - w * .4 - open * len * .5)], const Color(0xFF8E2430), bias: .02);
    if (teeth && (o.jaw > .1 || k.has('croc') || k.has('toothy'))) {
      for (final e in [-1.0, 1.0]) {
        for (final u in const [.95, .65, .35]) {
          final fx = f + len * u, tx = x + e * w * (.92 - u * .35), tz = z - droop * u + open * .25 * u - w * .3;
          spike((tx, fx, tz), (tx, fx + .02, tz - w * .55), w * .13, _w, bias: .2);
        }
      }
    }
  }

  void _quad() {
    final heavy = k.has('heavy'), cat = k.has('cat'), dog = k.has('dog') || k.has('fox'), horse = k.has('horse'), bear = k.has('bear'), seal = k.has('seal');
    final L = 1.5 * k.l, g = (heavy ? .66 : .52) * k.g * (horse ? .95 : 1), h = 1.35 * k.h * (1 - o.crouch * .3);
    final z = h + g * .35;
    _pf = -L * .75;
    _pz = h * .9;
    _pit = o.rear * (heavy ? .4 : .85) - o.crouch * .12;
    final bob = sin(o.gait * 2) * .05 * o.walk;
    final belly = k.b, c = k.c;
    // Gövde
    final spine = <_P>[(0, -L, z + bob), (0, -L * .45, z + .02), (0, L * .1, z - .02), (0, L * .62, z + .08 + bob), (0, L, z + .16 + bob)];
    final rr = [g * .82, g * .95, g * (cat || dog ? .84 : 1.05), g * (heavy ? 1.12 : 1.03), g * .78];
    final wool = k.has('wool') || k.has('quills');
    tube(_fine(spine, 3), _fineR(wool ? [for (final x in rr) x * 1.15] : rr, 3), wool && k.has('quills') ? k.a : c, belly: belly, pat: _pat, sq: 1.08);
    if (k.has('hump')) tube([(0, L * .15, z + g * .65), (0, L * .65, z + g * .85), (0, L, z + g * .5)], [g * .5, g * .75, g * .5], Mesh3D.shade(c, k.has('fur') ? .82 : .95));
    if (k.has('camel')) tube([(0, -L * .3, z + g * .7), (0, 0, z + g * 1.35), (0, L * .3, z + g * .7)], [g * .5, g * .62, g * .5], Mesh3D.shade(c, .93));
    if (k.has('fur') && !wool) {
      for (var i = 0; i < 7; i++) {
        final f = -L + L * 2 * i / 6;
        sheet([(-.08, f, z + g * .95), (.08, f, z + g * .95), (0, f - .28, z + g * 1.28)], Mesh3D.shade(k.has('hump') ? k.c : k.a == _k ? c : k.a, .85));
      }
    }
    if (k.has('quills')) {
      for (var i = 0; i < 26; i++) {
        final f = -L + L * 1.8 * ((i * 7) % 26) / 26, a = pi * (.12 + .76 * ((i * 11) % 26) / 26);
        spike((cos(a) * g, f, z + sin(a) * g * .9), (cos(a) * g * 1.8, f - .3, z + sin(a) * g * 1.85), .07, Mesh3D.shade(k.a, i.isEven ? 1.3 : 1));
      }
    }
    if (k.has('plates')) {
      for (var i = 0; i < 9; i++) {
        final u = i / 8, f = -L * 1.3 + L * 2.4 * u, hh = .25 + .85 * sin(u * pi), x = i.isEven ? .1 : -.1;
        sheet([(x, f - .24, z + g * .85), (x, f + .24, z + g * .85), (x * 1.6, f + .1, z + g * .9 + hh), (x * 1.6, f - .16, z + g * .9 + hh * .9)], k.a, bias: .1);
      }
    }
    if (k.has('armor')) {
      for (var i = 0; i < 18; i++) {
        final f = -L + L * 2 * (i ~/ 3) / 5, x = (i % 3 - 1) * g * .75;
        spike((x, f, z + g * (i % 3 == 1 ? 1.0 : .75)), (x * 1.5, f, z + g * (i % 3 == 1 ? 1.5 : 1.15)), .17, k.a);
      }
    }
    // Bacaklar
    final lr = (heavy ? .3 : (horse ? .16 : (bear ? .27 : .19))) * (cat ? 1.05 : 1), pw = horse || k.has('bull') ? _k : (k.has('panda') ? k.b : null), lc = k.has('panda') || k.has('ringtail') ? k.b : c;
    final lift = o.rear > .15 ? min(1.0, o.rear * 1.2) : 0.0;
    if (seal) {
      for (final e in [-1.0, 1.0]) {
        sheet([(e * g * .7, L * .6, z - g * .2), (e * g * .7, L * .1, z - g * .3), (e * g * 2, L * .1 + sin(o.gait + e) * .3, .08), (e * g * 1.9, L * .55 + sin(o.gait + e) * .3, .1)], Mesh3D.shade(c, .8));
        sheet([(e * .1, -L * 1.05, z), (e * g * 1.1, -L * 1.6, .25 + sin(o.gait) * .15), (e * .2, -L * 1.7, .2)], Mesh3D.shade(c, .75));
      }
    } else {
      final cl = cat || bear || dog || k.has('threeheads') ? 3 : 0;
      final foot = bear || cat ? 1.35 : (heavy ? 1.2 : 1.15);
      leg(-g * .72, -L * .78, z - g * .2, lr * 1.1, Mesh3D.shade(lc, .92), 0, paw: pw, foot: foot, knee: -.16, claws: cl);
      leg(g * .72, -L * .78, z - g * .2, lr * 1.1, Mesh3D.shade(lc, .92), pi, paw: pw, foot: foot, knee: -.16, claws: cl);
      leg(-g * .7, L * .72, z - g * .1, lr, lc, pi, lift: lift, paw: pw, foot: foot, claws: cl);
      leg(g * .7, L * .72, z - g * .1, lr, lc, 0, lift: lift, paw: pw, foot: foot, claws: cl);
    }
    // Kuyruk
    final sw = sin(o.t * 3) * .25 + o.swipe * 1.4 * sin(o.swipe * pi * 2);
    if (k.has('ninetails')) {
      for (var i = 0; i < 7; i++) {
        final a = (i - 3) * .32;
        tube([(0, -L, z + .1), (sin(a) * .8 + sw * .4, -L - .8, z + .6 + cos(a) * .4), (sin(a) * 1.5 + sw, -L - 1.3, z + 1 + cos(a) * 1.0)], [.1, .24, .1], k.c, pat: (g, i) => g > 1 ? k.a : null);
      }
    } else if (k.has('bigtail') || k.has('fox') || k.has('ringtail')) {
      tube([(0, -L, z + .1), (sw * .5, -L - .7, z + .3), (sw, -L - 1.4, z + .7)], [.13, .32, .15], k.has('ringtail') ? c : c, pat: (g, i) => (k.has('ringtail') ? g.isOdd : g > 1) ? k.a == _k ? k.b : k.a : null);
    } else if (cat || k.has('nemes')) {
      tube([(0, -L, z + .2), (sw * .5, -L - .7, z + .05), (sw, -L - 1.3, z + .35), (sw * 1.2, -L - 1.6, z + .8)], [.12, .1, .09, k.has('mane') ? .16 : .08], c, pat: (g, i) => g == 3 && k.has('mane') ? k.a : _pat(g, i));
    } else if (k.has('clubtail') || k.has('spiketail')) {
      tube([(0, -L, z), (sw * .6, -L - 1.0, z * .75), (sw * 1.4, -L - 2.0, z * .7)], [g * .6, g * .35, .12], c, belly: belly);
      if (k.has('clubtail')) ball((sw * 1.5, -L - 2.2, z * .7), .36, k.a);
      if (k.has('spiketail')) {
        for (final (e, f) in [(-1.0, 0.0), (1.0, 0.0), (-1.0, .4), (1.0, .4)]) {
          spike((sw * 1.3 + e * .08, -L - 1.9 + f, z * .72), (sw * 1.3 + e * .75, -L - 2.1 + f, z * .72 + .55), .09, _bone);
        }
      }
    } else if (horse && !k.has('camel')) {
      tube([(0, -L, z + .25), (sw * .4, -L - .45, z - .1), (sw, -L - .6, z - .9)], [.1, .19, .08], k.a);
    } else if (!seal && !k.has('rabbit') && !bear) {
      tube([(0, -L, z + .15), (sw * .4, -L - .5, z + (dog ? .3 : -.2)), (sw, -L - .9, z + (dog ? .6 : -.75))], dog ? [.13, .17, .08] : [.08, .06, .05], c);
      if (heavy && !k.has('trunk')) ball((sw, -L - .9, z - .8), .09, _k);
    } else if (!seal) {
      ball((0, -L - .15, z + .2), .2, k.has('rabbit') ? k.b : c);
    }
    if (k.has('wings')) _wings(L * .35, z + g * .7, 3.0, Mesh3D.shade(c, .96), k.has('beak') ? k.a : k.b, beat: 7);
    if (k.has('centaur')) {
      _torso(L * .85, z + .3, .85);
      return;
    }
    // Boyun ve baş
    final hd = k.head * (heavy ? .5 : (cat ? .46 : (bear ? .48 : (dog ? .4 : .36))));
    final nk = horse ? 1.15 : (heavy ? .25 : .42), nf = horse ? .55 : (heavy ? .5 : .5);
    final by = o.bite * (heavy ? .35 : .8), hz = z + .16 + nk + (heavy ? .0 : .1) - o.bite * (heavy ? .5 : .25) - o.crouch * .15 + sin(o.t * 2.2) * .02;
    final heads = k.has('threeheads') ? const [-.62, .62, 0.0] : const [0.0];
    for (final hx in heads) {
      final hf = L + nf + hd * .3 + by - hx.abs() * .35;
      tube([(hx * .3, L * .75, z + .1), (hx * .8, L + nf * .45 + by * .4, (z + hz) / 2 + .1), (hx, hf, hz)], [g * .8, hd * (horse ? .75 : 1.0), hd * .85], c, belly: belly, pat: k.has('stripe') ? (g, i) => _pat(g + 1, i) : null);
      if (k.has('mane')) {
        // Aslanın yelesi: başın çevresinde sivri tutamlar
        tube([(0, hf - .75, hz - .15), (0, hf - .25, hz - .02)], [hd * 1.55, hd * 1.45], Mesh3D.shade(k.a, 1.12), n: 12);
        for (var i = 0; i < 16; i++) {
          final a = i * pi / 8, cs = cos(a), sn = sin(a);
          for (final (d, r1) in [(-.05, 2.05), (-.5, 2.25)]) {
            sheet([(cs * hd * 1.3 - sn * .16, hf + d, hz - .06 + sn * hd * 1.3 + cs * .16), (cs * hd * 1.3 + sn * .16, hf + d, hz - .06 + sn * hd * 1.3 - cs * .16), (cs * hd * r1, hf + d - .32, hz - .08 + sn * hd * r1)], i.isEven ? k.a : Mesh3D.shade(k.a, 1.25));
          }
        }
      }
      if (horse && !k.has('camel')) {
        for (var i = 0; i < 6; i++) {
          final u = i / 5, f = L * .8 + (hf - L * .8) * u, zz = z + .35 + (hz + .3 - z - .35) * u;
          sheet([(0, f - .05, zz), (0, f + .22, zz + .1), (sin(o.t * 4 + i) * .1, f - .42, zz + .02)], k.a, bias: .1);
        }
      }
      ball((hx, hf + .02, hz + .02), hd, k.has('mask') ? c : c);
      final sn = k.has('beak')
          ? 0.0
          : horse
          ? .72
          : k.has('wide')
          ? .78
          : k.has('dog') || k.has('fox')
          ? .55
          : cat
          ? .32
          : bear
          ? .42
          : .5;
      final mf = hf + hd * .55, mc = k.has('mask') ? k.a : (cat || bear || k.has('fox') ? k.b : c);
      if (k.has('nemes')) {
        // Sfenks: insan yüzü, çizgili başlık
        ball((0, hf + .18, hz), hd * .92, const Color(0xFFD9A878), bias: .2);
        tube([(0, hf - .15, hz + .15), (0, hf + .12, hz + .22)], [hd * 1.2, hd * 1.12], k.a, pat: (g, i) => i.isEven ? k.c : null, n: 12);
        for (final e in [-1.0, 1.0]) {
          sheet([(e * hd * 1.1, hf + .05, hz + .2), (e * hd * .75, hf + .2, hz + .1), (e * hd * .8, hf + .1, hz - .75), (e * hd * 1.4, hf - .1, hz - .7)], k.a, bias: .1);
        }
        eyes(hd * .38, hf + .18 + hd * .8, hz + .06, .07, iris: _w);
        continue;
      }
      if (k.has('beak')) {
        ball((0, hf + .02, hz + .04), hd * 1.05, k.b);
        _beak(hf + hd * .8, hz, .5, .2, const Color(0xFFF2B32E));
      } else if (k.has('trunk')) {
        final curl = o.rear + o.bite;
        tube([(0, mf - .05, hz - .1), (0, mf + .45, hz - .55), (sin(o.t * 2) * .1, mf + .6 + curl * .5, hz - 1.15 + curl * .7), (sin(o.t * 2) * .16, mf + .75 + curl * .9, hz - 1.55 + curl * 1.6)], [hd * .55, .24, .19, .13], c);
      } else {
        _muzzle(hx, mf, hz - hd * .2, sn, hd * (heavy ? .75 : .62) * (k.has('wide') ? 1.15 : 1), mc, mc == c ? belly : mc, droop: horse ? .35 : .08, teeth: !horse && !k.has('bull') && !k.has('rabbit') && !k.has('wool'));
        ball((hx, mf + sn + hd * .18, hz - hd * .12 - (horse ? .3 : .02)), hd * (k.has('boar') ? .3 : .2), k.has('boar') ? const Color(0xFFB4807A) : _k, bias: .15, n: 6);
      }
      final ex = hd * .62, ef = hf + hd * .62, ez = hz + hd * .38;
      if (k.has('panda')) {
        for (final e in [-1.0, 1.0]) {
          ball((e * ex, ef - .05, ez - .03), hd * .3, k.a, bias: .15);
        }
      }
      for (final e in [-1.0, 1.0]) {
        ball((hx + e * ex, ef, ez), hd * .2, k.has('glow') ? k.a : (cat || dog ? const Color(0xFFFFD04A) : const Color(0xFF3A2616)), bias: .25, n: 6);
        ball((hx + e * ex * 1.08, ef + hd * .1, ez), hd * .11, _k, bias: .4, n: 6);
      }
      // Kulaklar
      if (!seal) {
        for (final e in [-1.0, 1.0]) {
          if (k.has('trunk')) {
            final fl = sin(o.t * 2.5) * .2;
            sheet([(e * hd * .7, hf - .1, hz + hd * .8), (e * hd * 2.3, hf - .45 - fl, hz + hd * .75), (e * hd * 2.35, hf - .5 - fl, hz - hd * .6), (e * hd * 1.4, hf - .3, hz - hd * 1.35), (e * hd * .75, hf - .05, hz - hd * .5)], Mesh3D.shade(c, .9), bias: .1);
          } else if (k.has('rabbit')) {
            tube([(e * hd * .4, hf - .05, hz + hd * .7), (e * hd * .5, hf - .25, hz + hd * 1.9), (e * hd * .55, hf - .3, hz + hd * 2.7)], [.08, .14, .06], c, pat: (g, i) => i == 1 || i == 2 ? k.a : null);
          } else if (bear || k.has('bigears') && !k.has('fox')) {
            ball((hx + e * hd * .75, hf - .1, hz + hd * .8), hd * (k.has('bigears') ? .5 : .32), k.has('panda') ? k.a : Mesh3D.shade(c, .85), n: 6);
          } else if (k.has('trike')) {
            // boynuzlular yakasında kulak yok
          } else {
            final up = k.has('bigears') ? 1.5 : (dog ? .95 : (cat ? .6 : .55)), out = k.has('bull') ? 1.1 : .35;
            spike((hx + e * hd * .6, hf - .08, hz + hd * .62), (hx + e * hd * (.75 + out), hf - .14, hz + hd * (.75 + up * (k.has('bull') ? .1 : 1))), hd * .3, k.has('mask') ? k.a : Mesh3D.shade(c, .88));
          }
        }
      }
      if (k.has('tusk')) {
        for (final e in [-1.0, 1.0]) {
          final down = k.has('seal');
          tube([(e * hd * .45, mf + .1, hz - hd * .5), (e * hd * .62, mf + (down ? .25 : .55), hz - hd * (down ? 1.2 : .9)), (e * hd * .5, mf + (down ? .2 : 1.0), hz - hd * (down ? 2.0 : .45))], [.09, .08, .025], k.has('bull') ? _bone : k.a, n: 6, bias: .1);
        }
      }
      if (k.has('bull')) {
        for (final e in [-1.0, 1.0]) {
          tube([(e * hd * .55, hf + .02, hz + hd * .75), (e * hd * 1.6, hf + .1, hz + hd * .8), (e * hd * 1.85, hf + .4, hz + hd * 1.6)], [.15, .11, .02], k.a, n: 6);
        }
      }
      if (k.has('rhino')) {
        tube([(0, mf + sn * .85, hz + .05), (0, mf + sn + .2, hz + .5), (0, mf + sn + .15, hz + 1.0)], [.19, .12, .02], k.a, n: 6, bias: .1);
        spike((0, mf + sn * .35, hz + .15), (0, mf + sn * .45, hz + .55), .12, k.a, bias: .1);
      }
      if (k.has('unicorn')) spike((0, hf + hd * .5, hz + hd * .8), (0, hf + hd * 1.6, hz + hd * 3.2), .09, const Color(0xFFFFD86A));
      if (k.has('trike')) {
        for (var i = 0; i < 9; i++) {
          final a0 = -.25 + i * (pi + .5) / 9, a1 = a0 + (pi + .5) / 9, r = hd * 2.35;
          sheet([(0, hf - .15, hz), (cos(a0) * r, hf - .55, hz + .15 + sin(a0) * r), (cos(a1) * r, hf - .55, hz + .15 + sin(a1) * r)], i.isEven ? k.a : Mesh3D.shade(k.a, 1.2));
          if (k.has('spikes')) spike((cos(a0) * r * .95, hf - .55, hz + .15 + sin(a0) * r * .95), (cos(a0) * r * 1.7, hf - .85, hz + .15 + sin(a0) * r * 1.7), .09, _bone);
        }
        if (!k.has('spikes')) {
          for (final e in [-1.0, 1.0]) {
            tube([(e * hd * .5, hf + .15, hz + hd * .7), (e * hd * .75, hf + .8, hz + hd * 1.3), (e * hd * .7, hf + 1.5, hz + hd * 1.6)], [.12, .09, .02], _bone, n: 6, bias: .1);
          }
        }
        spike((0, mf + .45, hz), (0, mf + .75, hz + .55), .1, _bone, bias: .15);
      }
    }
  }

  void _beak(double f, double z, double len, double r, Color c, {double hook = .16}) {
    final op = o.jaw * .3;
    tube([(0, f - .06, z + .03), (0, f + len * .6, z + op * .2), (0, f + len, z - hook + op * .2)], [r, r * .7, r * .12], c, n: 6, bias: .15);
    tube([(0, f - .06, z - r * .5), (0, f + len * .7, z - r * .6 - op)], [r * .75, r * .2], Mesh3D.shade(c, .8), n: 6, bias: .05);
  }

  /// İnsansı üst gövde (kentaur, minotor, golem…). [f] ileri konum, [z] bel.
  void _torso(double f, double z, double q) {
    final g = k.g * q, stone = k.has('stone'), c = k.c, skin = k.has('centaur') ? const Color(0xFFD9A074) : c;
    final lean = o.bite * .35;
    final arm = (z + 1.25 * q), sw = o.swipe;
    tube([(0, f, z), (0, f + .05 + lean * .4, z + .6 * q), (0, f + .05 + lean, z + 1.2 * q), (0, f + .04 + lean, z + 1.5 * q)], [.42 * g, .5 * g, .62 * g, .4 * g], k.has('dress') ? k.b : skin, belly: k.has('dress') ? k.b : null, n: stone ? 6 : 10, sq: .72);
    if (k.has('belt')) tube([(0, f, z - .05), (0, f, z + .16)], [.47 * g, .47 * g], const Color(0xFF3A2416), n: 10, sq: .75);
    for (final e in [-1.0, 1.0]) {
      // Sağ kol vurur, sol kol korur; ikisi birden kalkınca iki elle ezer.
      final a = e > 0 ? sw : 0.0, up = o.rear;
      final sh = (e * .66 * g, f + lean, arm);
      final el = (e * (.95 * g), f + .3 + lean + a * .5, arm - .5 * q + up * .9 * q + a * .3);
      final hd = (e * (.7 * g) * (1 - a * .5), f + .75 + lean + a * 1.0 + up * .2, arm - .35 * q + up * 1.6 * q + sin(o.gait + (e > 0 ? 0 : pi)) * .12 * o.walk);
      tube([sh, el, hd], [.25 * g, .2 * g, .17 * g], skin, n: stone ? 6 : 8);
      ball(hd, (stone ? .32 : .22) * g, stone ? k.b : skin, n: 6);
      if (k.has('fur') || k.has('snout') || k.has('wings')) {
        for (var i = 0; i < 3; i++) {
          spike((hd.$1 + (i - 1) * .1, hd.$2 + .15, hd.$3), (hd.$1 + (i - 1) * .13, hd.$2 + .42, hd.$3 - .08), .045, _bone);
        }
      }
      if (k.has('club') && e > 0) tube([(hd.$1, hd.$2 - .1, hd.$3 - .2), (hd.$1, hd.$2 + .5, hd.$3 + .7), (hd.$1, hd.$2 + .75, hd.$3 + 1.15)], [.07, .15, .22], _brown);
    }
    if (k.has('wings')) _wings(f - .1, arm + .1, 2.8, k.b, Mesh3D.shade(k.b, .75), beat: 7);
    final hz = z + 1.85 * q, hf = f + .15 + lean * 1.4, hr = (stone ? .34 : .36) * q * k.head * max(.9, g * .85);
    final face = k.has('centaur') ? skin : c;
    ball((0, hf, hz), hr, face);
    if (stone) {
      tube([(0, hf - .05, hz - .2), (0, hf - .05, hz + .2)], [hr * 1.05, hr], c, n: 6, round: false);
      for (final (x, zz) in [(-.3, .9), (.25, 1.1), (0.0, .7)]) {
        ball((x * g, f + .46 * g, z + zz * q), .08, k.a, bias: .3, n: 6);
      }
    }
    if (k.has('snout')) _muzzle(0, hf + hr * .6, hz - hr * .25, .38, hr * .7, k.b, k.b, teeth: false);
    if (k.has('bull')) {
      for (final e in [-1.0, 1.0]) {
        tube([(e * hr * .6, hf, hz + hr * .7), (e * hr * 1.7, hf + .05, hz + hr * 1.0), (e * hr * 1.9, hf + .3, hz + hr * 2.0)], [.13, .1, .02], k.a, n: 6);
      }
    }
    if (k.has('cyclops')) {
      ball((0, hf + hr * .82, hz + hr * .2), hr * .42, _w, bias: .25);
      ball((0, hf + hr * 1.18, hz + hr * .2), hr * .2, const Color(0xFF7A3A1A), bias: .4, n: 6);
      sheet([(-hr * .4, hf + hr * .95, hz - hr * .45), (hr * .4, hf + hr * .95, hz - hr * .45), (hr * .3, hf + hr * .9, hz - hr * (.6 + o.jaw * .4)), (-hr * .3, hf + hr * .9, hz - hr * (.6 + o.jaw * .4))], const Color(0xFF6A1E22), bias: .3);
    } else {
      eyes(hr * .45, hf + hr * .8, hz + hr * .15, hr * .2, iris: k.has('glow') ? k.a : _w);
    }
    if (k.has('hair') || k.has('centaur')) {
      tube([(0, hf - .06, hz + hr * .4), (0, hf - .3, hz - .2), (sin(o.t * 3) * .1, hf - .45, hz - 1.0)], [hr * 1.02, hr * .85, .12], k.a);
    }
    if (k.has('snakes')) {
      for (var i = 0; i < 9; i++) {
        final a = i * 2 * pi / 9, w = sin(o.t * 4 + i) * .14;
        tube([(cos(a) * hr * .6, hf - .05 + sin(a) * hr * .5, hz + hr * .6), (cos(a) * hr * 1.4 + w, hf + sin(a) * hr * .9, hz + hr * 1.5), (cos(a) * hr * 2 + w, hf + .15 + sin(a) * hr * 1.4, hz + hr * 1.6 + w)], [.08, .07, .06], k.a, n: 6);
      }
    }
    if (k.has('fur')) {
      for (var i = 0; i < 12; i++) {
        final a = i * pi / 6;
        spike((cos(a) * hr * .8, hf - .1, hz + sin(a) * hr * .8), (cos(a) * hr * 1.5, hf - .25, hz + sin(a) * hr * 1.45), .12, c);
      }
    }
  }

  void _brute() {
    const h = 1.35;
    _pf = 0;
    _pz = h;
    _pit = -o.bite * .12;
    if (k.has('dress')) {
      final sw = sin(o.gait) * .1;
      tube([(0, 0, h + .1), (sw * .4, -.05, .7), (sw, -.1, .12)], [.36 * k.g, .55 * k.g, .8 * k.g], k.b, n: 10, pitch: false, round: false);
    } else {
      for (final e in [-1.0, 1.0]) {
        leg(e * .3 * k.g, 0, h, .25 * k.g, k.has('snout') ? k.c : k.c, e > 0 ? 0 : pi, stride: .6, foot: 1.35, paw: k.has('snout') ? _k : null);
      }
    }
    _torso(0, h, 1);
  }

  void _ape() {
    const L = .95, h = 1.15;
    final g = .55 * k.g;
    _pf = -L * .7;
    _pz = h;
    _pit = .42 + o.rear * .65;
    tube(_fine([(0, -L * .8, h + .1), (0, 0, h + .25), (0, L * .75, h + .32)], 2), _fineR([g * .85, g * 1.05, g * 1.2], 2), k.c, pat: (s, i) => s < 3 && (i == 1 || i == 2) ? k.b : null);
    for (final e in [-1.0, 1.0]) {
      leg(e * g * .75, -L * .7, h, .24, k.c, e > 0 ? 0 : pi, knee: .3, foot: 1.2);
      // Uzun ön kollar: yumruk üstünde yürür, dövüşte savrulur
      final sh = _b((e * g * 1.15, L * .75, h + .35)), hh = (sh.$1, -sh.$2, sh.$3), a = e > 0 ? o.swipe : 0.0, up = max(o.rear, 0.0), g2 = sin(o.gait + (e > 0 ? pi : 0)) * o.walk;
      final beat = o.rear > .5 ? sin(o.t * 18 + (e > 0 ? 0 : pi)) * .25 : 0.0;
      final hand = (e * g * (1.35 - a * .8 - up * .9), hh.$2 + .35 + g2 * .5 + a * 1.0 + up * .25 + beat, .2 + max(0.0, cos(o.gait + (e > 0 ? pi : 0))) * .3 * o.walk + up * (hh.$3 - .55) + a * .9);
      final el = (e * g * 1.75, (hh.$2 + hand.$2) / 2 - .1, (hh.$3 + hand.$3) / 2 + .1);
      tube([hh, el, hand], [.31, .25, .2], k.c, pitch: false);
      ball(hand, .23, k.a, pitch: false, n: 6);
    }
    final hf = L * 1.25 + o.bite * .5, hz = h + .75;
    _pit *= .5;
    ball((0, hf, hz), .4, k.c);
    tube([(0, hf - .2, hz + .2), (0, hf + .02, hz + .42)], [.3, .2], k.c);
    tube([(0, hf + .22, hz - .05), (0, hf + .45, hz - .14)], [.29, .22], k.b, sq: .9, bias: .1);
    if (o.jaw > .1) {
      ball((0, hf + .5, hz - .22), .15 * o.jaw + .05, const Color(0xFF7A1E26), bias: .25);
      for (final e in [-1.0, 1.0]) {
        spike((e * .1, hf + .58, hz - .12), (e * .1, hf + .62, hz - .3), .04, _w, bias: .4);
      }
    }
    eyes(.16, hf + .36, hz + .1, .07, iris: const Color(0xFF8A4A1E));
  }

  void _serpent() {
    final th = k.has('thick') ? .3 : .22;
    final up = 1.25 + sin(o.t * 2) * .08 - o.bite * .75 + o.rear * .5 - o.crouch * .3, fwd = .75 + o.bite * 1.5;
    // Kıvrılan gövde yerde, ön kısmı havada
    final pts = <_P>[], rr = <double>[];
    const n = 13;
    for (var i = 0; i <= n; i++) {
      final u = i / n, a = o.gait * .9 + o.t * .8 + u * 7.5;
      pts.add((sin(a) * .75 * (1 - u * .45), -2.5 + u * 2.55, th * .95));
      rr.add(th * (.25 + 1.1 * min(1.0, u * 2.2)));
    }
    final head = (sin(o.t * 1.6) * .1, fwd, up + .2);
    pts
      ..add((sin(o.gait * .9 + o.t * .8 + 7.5) * .2, .22, .42))
      ..add((0, .18 + o.bite * .4, up * .62))
      ..add((head.$1, fwd - .32, up + .1));
    rr
      ..add(th * 1.25)
      ..add(th * 1.1)
      ..add(th * .85);
    tube(_fine(pts, 2), _fineR(rr, 2), k.c, belly: k.b, pat: _pat);
    if (k.has('spine')) {
      for (var i = 2; i < pts.length - 1; i++) {
        final q = pts[i];
        sheet([(q.$1, q.$2 - .18, q.$3 + th * .8), (q.$1, q.$2 + .18, q.$3 + th * .8), (q.$1, q.$2 - .2, q.$3 + th * .8 + .5)], k.a, bias: .1);
      }
    }
    if (k.has('hood')) {
      final o2 = .55 + o.rear * .2 + o.jaw * .1;
      for (final e in [-1.0, 1.0]) {
        sheet([(0, fwd - .38, up + .22), (e * o2 * .75, fwd - .42, up + .02), (e * o2 * .85, fwd - .42, up - .35), (e * .2, fwd - .44, up - .85), (0, fwd - .42, up - .8)], k.c, bias: .05);
        sheet([(0, fwd - .33, up + .15), (e * o2 * .6, fwd - .37, up), (e * o2 * .65, fwd - .37, up - .3), (0, fwd - .37, up - .65)], k.b, bias: .1);
      }
    }
    if (k.has('woman')) {
      ball((0, fwd - .2, up + .35), .33, const Color(0xFFE2B08A));
      tube([(0, fwd - .3, up + .5), (0, fwd - .55, up), (0, fwd - .6, up - .6)], [.34, .28, .1], _k);
      eyes(.13, fwd + .08, up + .38, .06, iris: _w);
    } else {
      tube([(head.$1, fwd - .3, up + .15), (head.$1, fwd, up + .2)], [th * 1.1, th * 1.2], k.c, sq: .75);
      _muzzle(head.$1, fwd + .02, up + .17, .4, th * 1.05, k.c, k.b, teeth: false, droop: .06, thick: .85);
      if (o.jaw > .1) {
        for (final e in [-1.0, 1.0]) {
          spike((head.$1 + e * .09, fwd + .36, up + .1), (head.$1 + e * .09, fwd + .36, up - .2), .035, _w, bias: .3);
        }
      }
      final tg = sin(o.t * 9) > .2 || o.jaw > .1;
      if (tg) {
        for (final e in [-1.0, 1.0]) {
          s.part(_b((0, fwd + .6, up + .05)), () => s.bar(_b((head.$1, fwd + .4, up + .08)), _b((head.$1 + e * .08, fwd + .75, up)), .035, _red), bias: .1);
        }
      }
      eyes(th * .85, fwd + .12, up + .3, .065);
    }
    if (k.has('crown')) {
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * pi / 5;
        spike((cos(a) * .2, fwd - .15 + sin(a) * .2, up + (k.has('woman') ? .62 : .38)), (cos(a) * .27, fwd - .15 + sin(a) * .27, up + (k.has('woman') ? .98 : .74)), .07, const Color(0xFFFFCF3A));
      }
    }
  }

  void _lizard() {
    const L = 1.35;
    final g = .45 * k.g, h = .5 * k.h * (1 - o.crouch * .3), z = h + g * .4;
    _pf = -L * .8;
    _pz = z;
    _pit = o.rear * .75;
    final wag = o.gait * .9 + o.t * 1.2;
    final sw = sin(wag) * .3 + o.swipe * 1.6 * sin(o.swipe * pi * 2);
    final pts = <_P>[(sw * 1.5, -L - 2.2, .22), (sw * 1.1, -L - 1.5, .28), (sw * .5, -L - .75, z * .8), (0, -L, z), (0, 0, z), (0, L * .7, z + .04), (0, L, z + .08)];
    tube(_fine(pts, 2), _fineR([.05, .16, g * .55, g * .85, g * 1.08, g * .95, g * .7], 2), k.c, belly: k.b, pat: _pat, sq: .85);
    if (k.has('spine')) {
      for (var i = 0; i < 12; i++) {
        final u = i / 11, f = -L - 1.4 + (L * 2 + 1.6) * u, zz = u < .35 ? .35 + (z + g * .5 - .35) * u / .35 : z + g * .75;
        final x = u < .4 ? sw * (1 - u / .4) : 0.0;
        sheet([(x, f - .14, zz), (x, f + .14, zz), (x, f - .1, zz + .3)], k.a, bias: .15);
      }
    }
    final wide = g * (k.h > 1.2 ? 1.05 : 1.9), lr = .17 * max(1, k.g * .9) * (k.h > 1.2 ? 1.3 : 1);
    for (final (e, f, ph) in [(-1.0, -L * .75, 0.0), (1.0, -L * .75, pi), (-1.0, L * .65, pi), (1.0, L * .65, 0.0)]) {
      leg(e * wide, f, z - .02, lr, Mesh3D.shade(k.c, .9), ph, lift: f > 0 && o.rear > .2 ? o.rear : 0, claws: 3, stride: .45, foot: 1.3);
    }
    if (k.has('wings')) _wings(L * .35, z + g * .7, 4.2, k.c, k.a, beat: 6, membrane: true);
    if (k.has('beard')) {
      for (var i = 0; i < 9; i++) {
        final a = pi + i * pi / 8;
        spike((cos(a) * g * .7, L + .2, z + sin(a) * g * .5), (cos(a) * g * 1.3, L + .1, z + sin(a) * g * 1.0), .07, k.a);
      }
    }
    if (k.has('gills')) {
      for (final e in [-1.0, 1.0]) {
        for (var i = 0; i < 3; i++) {
          tube([(e * g * .6, L + .1, z + .1), (e * g * 1.6, L - .2 + i * .2, z + .2 + i * .22)], [.07, .05], k.a, n: 6);
        }
      }
    }
    final many = k.has('manyheads'), long = k.has('dragon') || many;
    for (final (i, x0) in (many ? const [-.8, .8, -.35, .35, 0.0] : const [0.0]).indexed) {
      final ph = o.t * 2 + i * 1.3;
      final hz = z + (long ? 1.15 + (many ? (i % 2) * .35 + sin(ph) * .1 : 0) : .1) - o.bite * (long ? .6 : .05), hf = L + (long ? .75 : .45) + o.bite * .85;
      tube([(x0 * .3, L * .8, z + .05), (x0 * .8, L + (long ? .3 : .2) + o.bite * .3, (z + hz) / 2 + .1), (x0 + sin(ph) * .06, hf, hz)], [g * (many ? .5 : .75), long ? .26 : g * .65, long ? .24 : g * .62], k.c, belly: k.b);
      final hr = (many ? .24 : (k.has('croc') ? .3 : .28)) * (k.has('dragon') ? 1.25 : 1);
      ball((x0, hf, hz + .03), hr, k.c);
      _muzzle(x0, hf + .1, hz, (k.has('croc') ? 1.15 : (k.has('dragon') ? .7 : .5)) * (many ? .8 : 1), hr * .95, k.c, k.b, droop: .04, thick: .8);
      if (k.has('tongue') && sin(o.t * 8) > .3) s.part(_b((x0, hf + .8, hz)), () => s.bar(_b((x0, hf + .5, hz - .05)), _b((x0, hf + 1.0, hz - .1)), .05, const Color(0xFFE8B0C0)));
      for (final e in [-1.0, 1.0]) {
        ball((x0 + e * hr * .6, hf + hr * .35, hz + hr * .75), hr * .27, k.has('glow') ? const Color(0xFFFFD43A) : const Color(0xFFE8C83A), bias: .25, n: 6);
        ball((x0 + e * hr * .72, hf + hr * .5, hz + hr * .78), hr * .14, _k, bias: .4, n: 6);
        if (k.has('bull')) tube([(x0 + e * hr * .5, hf - .1, hz + hr * .7), (x0 + e * hr * .9, hf - .5, hz + hr * 1.6), (x0 + e * hr * .8, hf - .95, hz + hr * 2.0)], [.1, .08, .02], _bone, n: 6);
      }
    }
  }

  void _bird() {
    final walk = k.has('walk'), g = .42 * k.g, z = walk ? .85 : .75;
    _pf = 0;
    _pz = z;
    _pit = (k.has('penguin') || k.has('owl') ? 1.0 : .35) + o.rear * .5 - o.bite * .5;
    final c = k.c;
    tube(_fine([(0, -.75, z - .1), (0, -.2, z), (0, .45, z + .08)], 2), _fineR([g * .6, g * 1.05, g * .85], 2), c, belly: k.b, pat: (s, i) => k.has('penguin') || k.has('owl') || k.g > 1 ? ([5, 6].contains(i) ? k.b : null) : null);
    // Kuyruk tüyleri
    final tl = k.has('longtail') ? 2.2 : .75;
    for (var i = 0; i < 5; i++) {
      final x = (i - 2) * .16, w = sin(o.t * 5 + i) * .06;
      sheet([(x * .5 - .08, -.75, z - .1), (x * .5 + .08, -.75, z - .1), (x * 2.2 + .12, -.75 - tl, z - .25 + w), (x * 2.2 - .12, -.75 - tl * .96, z - .25 + w)], i.isEven ? c : k.has('longtail') ? k.a : Mesh3D.shade(c, .8));
    }
    // Ayaklar: vururken pençeler öne uzanır
    for (final e in [-1.0, 1.0]) {
      final reach = max(o.rear, o.swipe);
      final a = _b((e * .2, 0, z - g * .8)), hip = (a.$1, -a.$2, a.$3);
      final ft = walk || o.z < .1
          ? (e * .22, .1 + sin(o.gait + (e > 0 ? 0 : pi)) * .25 * o.walk, .06)
          : (e * .24, hip.$2 - .25 + reach * 1.05, hip.$3 - .35 + reach * .25);
      final fc = k.has('walk') ? k.a : const Color(0xFFE8B23A);
      tube([hip, ft], [.13, .07], walk ? fc : c, pitch: false, n: 6);
      for (final t in [-.12, 0.0, .12]) {
        spike((ft.$1, ft.$2, ft.$3), (ft.$1 + t, ft.$2 + .32, ft.$3 - (reach > .2 ? .12 : .03)), .055, walk ? fc : _k, pitch: false);
      }
    }
    if (k.has('penguin') || walk) {
      for (final e in [-1.0, 1.0]) {
        final fl = .3 + sin(o.t * 6) * .1 + o.swipe * .8;
        sheet([(e * g * .9, .35, z + .1), (e * (g + .3 + fl * .4), .05, z - .1), (e * (g + .2 + fl * .5), -.55, z - .15), (e * g * .9, -.1, z)], Mesh3D.shade(c, .85), bias: .1);
      }
    } else {
      _wings(.25, z + g * .55, k.has('membrane') ? 3.7 : 3.1, c, k.has('membrane') ? k.a : Mesh3D.shade(c, .78), beat: k.size < .85 ? 22 : 8, membrane: k.has('membrane'));
    }
    _pit = -o.bite * .35 + o.rear * .2;
    final up = k.has('penguin') || k.has('owl') ? .75 : .5;
    final hf = (k.has('penguin') || k.has('owl') ? .32 : .72) + o.bite * .6, hz = z + up;
    final hc = k.b.computeLuminance() > .75 && !k.has('penguin') && !walk ? k.b : c, hr = k.has('owl') ? .38 : .28;
    tube([(0, .3, z + .15), (0, hf, hz)], [g * .7, hr * .85], hc);
    ball((0, hf, hz), hr, hc);
    if (k.has('owl')) {
      for (final e in [-1.0, 1.0]) {
        ball((e * .15, hf + .24, hz + .05), .17, k.b, bias: .15);
        spike((e * .2, hf - .05, hz + .28), (e * .3, hf - .1, hz + .55), .08, k.a);
      }
    }
    if (k.has('crest') || k.has('crestback')) {
      for (var i = 0; i < (k.has('crestback') ? 1 : 4); i++) {
        final d = k.has('crestback') ? 1.15 : .35 + i * .08;
        sheet([(-.03, hf + .1 - i * .1, hz + hr * .75), (.03, hf - .1 - i * .1, hz + hr * .75), (0, hf - d, hz + hr + .35 - i * .1)], k.a, bias: .1);
      }
    }
    _beak(hf + hr * .75, hz - .02, k.has('bigbill') ? .95 : (k.has('duckbill') ? .34 : .4), k.has('duckbill') ? .15 : .13, k.has('toothy') ? c : (k.has('penguin') || walk ? k.a : const Color(0xFFF0B02E)), hook: k.has('bigbill') || walk ? .02 : .16);
    eyes(hr * .72, hf + hr * .5, hz + .08, .065);
  }

  void _fish() {
    final L = 1.7 * k.l, g = .5 * k.g, z = .95 + sin(o.t * 2.4) * .08;
    _pf = 0;
    _pz = z;
    _pit = o.rear * .5 - o.crouch * .1;
    final whale = k.has('whale');
    double bend(double u) => sin(o.t * 5 + o.gait * .6 - u * 2.5) * .3 * max(0.0, u) * (whale ? 0 : 1) + o.swipe * max(0.0, u) * 1.2 * sin(o.swipe * pi * 2);
    double lift(double u) => whale ? sin(o.t * 4 + o.gait * .6 - u * 2.5) * .25 * max(0.0, u) : 0;
    final by = o.bite * .5;
    final pts = <_P>[for (final u in [1.0, .62, .25, -.15, -.6]) (bend(u), -u * L + by * (u < 0 ? 1 : .3), z + lift(u))]..add((0, L + by, z));
    tube(_fine(pts, 2), _fineR([.09, g * .42, g * .82, g, g * .85, g * .5], 2), k.c, belly: k.b, sq: 1.12, pat: (s, i) {
      if (k.has('orca')) return (s == 8 || s == 9) && (i == 0 || i == 3) ? _w : null;
      if (k.has('shark')) return i == 7 || i == 4 ? k.b : null;
      return _pat(s, i);
    });
    // Kuyruk: köpek balığında dik, balinada yatay
    final tx = bend(1.15), tf = -L * 1.02, tz = z + lift(1.1);
    final tw = k.has('fancy') ? 1.25 : .85;
    if (whale) {
      for (final e in [-1.0, 1.0]) {
        sheet([(0, tf + .1, tz), (e * .85, tf - .45, tz + lift(1.4)), (e * .25, tf - .3, tz)], Mesh3D.shade(k.c, .9));
      }
    } else {
      sheet([(tx, tf + .15, tz), (bend(1.5), tf - .75, tz + tw), (tx * 1.1, tf - .3, tz)], k.has('fancy') ? k.a : Mesh3D.shade(k.c, .85));
      sheet([(tx, tf + .15, tz), (bend(1.4), tf - .5, tz - tw * .65), (tx * 1.1, tf - .3, tz)], k.has('fancy') ? k.a : Mesh3D.shade(k.c, .8));
    }
    final dor = k.has('orca') ? 1.15 : (k.has('spiny') ? .3 : .75);
    if (k.has('spiny')) {
      for (var i = 0; i < 8; i++) {
        spike((0, .8 - i * .25, z + g), (0, .65 - i * .25, z + g + .5), .05, k.a);
      }
    } else if (!k.has('flippers')) {
      sheet([(0, .35, z + g * .95), (0, -.45, z + g * .95), (0, -.55, z + g + dor)], k.has('fancy') ? k.a : Mesh3D.shade(k.c, .9), bias: .1);
    }
    for (final e in [-1.0, 1.0]) {
      final fl = sin(o.t * 3 + e) * .15;
      sheet([(e * g * .75, .55, z - g * .35), (e * g * .75, -.05, z - g * .45), (e * (g + .85), -.35, z - g * .75 + fl)], Mesh3D.shade(k.c, .82), bias: .1);
      if (k.has('flippers')) sheet([(e * g * .5, -.75, z - g * .35), (e * g * .5, -1.1, z - g * .35), (e * (g + .5), -1.3, z - g * .7 - fl)], Mesh3D.shade(k.c, .82));
    }
    final hf = L * .72 + by, hr = g * .74;
    if (k.has('shark') || k.has('toothy')) {
      // Alttan açılan ağız ve diş sırası
      final op = .1 + o.jaw * .5;
      tube([(0, hf + .1, z - hr * .55), (0, hf + .62, z - hr * .4 - op)], [hr * .6, hr * .3], k.b, sq: .4, n: 6);
      sheet([(-hr * .5, hf + .2, z - hr * .4), (hr * .5, hf + .2, z - hr * .4), (hr * .3, hf + .62, z - hr * .35 - op * .5), (-hr * .3, hf + .62, z - hr * .35 - op * .5)], const Color(0xFF9E2A36), bias: .1);
      for (final e in [-1.0, 1.0]) {
        for (var i = 0; i < 4; i++) {
          final u = i / 3, x = e * hr * (.6 - u * .3), f = hf + .2 + u * .45;
          spike((x, f, z - hr * .28), (x, f, z - hr * .28 - .15), .045, _w, bias: .25);
        }
      }
    }
    if (k.has('snoutf')) tube([(0, L * .95 + by, z - .05), (0, L * 1.25 + by, z - .1)], [.17, .1], k.c, belly: k.b, n: 6);
    for (final e in [-1.0, 1.0]) {
      ball((e * hr * .98, hf + .12, z + hr * .22), .085 * (k.has('fancy') ? 1.6 : 1), k.has('fancy') ? _w : _k, bias: .3, n: 6);
      if (k.has('fancy')) ball((e * hr * 1.12, hf + .16, z + hr * .22), .07, _k, bias: .45, n: 6);
      if (k.has('shark') && !whale) {
        for (var i = 0; i < 3; i++) {
          s.part(_b((e * g, .75 - i * .15, z)), () => s.bar(_b((e * g * .97, .75 - i * .15, z + .15)), _b((e * g * .97, .7 - i * .15, z - .18)), .035, _c(k.a)), bias: .3);
        }
      }
    }
  }

  void _octo() {
    final z = 1.05 + sin(o.t * 2) * .08 + o.rear * .4;
    _pf = 0;
    _pz = z;
    _pit = .35 - o.bite * .3;
    tube([(0, -.85, z + .75), (0, -.45, z + .55), (0, .1, z + .1)], [.42, .62, .4], k.c, pat: (s, i) => (s * 3 + i * 5) % 7 == 0 ? (k.has('rings') ? k.a : k.b) : null);
    for (var i = 0; i < 8; i++) {
      final a = -pi / 2 + (i + .5) * pi / 4, front = max(0.0, sin(a + pi)) > 2 ? 0.0 : max(0.0, sin(a));
      final w = sin(o.t * 3 + o.gait * .5 + i * 1.1) * .22, att = front * (o.bite + o.swipe) * 1.0;
      final x = cos(a), f = sin(a);
      final p = <_P>[(x * .25, f * .25, z - .1), (x * .85 + w * .4, f * .8 + att * .5, z * .45 + att * .4), (x * 1.45 + w, f * 1.35 + att * 1.1, .16 + att * .8), (x * 1.9 + w * 1.6, f * 1.75 + att * 1.6, .1 + .2 * (1 + sin(o.t * 4 + i)) + att * .7)];
      tube(_fine(p, 2), _fineR([.24, .19, .13, .04], 2), k.c, belly: k.b, pitch: false, pat: k.has('rings') ? (s, j) => s.isOdd && j == 1 ? k.a : null : null);
    }
    eyes(.3, .3, z + .28, .13, iris: k.has('glow') ? const Color(0xFFFFD43A) : _w);
  }

  void _jelly() {
    final z = 1.5 + sin(o.t * 2) * .12, pulse = 1 + sin(o.t * 4) * .07;
    _pf = 0;
    _pz = z;
    _pit = -o.bite * .4;
    tube([(0, 0, z + .75), (0, 0, z + .5), (0, 0, z + .1), (0, 0, z - .1)], [.3, .72, .98 * pulse, .9 * pulse], k.c, n: 12, pat: (s, i) => i % 3 == 0 ? k.a : null);
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5, w = sin(o.t * 3 + i) * .2, att = max(0.0, sin(a) + .3) * (o.bite + o.swipe);
      tube([(cos(a) * .75, sin(a) * .75, z - .1), (cos(a) * .8 + w, sin(a) * .8 + att * .6, z - .7 + att * .3), (cos(a) * .7 - w, sin(a) * .7 + att * 1.4, max(.08, z - 1.4) + att * .5)], [.08, .07, .03], i.isEven ? k.b : k.c, n: 6, pitch: false);
    }
    eyes(.3, .85, z + .25, .1, iris: _w);
  }

  void _bug() {
    final spider = k.has('spider'), scorp = k.has('scorpion'), thin = k.has('thin'), fly = k.has('fly'), beetle = k.has('beetle');
    final z = fly ? .9 : (spider ? .8 : .62), c = k.c;
    _pf = -.3;
    _pz = z;
    _pit = o.rear * .55 - o.bite * .1 - (fly ? -.15 : 0);
    // Karın, göğüs, baş
    if (scorp) {
      tube(_fine([(0, -.95, z), (0, 0, z + .03), (0, .75, z)], 2), [.32, .4, .46, .44, .34], c, belly: k.b, sq: .55, pat: (s, i) => s.isOdd ? k.b : null);
      final st = o.swipe + o.bite * .3, w = sin(o.t * 2) * .1;
      final p = <_P>[(0, -1.0, z), (w, -1.7, z + .35), (w, -1.95, z + 1.1), (w, -1.35 + st * .6, z + 1.85 - st * .1), (w, -.55 + st * 1.6, z + 1.85 - st * .7)];
      tube(_fine(p, 2), _fineR([.26, .22, .2, .19, .19], 2), c, pat: (s, i) => s.isOdd ? k.b : null);
      spike((w, -.5 + st * 1.6, z + 1.8 - st * .7), (w, -.2 + st * 1.75, z + 1.35 - st * .7), .13, k.a);
    } else {
      final ab = spider ? .68 : (beetle ? .62 : (thin ? .27 : .42)), al = spider ? .95 : (k.has('dragonfly') || k.has('mantis') ? 2.0 : 1.2);
      final gl = k.has('glowtail');
      tube(_fine([(0, -.25, z + .05), (0, -.25 - al * .5, z + (k.has('ant') ? .22 : .1)), (0, -.25 - al, z + (k.has('mantis') ? .15 : -.02))], 2), [ab * .55, ab * .95, ab, ab * .85, ab * .45], c, belly: k.b, sq: beetle ? .8 : .95, pat: (s, i) => k.has('bee') ? (s.isOdd ? k.a : null) : (gl && s >= 4 ? k.b : _pat(s, i) ?? (spider && s.isOdd && i == 1 ? k.a : null)));
      if (k.has('stinger')) spike((0, -.25 - al, z), (0, -.75 - al, z - .12), .08, _k);
      tube([(0, -.2, z + .05), (0, .3, z + .06)], [thin ? .24 : .38, thin ? .22 : .36], k.has('bee') ? k.a : Mesh3D.shade(c, .85), sq: .85);
      if (beetle) s.part(_b((0, -.8, z + .7)), () => s.bar(_b((0, -.2, z + .56)), _b((0, -1.35, z + .42)), .045, _k), bias: .4);
    }
    final hf = (scorp ? .85 : .62) + (k.has('mantis') ? .15 : 0) + o.bite * .35, hz = z + (k.has('mantis') ? .75 : .06);
    if (k.has('mantis')) tube([(0, .2, z), (0, hf - .1, hz)], [.2, .14], c);
    if (!scorp) ball((0, hf, hz), spider ? .3 : (thin ? .25 : .32), k.has('bee') ? k.a : c);
    // Bacaklar
    final legs = spider || scorp ? 4 : 3, reach = spider ? 1.75 : (scorp ? 1.15 : 1.15);
    for (final e in [-1.0, 1.0]) {
      for (var i = 0; i < legs; i++) {
        final ph = o.gait * 1.4 + (i.isEven ? 0 : pi) + (e > 0 ? 0 : pi), g = sin(ph) * .22 * o.walk, up = max(0.0, cos(ph)) * .3 * o.walk;
        final f0 = .3 - i * .28, spread = (i - (legs - 1) / 2) * -.62;
        final lift = i == 0 && !fly ? max(o.rear, o.swipe * (spider ? 1 : .3)) : 0.0;
        final a = _b((e * .2, f0, z)), root = (a.$1, -a.$2, a.$3);
        final foot = fly ? (e * .5, f0 + spread * .5 - .1, z - .75) : (e * reach * (1 - lift * .35), f0 + spread + g + lift * .9, .04 + up + lift * 1.5);
        final kn = fly ? (e * .55, f0 + spread * .3, z - .3) : (e * reach * .55, f0 + spread * .55 + g * .5 + lift * .4, z + (spider ? .75 : .45) + up * .5 + lift * .6 + (k.has('hopper') && i == 2 ? .6 : 0));
        tube([root, kn, foot], [.1, .085, .035], i.isOdd && spider ? k.b : Mesh3D.shade(c, .75), pitch: false, n: 6);
      }
      if (scorp || k.has('mantis')) {
        final sn = o.bite + o.rear * .4, hh = k.has('mantis') ? hz - .25 : z;
        final el = (e * (scorp ? .95 : .4), .95 + sn * .2, hh + .15 + (scorp ? 0 : .35)), hd = (e * (scorp ? .72 : .3), 1.45 + sn * .75, hh + .12);
        tube([(e * .25, .6, hh), el, hd], [.13, .13, scorp ? .14 : .08], c, n: 6);
        if (scorp) {
          tube([hd, (hd.$1 + .02 * e, hd.$2 + .32, hd.$3)], [.2, .19], c, n: 8);
          for (final j in [-1.0, 1.0]) {
            tube([(hd.$1 + j * .13, hd.$2 + .38, hd.$3), (hd.$1 + j * (.2 + o.jaw * .1), hd.$2 + .62, hd.$3), (hd.$1 + j * .04, hd.$2 + .88, hd.$3)], [.09, .07, .02], k.a, n: 6);
          }
        } else {
          spike(hd, (hd.$1, hd.$2 - .1 + sn * .5, hd.$3 - .55 + sn * .5), .07, k.a);
        }
      }
      // Çeneler, duyargalar, kanatlar
      if (!scorp && !k.has('proboscis')) spike((e * .12, hf + .2, hz - .08), (e * (.05 + o.jaw * .2), hf + .55, hz - .14), .06, k.has('ant') || beetle ? k.a : _k, bias: .1);
      if (!spider && !scorp) tube([(e * .1, hf + .15, hz + .2), (e * .3, hf + .5, hz + .6), (e * .4, hf + .9, hz + .55)], [.03, .025, .02], _k, n: 6);
      if (k.has('winged')) {
        final fl = sin(o.t * 40) * .35 + .3;
        for (final (d, len) in [(0.0, 1.7), (-.35, 1.25)]) {
          sheet([(e * .1, d, z + .3), (e * len * .75, d + .2, z + .35 + fl), (e * len, d - .15, z + .35 + fl * 1.3), (e * len * .6, d - .45, z + .32 + fl * .7)], const Color(0x99D8EEF6));
        }
      }
      if (k.has('butterfly')) {
        final fl = sin(o.t * 9) * .7 + .2;
        for (final (d, len, w) in [(.3, 1.9, .9), (-.5, 1.4, .8)]) {
          final x = len * cos(fl), zz = z + .2 + len * sin(fl);
          sheet([(e * .1, d, z + .2), (e * x * .8, d + w * .6, zz), (e * x, d, zz), (e * x * .6, d - w * .8, z + (zz - z) * .6)], k.a);
          sheet([(e * x * .75, d + w * .52, zz * .985), (e * x, d + .05, zz), (e * x * .85, d - .1, z + (zz - z) * .88)], _k, bias: .05);
        }
      }
      ball((e * (scorp ? .12 : .17), hf + (scorp ? -.05 : .17), hz + (scorp ? .28 : .12)), k.has('dragonfly') || k.has('fly') ? .17 : .08, spider ? k.a : (fly ? const Color(0xFF9C2E2A) : const Color(0xFFFFD85A)), bias: .25, n: 6);
      if (spider) {
        ball((e * .08, hf + .25, hz + .2), .06, k.a, bias: .3, n: 6);
        spike((e * .1, hf + .25, hz - .1), (e * .1, hf + .38, hz - .42), .07, _k, bias: .2);
      }
    }
    if (k.has('proboscis')) spike((0, hf + .15, hz - .05), (0, hf + .95 + o.bite * .3, hz - .45), .05, _k, bias: .1);
    if (k.has('hornbug')) tube([(0, hf + .1, hz + .15), (0, hf + .75, hz + .4), (0, hf + 1.0, hz + 1.05)], [.17, .12, .03], k.a, n: 6);
  }

  void _rex() {
    const h = 1.75;
    final g = .52 * k.g, z = h;
    _pf = 0;
    _pz = z;
    _pit = .12 + o.rear * .4 - o.bite * .3 - o.crouch * .15;
    final sw = sin(o.t * 2 + o.gait * .5) * .2 + o.swipe * 1.6 * sin(o.swipe * pi * 2);
    tube(_fine([(sw * 1.4, -2.7, z + .15), (sw * .8, -1.8, z + .05), (sw * .2, -.9, z), (0, 0, z), (0, .7, z + .15), (0, 1.15, z + .45)], 2), _fineR([.05, .2, g * .72, g * 1.08, g * .95, g * .6], 2), k.c, belly: k.b, pat: _pat, sq: 1.12);
    if (k.has('sail')) {
      for (var i = 0; i < 8; i++) {
        final f = -.95 + i * .24, u = (i + .5) / 8;
        sheet([(0, f, z + g * .8), (0, f + .24, z + g * .8), (0, f + .2, z + g * .8 + 1.35 * sin(min(1, u + .08) * pi)), (0, f - .02, z + g * .8 + 1.35 * sin(max(0, u - .06) * pi))], i.isEven ? k.a : Mesh3D.shade(k.a, .8));
      }
    }
    if (k.has('feather')) {
      for (var i = 0; i < 5; i++) {
        sheet([(sw * 1.2 + (i - 2) * .05, -2.3, z + .12), (sw * 1.4 + (i - 2) * .22, -3.0, z + .2), (sw * 1.3 + (i - 1) * .1, -2.5, z + .14)], k.a);
      }
    }
    for (final e in [-1.0, 1.0]) {
      leg(e * g * .72, -.05, z - .1, .3 * (k.g * .3 + .7), Mesh3D.shade(k.c, .92), e > 0 ? 0 : pi, knee: .42, stride: .85, foot: 1.2, claws: 3);
      final cl = k.has('claws'), al = cl ? 1.6 : (k.has('spinos') || k.size < 1.2 ? 1.15 : .8), a = o.swipe * .6;
      final hd = (e * g * .75, .85 + .45 * al + a, z - .15 - .3 * al + a * .3);
      tube([(e * g * .75, .75, z + .02), (e * g * 1.0, .8, z - .3 * al), hd], [.13, .11, .08], k.c, n: 6);
      for (final j in [-.07, .07]) {
        spike((hd.$1 + j, hd.$2, hd.$3), (hd.$1 + j, hd.$2 + (cl ? .95 : .25), hd.$3 - (cl ? .4 : .14)), .045, cl ? _bone : _k);
      }
      if (k.has('feather')) sheet([(e * g, .8, z - .2), (hd.$1, hd.$2, hd.$3), (e * g * 1.7, .1, z - .25)], k.a);
    }
    final hs = .36 * k.head, ln = k.has('longneck') ? .8 : 0.0;
    final hf = 1.55 + o.bite * .75, hz = z + .85 + ln - o.bite * .4;
    tube([(0, .95, z + .3), (0, 1.25 + o.bite * .3, (z + hz) / 2 + .15), (0, hf, hz)], [g * .72, max(.22, hs * .75), hs * .85], k.c, belly: k.b);
    ball((0, hf, hz + .03), hs, k.c);
    if (k.has('duck')) {
      _muzzle(0, hf + hs * .4, hz - .05, .62, hs * .75, k.b, k.b, teeth: false);
    } else {
      _muzzle(0, hf + hs * .3, hz, 1.0 * k.head * (k.has('longneck') || k.has('claws') ? .7 : 1), hs * .88, k.c, k.b, droop: .1, thick: 1.15, teeth: !k.has('longneck') && !k.has('dome'));
    }
    if (k.has('dome')) ball((0, hf - .02, hz + hs * .55), hs * .85, k.a);
    if (k.has('horns2')) {
      for (final e in [-1.0, 1.0]) {
        spike((e * hs * .55, hf + .15, hz + hs * .75), (e * hs * 1.15, hf + .3, hz + hs * 1.6), .11, _bone);
      }
    }
    if (k.has('crest')) {
      for (final e in [-1.0, 1.0]) {
        sheet([(e * .1, hf + .65, hz + .2), (e * .1, hf - .1, hz + .25), (e * .22, hf + .15, hz + .85)], k.a, bias: .15);
      }
    }
    if (k.has('frill') && o.jaw + o.rear > .2) {
      for (var i = 0; i < 8; i++) {
        final a0 = -.4 + i * (pi + .8) / 8, a1 = a0 + (pi + .8) / 8;
        sheet([(0, hf - .15, hz), (cos(a0) * 1.05, hf - .35, hz + sin(a0) * 1.05), (cos(a1) * 1.05, hf - .35, hz + sin(a1) * 1.05)], i.isEven ? k.a : const Color(0xFFF2C94C));
      }
    }
    if (k.has('crestback')) tube([(0, hf, hz + hs * .6), (0, hf - .6, hz + .85), (0, hf - 1.05, hz + 1.05)], [.16, .13, .1], k.a);
    eyes(hs * .75, hf + hs * .35, hz + hs * .48, hs * .2, iris: const Color(0xFFFFB92E));
  }

  void _sauropod() {
    const L = 1.55, h = 1.9, g = .85;
    _pf = -L * .7;
    _pz = h;
    _pit = o.rear * .55;
    final sw = sin(o.t * 1.6) * .25 + o.swipe * 2.2 * sin(o.swipe * pi * 2);
    tube(_fine([(sw * 1.8, -L - 3.0, .6), (sw, -L - 1.8, h * .65), (sw * .2, -L - .7, h * .95), (0, -L * .5, h + .1), (0, L * .4, h + .2), (0, L, h + .35)], 2), _fineR([.05, .22, g * .6, g * 1.05, g * 1.05, g * .6], 2), k.c, belly: k.b, pat: (s, i) => (s * 5 + i * 3) % 11 == 0 ? k.a : null);
    for (final (e, f, ph) in [(-1.0, -L * .6, 0.0), (1.0, -L * .6, pi), (-1.0, L * .7, pi), (1.0, L * .7, 0.0)]) {
      leg(e * g * .72, f, h - .1, .33, Mesh3D.shade(k.c, .92), ph, lift: f > 0 && o.rear > .2 ? o.rear : 0, foot: 1.1);
    }
    final d = o.bite, hf = L + 1.75 + d * .7, hz = h + 2.1 - d * 1.5 + sin(o.t * 1.5) * .06;
    tube(_fine([(0, L * .8, h + .3), (0, L + .65, h + .95 - d * .2), (sin(o.t) * .08, L + 1.25 + d * .3, h + 1.7 - d * .8), (0, hf, hz)], 2), _fineR([g * .62, .36, .27, .24], 2), k.c, belly: k.b);
    ball((0, hf + .05, hz), .3, k.c);
    _muzzle(0, hf + .15, hz - .04, .45, .25, k.c, k.b, teeth: false);
    eyes(.23, hf + .16, hz + .13, .07, iris: const Color(0xFFE8B83A));
  }

  void _frog() {
    const z = .62;
    _pf = -.5;
    _pz = .3;
    _pit = .35 + o.rear * .3 - o.bite * .2;
    tube(_fine([(0, -.75, z - .1), (0, 0, z), (0, .65, z + .05)], 2), [.4, .58, .68, .66, .5], k.c, belly: k.b, pat: _pat, sq: .8);
    for (final e in [-1.0, 1.0]) {
      final j = o.z > .2 ? 1.0 : 0.0;
      tube([(e * .45, -.6, .55), (e * 1.05, -.2 - j * .7, .6 - j * .1), (e * .95, -.85 - j * .8, .2), (e * 1.1, -.35 - j * 1.4, .08)], [.26, .19, .13, .09], k.c, pitch: false);
      tube([(e * .5, .5, .5), (e * .75, .7, .35), (e * .7, .95 + o.bite * .4, .08)], [.15, .11, .09], k.c, pitch: false);
      ball((e * .32, .72, z + .5), .2, k.c);
      ball((e * .36, .84, z + .54), .13, _w, bias: .2, n: 6);
      ball((e * .38, .93, z + .55), .07, _k, bias: .35, n: 6);
    }
    if (o.jaw > .1) tube([(0, .9, z), (0, 1.2 + o.bite * 1.5, z - .05)], [.09, .13], const Color(0xFFE0607A), n: 6);
  }

  void _turtle() {
    const z = .72;
    _pf = 0;
    _pz = z;
    _pit = o.rear * .35;
    for (final (e, f, ph) in [(-1.0, -.65, 0.0), (1.0, -.65, pi), (-1.0, .7, pi), (1.0, .7, 0.0)]) {
      leg(e * .8, f, .6, .24, k.c, ph, foot: 1.2, claws: 3, stride: .3);
    }
    tube([(0, 0, z - .22), (0, 0, z + .05), (0, 0, z + .45), (0, 0, z + .75)], [1.0, 1.15, .85, .4], k.a, n: 12, pat: (s, i) => s == 1 ? k.b : ((s + i).isEven ? Mesh3D.shade(k.a, 1.25) : null));
    final hf = 1.45 + o.bite * .75, hz = z + .25 - o.crouch * .2;
    tube([(0, .85, z), (0, hf, hz)], [.27, .22], k.c, belly: k.b);
    ball((0, hf + .05, hz + .02), .29, k.c);
    _beak(hf + .28, hz - .02, .2, .15, Mesh3D.shade(k.b, .85), hook: .08);
    eyes(.2, hf + .2, hz + .12, .06);
    if (k.has('glow')) {
      // Genbu: kabuğuna dolanan yılan
      tube(_fine([(-.7, -1.2, .6), (-.9, 0, 1.2), (0, .3, 1.75), (.6, -.1, 1.9), (.7, .5, 2.2)], 2), [.08, .13, .15, .16, .16, .16, .15, .15, .16], const Color(0xFFB8D86A));
    } else {
      spike((0, -1.05, z - .1), (sin(o.t * 4) * .15, -1.5, z - .3), .12, k.c);
    }
  }

  void _snail() {
    final worm = k.has('worm'), w = sin(o.gait);
    _pf = -.5;
    _pz = .3;
    _pit = 0;
    final up = .55 + o.rear * .7 - o.bite * .2, hf = 1.25 + o.bite * .7;
    if (worm) {
      final pts = <_P>[for (var i = 0; i < 7; i++) (0, -1.7 + i * .42, .38 + max(0.0, sin(o.gait - i * 1.1)) * .35 * o.walk), (0, hf - .3, up)];
      tube(_fine(pts, 2), [for (var i = 0; i < 15; i++) i.isOdd ? .42 : .34], k.c, belly: k.b, pat: (s, i) => s % 4 == 1 && i < 4 ? k.a : null);
      for (var i = 0; i < 12; i++) {
        final f = -1.6 + i * .22;
        spike(((i % 3 - 1) * .2, f, .7), ((i % 3 - 1) * .45, f, 1.2), .035, k.a);
      }
      ball((0, hf, up + .05), .4, k.a);
      eyes(.22, hf + .3, up + .15, .09, iris: _w);
    } else {
      tube([(0, -1.4, .12), (0, -.3, .24 + w * .02), (0, .7, .3), (0, hf, up)], [.1, .42, .42, .3], k.c, belly: k.b, sq: .75);
      // Koni kabuk
      tube([(0, .55, .85), (0, 0, .95), (0, -.7, .9), (0, -1.5, .8)], [.35, .7, .45, .06], k.a, n: 12, pat: (s, i) => (s * 3 + i) % 4 == 0 ? _w : null);
      for (final e in [-1.0, 1.0]) {
        tube([(e * .12, hf + .1, up + .15), (e * .25, hf + .3, up + .7)], [.06, .05], k.c, n: 6);
        ball((e * .25, hf + .32, up + .76), .1, _w, n: 6);
        ball((e * .26, hf + .4, up + .77), .055, _k, bias: .15, n: 6);
      }
      if (o.jaw > .1) spike((0, hf + .2, up), (0, hf + .8 + o.bite * .5, up - .05), .08, _red);
    }
  }
}
