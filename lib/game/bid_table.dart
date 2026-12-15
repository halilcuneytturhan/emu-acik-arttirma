import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'session.dart';

/// Bütçe sınırına gelindiğinde oyuncuya gösterilen kısa uyarı.
enum BidNotice { budgetCap }

/// Bir açık artırma kapandığında (satış veya satılmadı) masadaki paraların
/// nereye gideceği için ekrana verilen özet.
class LotClosed {
  const LotClosed({required this.offers, required this.sold});

  /// Kapanıştan hemen önce koltuk → havuzdaki teklif.
  final Map<int, int> offers;

  /// Satış olduysa kazanan ve fiyat; kimse teklif vermediyse null.
  final SoldEvent? sold;
}

/// Dokunarak teklif verme mekaniği (oyun kuralları değil, etkileşim katmanı).
///
/// * Sırası gelen oyuncunun ilk dokunuşu mevcut en yüksek teklifi 1 EMU artırır
///   (açılışta 1 EMU); sonraki her dokunuş +1 EMU.
/// * Her dokunuş [window] (3 sn) sayacını yeniden başlatır. Yeni dokunuş
///   gelmezse teklif [AuctionSession.bid] ile TEK SEFER gönderilir.
/// * Sıra gelince hiç dokunulmazsa [decisionWindow] sonunda pas sayılır;
///   seçeneği açan oyuncu ise (henüz teklif yokken) zorunlu 1 ile açar.
/// * [paused] iken (ürün tanıtımı, kazanma animasyonu, el değiştirme) hiçbir
///   sayaç işlemez ve dokunuş kabul edilmez.
///
/// Kurallar yine oyun motorunda (ve online'da sunucuda) doğrulanır.
class BidTable extends ChangeNotifier {
  BidTable(this.session, {this.window = const Duration(seconds: 3), this.decisionWindow = const Duration(seconds: 5)}) {
    _lot = session.lotIndex;
    _soldSerial = session.lastSold?.serial ?? 0;
    _seedFromSession();
    session.addListener(_onSession);
  }

  final AuctionSession session;

  /// Dokunuştan sonra teklifin kesinleşme süresi.
  final Duration window;

  /// Sıra gelince ilk dokunuş için tanınan süre; dolarsa pas.
  final Duration decisionWindow;

  /// Açık artırma kapanınca, sayaçlar sıfırlanmadan önce senkron çağrılır.
  void Function(LotClosed event)? onLotClosed;

  /// Teklif süresi geçerli bir teklifle bittiğinde (parıltı/ses için).
  VoidCallback? onTimerDone;

  /// Süre teklifsiz dolup otomatik pas geçildiğinde.
  VoidCallback? onTimeoutPass;

  /// Açan oyuncu teklif vermeden süre doldu: zorunlu 1 ile açıldı.
  void Function(int seat)? onForcedOpen;

  final Map<int, int> _offers = {};
  int _lot = 0;
  int _soldSerial = 0;
  int? _tapSeat;
  int _draft = 0;
  Timer? _timer;
  DateTime? _deadline;
  Duration _span = Duration.zero;
  int _epoch = 0;
  bool _sending = false;
  bool _disposed = false;
  bool _paused = false;
  String? _turnKey;
  BidNotice? _notice;

  // ---- okunan değerler ----

  /// Koltuğun bu açık artırmadaki havuz teklifi (kesinleşmemiş dokunuşlar dahil).
  int offer(int seat) => seat == _tapSeat && _draft > 0 ? _draft : (_offers[seat] ?? 0);

  /// Kesinleşmiş (motorun kabul ettiği) teklif.
  int committed(int seat) => _offers[seat] ?? 0;

  /// Teklif için ayrılan para düşülmüş, anlık kullanılabilir bütçe.
  int available(int seat) => max(0, session.budget(seat) - offer(seat));

  /// Bir sonraki dokunuşun getireceği teklif.
  int get nextBid => _draft > 0 ? _draft + 1 : session.price + 1;

  /// Bu cihazda şu an dokunabilecek koltuk.
  int? get actingSeat => session.canAct && !_sending && !_paused ? session.turn : null;

  /// Havuzdaki en yüksek tutar (kesinleşmemiş dokunuşlar dahil).
  int get poolHigh => max(session.price, _draft);

  /// Havuzdaki en yüksek tutarın sahibi.
  int get poolLeader => _draft > session.price && _tapSeat != null ? _tapSeat! : session.highBidder;

  bool get atCap {
    final t = actingSeat;
    return t != null && nextBid > session.maxBid(t);
  }

  bool get paused => _paused;
  bool get timing => _timer != null;
  bool get hasDraft => _draft > 0;
  DateTime? get deadline => _deadline;

  /// Mevcut sayacın toplam süresi (gösterge için).
  Duration get span => _span;

  /// Her dokunuşta / yeni sırada artar; kum saati animasyonunu yeniden başlatır.
  int get epoch => _epoch;

  bool get sending => _sending;
  BidNotice? get notice => _notice;

