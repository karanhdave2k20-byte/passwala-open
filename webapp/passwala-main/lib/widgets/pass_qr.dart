import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// A QR code every scanner can read: always black on white with a white edge,
/// also in dark mode. Do not use theme colours here.
class PassQr extends StatelessWidget {
  const PassQr(this.data, {super.key, this.size = 200});

  final String data;
  final double size;

  static const _black = Color(0xFF000000);
  static const _white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFDDE5E8)),
    ),
    child: QrImageView(
      data: data,
      size: size,
      padding: EdgeInsets.zero,
      backgroundColor: _white,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: _black),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: _black,
      ),
    ),
  );
}
