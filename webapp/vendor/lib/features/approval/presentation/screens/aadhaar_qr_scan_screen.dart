import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/theme/vendor_colors.dart';

/// Opens the scanner, then has the server check the QR. True when verified.
Future<bool> scanAndVerifyAadhaar(BuildContext context) async {
  final qr = await Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => const AadhaarQrScanScreen()),
  );
  if (qr == null || !context.mounted) return false;
  final ok = await runOnServer(
    context,
    () => VendorApi.instance.verifyAadhaarQr(qr),
  );
  if (ok && context.mounted) {
    showVendorMessage(context, 'Aadhaar verified.', error: false);
  }
  return ok;
}

/// Scans the Secure QR on the owner's Aadhaar (letter, PVC card, e-Aadhaar
/// or mAadhaar). Returns the scanned text; the server checks UIDAI's
/// signature. A photo or screenshot of the QR works too.
class AadhaarQrScanScreen extends StatefulWidget {
  const AadhaarQrScanScreen({super.key});

  @override
  State<AadhaarQrScanScreen> createState() => _AadhaarQrScanScreenState();
}

class _AadhaarQrScanScreenState extends State<AadhaarQrScanScreen> {
  final _camera = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _take(BarcodeCapture? capture) {
    final raw = (capture?.barcodes ?? const <Barcode>[])
        .map((b) => b.rawValue ?? '')
        .firstWhere((v) => v.trim().isNotEmpty, orElse: () => '');
    if (raw.isEmpty || _done) return;
    _done = true;
    Navigator.of(context).pop(raw.trim());
  }

  Future<void> _fromPhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    final capture = await _camera.analyzeImage(
      file.path,
      formats: const [BarcodeFormat.qrCode],
    );
    if (!mounted) return;
    if (capture == null || capture.barcodes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No QR code found in this photo. Crop it to the QR and try again.',
          ),
        ),
      );
      return;
    }
    _take(capture);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          'Scan Aadhaar QR',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 17,
            color: Colors.white,
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _camera, onDetect: _take),
          // Frame to aim at the QR.
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: VendorColors.glow, width: 3),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: VendorColors.cardBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.shieldCheck,
                          color: VendorColors.success,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Point at the big QR code on your Aadhaar',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: VendorColors.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Works with the Aadhaar letter, PVC card, e-Aadhaar PDF or mAadhaar app. '
                      'We keep only your name and the last 4 digits; not your photo, address or birth date.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        height: 1.4,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('aadhaar-qr-photo'),
                        onPressed: _fromPhoto,
                        icon: const Icon(LucideIcons.image, size: 18),
                        label: Text(
                          'Choose a photo or screenshot',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: VendorColors.primaryOrange,
                          side: const BorderSide(color: VendorColors.glow),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
