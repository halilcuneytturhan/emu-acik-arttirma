import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../widgets/joy_settings.dart';

/// Futboldaki gibi isteğe bağlı yatay oynama: telefon yan çevrilince saha
/// 90° döner (kendi kalen solda), joystick de sahaya göre çevrilir.
bool isLand(BuildContext c) {
  final s = MediaQuery.sizeOf(c);
  return s.width > s.height;
}

/// Yatay oynanabilen açık ekranlar ve bulundukları sayfa.
final _owners = <Object, Route<dynamic>?>{};

/// Yataydan çıkılıyor: telefon dikeye dönene kadar [PortraitExit] perdesi durur.
final ValueNotifier<bool> landExit = ValueNotifier(false);

void allowLandscape(Object owner) {
  _owners[owner] = landRoutes._pages.lastOrNull;
  landExit.value = false;
  unawaited(
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]),
  );
}

/// Ekran kapanınca dikeye kilitler; yerine gelen ya da alttaki ekran da yatay
/// oynanabiliyorsa dokunmaz.
void portraitOnly(Object owner) {
  if (_owners.containsKey(owner)) _leave((o, _) => o == owner);
}

void _leave(bool Function(Object, Route<dynamic>?) gone) {
  final before = _owners.length;
  _owners.removeWhere(gone);
  if (_owners.length == before || _owners.isNotEmpty) return;
  final v = WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
  if (v.width > v.height) landExit.value = true;
  unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
}

/// Maç sayfası kapanmaya başladığı anda dikeye döner; eskiden geçiş animasyonu
/// bitene kadar arkadaki dikey menü yan ekrana basılıyordu.
final landRoutes = LandRoutes();

class LandRoutes extends NavigatorObserver {
  final _pages = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _pages.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (i >= 0) _pages.removeAt(i);
    if (newRoute is PageRoute) i >= 0 ? _pages.insert(i, newRoute) : _pages.add(newRoute);
    // Yeni ekran da yatay oynanabiliyor olabilir: kurulmasını bekle.
    if (oldRoute != null) WidgetsBinding.instance.addPostFrameCallback((_) => _leave((_, r) => r == oldRoute));
  }

  void _gone(Route<dynamic> route) {
    if (_pages.remove(route)) _leave((_, r) => r == route);
  }
}

/// Yataydan çıkışta uygulama hemen dikey ölçüde dizilir ve telefon dönene kadar
/// koyu bir perdenin arkasında bekler: bozuk yatay menü hiç görünmez.
class PortraitExit extends StatefulWidget {
  const PortraitExit({super.key, required this.child});
  final Widget child;

  @override
  State<PortraitExit> createState() => _PortraitExitState();
}

class _PortraitExitState extends State<PortraitExit> {
  Timer? _giveUp;

  @override
  void initState() {
    super.initState();
    landExit.addListener(_changed);
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    landExit.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _giveUp?.cancel();
    // Dönmeyen ekranlarda (tablet penceresi) perde kapalı kalmasın.
    if (landExit.value) _giveUp = Timer(const Duration(milliseconds: 1200), () => landExit.value = false);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final wait = landExit.value && mq.size.width > mq.size.height;
    if (landExit.value && !wait) WidgetsBinding.instance.addPostFrameCallback((_) => landExit.value = false);
    final size = wait ? mq.size.flipped : mq.size;
    return Stack(
      fit: StackFit.expand,
      children: [
        MediaQuery(
          data: wait ? mq.copyWith(size: size, padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero) : mq,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            child: widget.child,
          ),
        ),
        IgnorePointer(
          ignoring: !wait,
          child: AnimatedOpacity(
            opacity: wait ? 1 : 0,
            // İnerken anında, telefon dikeye dönünce yumuşakça açılır.
            duration: wait ? Duration.zero : const Duration(milliseconds: 220),
            child: const ColoredBox(color: Color(0xFF100C18)),
          ),
        ),
      ],
    );
  }
}

/// Dikte olduğu gibi; yatayda skorbordun altında dönmüş saha.
Widget sportCanvas(BuildContext c, CustomPainter Function(double top) make, double top) {
  // 3 boyutta saha tuvali dönmez: kamera sahaya yandan bakar.
  if (JoySettings.view3d) {
    sportLand = false;
    return CustomPaint(painter: make(top), size: Size.infinite);
  }
  sportLand = isLand(c);
  if (!sportLand) return CustomPaint(painter: make(top));
  final pad = MediaQuery.paddingOf(c);
  // Tuval tüm ekranı kaplar (şehir köşelere kadar uzansın); skorbord payı
  // (üstte 64, altta 12) sahayı yerleştirirken bırakılır. Dönük tuvalde
  // ekranın üstü tuvalin solu, altı sağıdır.
  sportLandInsets = (pad.top + 64, 12);
  return RotatedBox(quarterTurns: 1, child: CustomPaint(painter: make(0), size: Size.infinite));
}

/// Yatay tuvalde sahanın solunda/sağında bırakılacak pay (ekranda üst/alt).
(double, double) sportLandInsets = (0, 0);

/// Ekrandaki joystick yönü → saha yönü.
Offset landJoy(BuildContext c, Offset j) => isLand(c) ? Offset(j.dy, -j.dx) : j;

/// Yatayda saha dönükken insanlar (yüzlü figürler) ekranda dik kalsın diye
/// kendi ayak noktaları etrafında geri döndürülür.
bool sportLand = false;