  /// Kalan süre (sayaç yoksa null).
  Duration? get remaining {
    final d = _deadline;
    if (d == null) return null;
    final r = d.difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  // ---- işlemler ----

  /// Ürün tanıtımı / kazanma animasyonu / el değiştirme sırasında sayaçları
  /// durdurur. Devam edince sırası gelen oyuncunun karar süresi baştan başlar.
  set paused(bool v) {
    if (_paused == v) return;
    _paused = v;
    if (v) {
      _stopTimer();
    } else {
      _turnKey = null;
      _maybeStartDecision();
    }
    _notify();
  }

  /// Artı butonu. Para eklendiyse true (animasyon ve ses için).
  bool tap() {
    final seat = actingSeat;
    if (seat == null) return false;
    if (_tapSeat != seat) {
      _tapSeat = seat;
      _draft = 0;
    }
    final next = nextBid;
    if (next > session.maxBid(seat)) {
      _notice = BidNotice.budgetCap;
      _notify();
      return false;
    }
    _draft = next;
    _notice = null;
    _restart(window, _expire);
    _notify();
    return true;
  }

  /// ONAYLA düğmesi: teklif süresini beklemeden hemen gönderir; sıra rakibe geçer.
  bool get canConfirm => _draft > 0 && _tapSeat != null && _tapSeat == actingSeat && _timer != null;

  void confirm() {
    if (!canConfirm) return;
    _timer!.cancel();
    _expire();
  }

  /// Sırası gelen oyuncu seçeneği açıyor (henüz kimse teklif vermedi):
  /// pas geçemez, en az 1 vermek zorundadır.
  bool get mustOpen {
    final t = actingSeat;
    return t != null && session.highBidder < 0 && session.maxBid(t) >= 1;
  }

  /// Pas: yalnızca bu açık artırmadan çekilir. Açan oyuncu pas geçemez;
  /// onun pası (ya da süresinin dolması) 1 ile açmak sayılır.
  Future<void> pass() async {
    final seat = actingSeat;
    if (seat == null) return;
    final forced = mustOpen;
    _stopTimer();
    _clearDraft();
    _sending = true;
    if (forced) onForcedOpen?.call(seat);
    _notify();
    try {
      if (forced) {
        await session.bid(1);
      } else {
        await session.pass();
      }
    } finally {
      _sending = false;
      _notify();
    }
  }

  void _restart(Duration d, void Function() onDone) {
    _timer?.cancel();
    _epoch++;
    _span = d;
    _deadline = DateTime.now().add(d);
    _timer = Timer(d, onDone);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
  }

  void _clearDraft() {
    _tapSeat = null;
    _draft = 0;
  }

  /// Sıra bu cihazdaki bir oyuncuya geldi: karar süresi başlar.
  void _maybeStartDecision() {
    final seat = actingSeat;
    if (seat == null) return;
    final key = '${session.lotIndex}:$seat:${session.price}';
    if (key == _turnKey) return;
    _turnKey = key;
    if (_tapSeat == seat && _draft > 0) return;
    _restart(decisionWindow, _decisionExpired);
  }

  Future<void> _decisionExpired() async {
    _timer = null;
    _deadline = null;
    if (_disposed || actingSeat == null || _draft > 0) {
      _notify();
      return;
    }
    if (!mustOpen) onTimeoutPass?.call();
    await pass();
  }

  Future<void> _expire() async {
    _timer = null;
    _deadline = null;
    final seat = _tapSeat;
    if (_disposed || seat == null || session.turn != seat || !session.canAct || _sending || _paused) {
      _notify();
      return;
    }
    final amount = _draft;
    if (amount <= session.price || amount > session.maxBid(seat)) {
      _clearDraft();
      _notify();
      return;
    }
    onTimerDone?.call();
    _sending = true;
    _notify();
    try {
      await session.bid(amount);
    } finally {
      _sending = false;
      _notify();
    }
  }

  // ---- oturumu izleme ----

  void _seedFromSession() {
    final hb = session.highBidder;
    if (hb >= 0 && session.price > 0) _offers[hb] = session.price;
  }

  void _onSession() {
    if (_disposed) return;
    if (session.lotIndex != _lot) {
      final sold = session.lastSold;
      final isNew = sold != null && sold.serial != _soldSerial;
      if (isNew) _soldSerial = sold.serial;
      final snapshot = <int, int>{
        for (var i = 0; i < session.seats.length; i++)
          if (offer(i) > 0) i: offer(i),
      };
      if (isNew) {
        // Yalnızca kazananın parası havuzda kalır; diğerleri geri döner.
        snapshot[sold.winner] = sold.price;
      }
      _lot = session.lotIndex;
      _offers.clear();
      _clearDraft();
      _stopTimer();
      _notice = null;
      _turnKey = null;
      onLotClosed?.call(LotClosed(offers: snapshot, sold: isNew ? sold : null));
      _seedFromSession();
      _maybeStartDecision();
      _notify();
      return;
    }
    final hb = session.highBidder;
    if (hb >= 0 && _offers[hb] != session.price) {
      _offers[hb] = session.price;
      if (hb == _tapSeat && _draft <= session.price) _clearDraft();
      _notice = null;
    }
    // Pas geçenlerin teklifleri havuzdan döner.
    for (final p in session.passedSeats) {
      if (p == hb) continue;
      _offers.remove(p);
      if (p == _tapSeat) _clearDraft();
    }
    if (_tapSeat != null && session.turn != _tapSeat) {
      _clearDraft();
      _stopTimer();
    }
    if (actingSeat == null && _timer != null && _draft == 0) _stopTimer();
    _maybeStartDecision();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    session.removeListener(_onSession);
    super.dispose();
  }
}
