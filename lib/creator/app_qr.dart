import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Uygulamanın tanıtım/indirme sayfası (QR bu adrese gider).
const kAppSiteUrl = 'https://halilcuneytturhan.github.io/emuacikartirma/';

/// Küçük, beyaz zeminli uygulama karekodu ve altında kısa yazı.
class AppQr extends StatelessWidget {
  const AppQr({super.key, this.size = 64, this.label = 'Sen de oyna'});
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        QrImageView(
          data: kAppSiteUrl,
          size: size,
          padding: EdgeInsets.zero,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF1A0408)),
          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF1A0408)),
        ),
        if (label != null) ...[
          const SizedBox(height: 3),
          Text(
            label!,
            style: TextStyle(
              fontSize: (size * 0.14).clamp(8.0, 12.0),
              fontWeight: FontWeight.w900,
              color: const Color(0xFF1A0408),
              letterSpacing: 0.2,
            ),
          ),
        ],
      ],
    ),
  );
}