void upright(Canvas c, Offset at, void Function() draw) {
  if (!sportLand) return draw();
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(-pi / 2);
  c.translate(-at.dx, -at.dy);
  draw();
  c.restore();
}

/// [upright] içinde, ekranda aynı yönü göstermesi gereken bir vektör.
Offset uprightDir(Offset d) => sportLand ? Offset(-d.dy, d.dx) : d;

/// [upright] içinde, ekranda aynı yerde kalması gereken bir nokta.
Offset uprightPt(Offset at, Offset p) => sportLand ? at + uprightDir(p - at) : p;

/// İsim şeridi: dikeyde skor tablosunun altında boydan boya; yatayda futboldaki
/// oyuncu kartı gibi sol üstte, sahanın solundaki tribün boşluğunda küçük bir blok.
Widget nameStripAt(BuildContext context, Widget strip) {
  final pad = MediaQuery.paddingOf(context);
  if (!isLand(context)) return Positioned(top: pad.top + 70, left: 6, right: 6, child: strip);
  final w = (MediaQuery.sizeOf(context).width * 0.22).clamp(120.0, 190.0);
  return Positioned(
    top: pad.top + 56,
    left: pad.left + 8,
    width: w,
    height: MediaQuery.sizeOf(context).height * 0.36,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topLeft,
      child: SizedBox(width: w, child: strip),
    ),
  );
}

/// Skor tablosu: yatayda futboldaki gibi sahanın üstündeki tribün bandına
/// sığacak kadar küçülür (saha çizgilerine binmez).
Widget scoreboardAt(BuildContext context, Widget board) {
  final pad = MediaQuery.paddingOf(context);
  if (!isLand(context)) {
    // Simetrik boşluk: bar ekranın tam ortasında (kapat ve duraklat düğmeleri arasında).
    return Positioned(top: pad.top + 8, left: 56, right: 56, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: board)));
  }
  final s = MediaQuery.sizeOf(context);
  return Positioned(
    top: pad.top + 4,
    left: 0,
    right: 0,
    height: s.height * 0.16,
    child: Center(
      child: SizedBox(width: s.width * 0.5, child: FittedBox(fit: BoxFit.scaleDown, child: board)),
    ),
  );
}

/// Alt tuş sırası: dikeyde [sol, orta, sağ]; yatayda futboldaki gibi orta tuş
/// sahanın ortasına düşmesin diye sağ tuşun hemen üstüne çıkar.
List<Widget> orbRow(BuildContext context, Widget left, Widget mid, Widget right) {
  if (!isLand(context)) {
    // Dar telefonda (320 dp) üç tuş birlikte küçülür; yoksa sağdaki taşıyordu.
    final need = 332.0 * max(1.0, JoySettings.buttons);
    return [
      Expanded(
        child: LayoutBuilder(
          builder: (_, c) {
            final row = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [left, const Spacer(), Padding(padding: const EdgeInsets.only(bottom: 60), child: mid), const Spacer(), right]);
            return c.maxWidth >= need ? row : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomCenter, child: SizedBox(width: need, child: row));
          },
        ),
      ),
    ];
  }
  final side = landSideWidth(context) - 22;
  return [
    SizedBox(width: side, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: left)),
    const Spacer(),
    SizedBox(
      width: side,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomRight,
        child: Column(mainAxisSize: MainAxisSize.min, children: [mid, const SizedBox(height: 4), right]),
      ),
    ),
  ];
}

/// Yatayda sahanın (panolar dahil) iki yanında kalan boşluğun genişliği.
/// Futboldaki yatay çerçeveyle aynı hesap (saha 60 x 40 m + pano payı).
double landSideWidth(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  final pad = MediaQuery.paddingOf(context);
  final scale = min(s.width / 65.6, (s.height - pad.top - 64 - 12) / 45.6);
  return max(90.0, (s.width - 65.6 * scale) / 2);
}

/// Dikeyde çubuk (150) + tuş kümesi (206) ve arada küçük pay.
const _rowWidth = 360.0;

/// Alt kontrol sırası: dikeyde [sol, boşluk, sağ]; yatayda iki grup da
/// sahanın yanındaki boşluğa sığacak kadar küçülür, tuşlar stadı ve
/// panoları kapatmaz.
Widget sideRow(BuildContext context, Widget left, Widget right, {double inset = 14}) {
  if (!isLand(context)) {
    final row = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [left, const Spacer(), right]);
    // Dar telefonda (iPhone SE, mini, 360 dp) çubuk ve tuşlar birlikte küçülür;
    // yoksa sağdaki tuş ekranın dışına taşıyordu.
    return LayoutBuilder(
      builder: (_, c) => c.maxWidth >= _rowWidth
          ? row
          : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomCenter, child: SizedBox(width: _rowWidth, child: row)),
    );
  }
  final side = landSideWidth(context) - inset - 4;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      SizedBox(width: side, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: left)),
      const Spacer(),
      SizedBox(width: side, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomRight, child: right)),
    ],
  );
}

/// Maç öncesi seçim kartları: dikeyde alt alta, yatayda iki sütun.
List<Widget> pickCards(BuildContext context, List<Widget> cards) {
  if (!isLand(context)) return cards;
  return [
    for (var i = 0; i < cards.length; i += 2)
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: cards[i]),
          const SizedBox(width: 12),
          Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
        ],
      ),
  ];
}
