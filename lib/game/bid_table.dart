import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'session.dart';

/// Geçerli teklif olmadan süre biterse ya da bütçe sınırına gelinirse
/// oyuncuya gösterilen kısa uyarı.
enum BidNotice { belowMin, budgetCap }

/// Bir açık artırma kapandığında (satış veya satılmadı) masadaki paraların
/// nereye gideceği için ekrana verilen özet.
class LotClosed {
  const LotClosed({required this.offers, required this.sold});

  /// Kapanıştan hemen önce koltuk → masadaki teklif.
  final Map<int, int> offers;

  /// Satış olduysa kazanan ve fiyat; kimse teklif vermediyse null.
  final SoldEvent? sold;
}

/// Dokunarak teklif verme mekaniği (oyun kuralları değil, etkileşim katmanı).
///
/// * Sırası gelen oyuncu artı butonuna her dokunduğunda teklifine 1 EMU eklenir.
/// * Her dokunuş 3 saniyelik sayacı yeniden başlatır; ayrı onay butonu yoktur.
/// * Süre dolunca teklif mevcut en yüksek tekliften büyükse [AuctionSession.bid]
///   ile TEK SEFER gönderilir; değilse uyarı gösterilir, para masada kalır.
/// * Oyuncu tekrar sıraya geldiğinde önceki geçerli teklifinin üzerinden devam eder.
///
/// Kurallar yine oyun motorunda (ve online'da sunucuda) doğrulanır; bu sınıf
/// yalnızca geçerli olabilecek işlemleri gönderir.
class BidTable extends ChangeNotifier {
  BidTable(this.session, {this.window = const Duration(seconds: 3)}) {
    _lot = session.lotIndex;
    _soldSerial = session.lastSold?.serial ?? 0;
    _seedFromSession();
    session.addListener(_onSession);
  }

  final AuctionSession session;

  /// Teklif kesinleşme süresi.
  final Duration window;

  /// Açık artırma kapanınca, sayaçlar sıfırlanmadan önce senkron çağrılır.
  void Function(LotClosed event)? onLotClosed;

  /// Süre geçerli bir teklifle bittiğinde çağrılır (parıltı/ses için).
  VoidCallback? onTimerDone;

  final Map<int, int> _offers = {};
  int _lot = 0;
  int _soldSerial = 0;
  int? _tapSeat;
  int _taps = 0;
  Timer? _timer;
  DateTime? _deadline;
  int _epoch = 0;
  bool _sending = false;
  bool _disposed = false;
  BidNotice? _notice;

  // ---- okunan değerler ----

  /// Koltuğun bu açık artırmada masadaki toplam teklifi (henüz
  /// kesinleşmemiş dokunuşlar dahil).
  int offer(int seat) => (_offers[seat] ?? 0) + (seat == _tapSeat ? _taps : 0);

  /// Kesinleşmiş (motorun kabul ettiği) teklif.
  int committed(int seat) => _offers[seat] ?? 0;

  /// Teklif için ayrılan para düşülmüş, anlık kullanılabilir bütçe.
  int available(int seat) => max(0, session.budget(seat) - offer(seat));

  /// Geçerli olması için ulaşılması gereken en düşük teklif.
  int get minBid => session.price + 1;

  /// Bu cihazda şu an dokunabilecek koltuk.
  int? get actingSeat => session.canAct && !_sending ? session.turn : null;

  /// Sıradaki oyuncunun masadaki teklifi.
  int get draft {
    final t = session.turn;
    return t == null ? 0 : offer(t);
  }

  bool get draftValid {
    final t = session.turn;
    return t != null && draft > session.price && draft <= session.maxBid(t);
  }

  /// Bir dokunuş daha bütçe sınırını aşar mı?
  bool get atCap {
    final t = actingSeat;
    return t != null && offer(t) >= session.maxBid(t);
  }

  bool get timing => _timer != null;
  DateTime? get deadline => _deadline;

  /// Her dokunuşta artar; kum saati animasyonunu yeniden başlatır.
  int get epoch => _epoch;

  bool get sending => _sending;
  BidNotice? get notice => _notice;

  // ---- işlemler ----

  /// Artı butonu. Para eklendiyse true (animasyon ve ses için).
  bool tap() {
    final seat = actingSeat;
    if (seat == null) return false;
    if (_tapSeat != seat) {
      _tapSeat = seat;
      _taps = 0;
    }
    if (offer(seat) >= session.maxBid(seat)) {
      _notice = BidNotice.budgetCap;
      _notify();
      return false;
    }
    _taps++;
    _notice = null;
    _restartTimer();
    _notify();
    return true;
  }

  /// Pas: yalnızca bu açık artırmadan çekilir.
  Future<void> pass() async {
    final seat = actingSeat;
    if (seat == null) return;
    _stopTimer();
    _sending = true;
    _notify();
    try {
      await session.pass();
    } finally {
      _sending = false;
      _clearTapsIfNotTurn();
      _notify();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _epoch++;
    _deadline = DateTime.now().add(window);
    _timer = Timer(window, _expire);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
  }

  Future<void> _expire() async {
    _timer = null;
    _deadline = null;
    final seat = _tapSeat;
    if (_disposed || seat == null || session.turn != seat || !session.canAct || _sending) {
      _notify();
      return;
    }
    final amount = offer(seat);
    if (amount <= session.price) {
      // Geçersiz: onaylanmaz; oyuncu artırmalı ya da pas geçmeli.
      _notice = BidNotice.belowMin;
      _notify();
      return;
    }
    if (amount > session.maxBid(seat)) {
      _notice = BidNotice.budgetCap;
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
    // Eski kayıt/sunucu açılış teklifi varsa masaya yansıt.
    final hb = session.highBidder;
    if (hb >= 0 && session.price > 0) _offers[hb] = session.price;
  }

  void _clearTaps() {
    _tapSeat = null;
    _taps = 0;
    _stopTimer();
  }

  void _clearTapsIfNotTurn() {
    if (_tapSeat != null && session.turn != _tapSeat) _clearTaps();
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
      if (isNew) snapshot[sold.winner] = sold.price;
      onLotClosed?.call(LotClosed(offers: snapshot, sold: isNew ? sold : null));
      _lot = session.lotIndex;
      _offers.clear();
      _clearTaps();
      _notice = null;
      _seedFromSession();
      _notify();
      return;
    }
    // Yeni en yüksek teklif: masaya kesinleşmiş olarak yaz.
    final hb = session.highBidder;
    if (hb >= 0 && _offers[hb] != session.price) {
      final total = offer(hb);
      _offers[hb] = session.price;
      if (hb == _tapSeat) {
        // Gönderilen dokunuşlar artık kesinleşmiş teklifin parçası.
        _taps = max(0, total - session.price);
        if (_taps == 0) _tapSeat = null;
      }
      _notice = null;
    }
    // Pas geçenlerin paraları kendilerine döner.
    for (final p in session.passedSeats) {
      if (p == hb) continue;
      _offers.remove(p);
      if (p == _tapSeat) _clearTaps();
    }
    _clearTapsIfNotTurn();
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
