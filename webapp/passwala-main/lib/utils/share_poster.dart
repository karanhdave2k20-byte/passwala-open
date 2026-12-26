import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/event_ticket_model.dart';
import '../services/deep_links.dart';
import '../theme/pass_theme.dart';
import 'format.dart';

/// The picture sent with a shared ticket or a split bill: always light, so the
/// QR code can be scanned from any phone.
Future<Uint8List> drawSharePoster({
  required String heading,
  required String title,
  required List<(String, String)> rows,
  String? big,
  String? bigLabel,
  String? qr,
  String? code,
  String? note,
}) async {
  const w = 1080.0, pad = 64.0, inner = w - 2 * pad, qrSize = 520.0;
  const ink = Color(0xFF14262B), grey = Color(0xFF5B6C72);
  const accent = PassColor(0xFF08727B, 0xFF08727B);

  TextPainter text(String s, double size, FontWeight weight, Color color,
      {double width = inner, TextAlign align = TextAlign.left, int lines = 3}) =>
      TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: size,
            fontWeight: weight,
            color: color,
            height: 1.3,
          ),
        ),
        textAlign: align,
        textDirection: TextDirection.ltr,
        maxLines: lines,
        ellipsis: '…',
      )..layout(minWidth: width, maxWidth: width);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  // Drawn after the height is known: the page goes under everything.
  final draw = <void Function()>[];
  var y = 0.0;
  void put(TextPainter p, {double x = pad, double gap = 0}) {
    final top = y;
    draw.add(() => p.paint(canvas, Offset(x, top)));
    y += p.height + gap;
  }

  y = 52;
  put(text(heading, 32, FontWeight.w700, ink), gap: 74);
  put(text(title, 56, FontWeight.w800, ink), gap: 26);
  for (final (label, value) in rows) {
    final l = text(label, 30, FontWeight.w500, grey, width: 250);
    final v = text(value, 34, FontWeight.w600, ink, width: inner - 260);
    final top = y;
    draw.add(() {
      l.paint(canvas, Offset(pad, top + 3));
      v.paint(canvas, Offset(pad + 260, top));
    });
    y += math.max(l.height, v.height) + 14;
  }
  if (big != null) {
    y += 16;
    if (bigLabel != null) {
      put(text(bigLabel, 30, FontWeight.w500, grey, align: TextAlign.center));
    }
    put(text(big, 84, FontWeight.w800, accent, align: TextAlign.center, lines: 1));
  }
  if (qr != null) {
    y += 34;
    final top = y;
    final painter = QrPainter(
      data: qr,
      version: QrVersions.auto,
      gapless: true,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF000000)),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF000000),
      ),
    );
    draw.add(() {
      final box = Rect.fromLTWH((w - qrSize) / 2 - 36, top, qrSize + 72, qrSize + 72);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(36)),
        Paint()
          ..color = const Color(0xFFCAD6D9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.save();
      canvas.translate(box.left + 36, box.top + 36);
      painter.paint(canvas, const Size(qrSize, qrSize));
      canvas.restore();
    });
    y += qrSize + 72 + 22;
  }
  if (code != null) {
    put(text(code, 42, FontWeight.w800, ink, align: TextAlign.center, lines: 1), gap: 8);
  }
  if (note != null) {
    put(text(note, 30, FontWeight.w500, grey, align: TextAlign.center, lines: 5));
  }
  y += 56;

  final page = Rect.fromLTWH(0, 0, w, y);
  canvas.drawRect(page, Paint()..color = const Color(0xFFFFFFFF));
  const bar = Rect.fromLTWH(0, 0, w, 146);
  canvas.drawRect(
    bar,
    Paint()
      ..shader = const LinearGradient(
        colors: [
          PassColor(0xFFD9FAFA, 0xFFD9FAFA),
          PassColor(0xFF6FE0E5, 0xFF6FE0E5),
        ],
      ).createShader(bar),
  );
  for (final d in draw) {
    d();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w.toInt(), y.ceil());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return png!.buffer.asUint8List();
}

/// Everything a shared ticket says: date, place, booking ID and the app link.
class TicketShare {
  TicketShare(this.ticket);

  final EventTicketModel ticket;

  bool get _usable => ticket.id != null && ticket.status == 'Upcoming';

  String get _title => ticket.event?.title ?? 'Event';

  DateTime? get when => ticket.sessionAt ?? ticket.event?.startDateTime;

  String? get _place {
    final parts = [ticket.event?.venue, ticket.event?.city]
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty);
    return parts.isEmpty ? null : parts.join(', ');
  }

  String get _passes =>
      '${ticket.ticketQuantity} × ${ticket.ticketType ?? 'General Admission'}';

  static const _rule =
      'Show this QR code at the entry. It works once, from 1 hour before the event.';

  String get text => [
    '🎟️ $_title',
    if (when != null) '📅 ${Fmt.date(when)}, ${Fmt.time(when)}',
    if (_place != null) '📍 $_place',
    '👥 $_passes',
    if (ticket.id != null) '🔖 Booking ID: ${ticket.id}',
    if (_usable) ...['', _rule],
    if (ticket.event?.id != null) ...[
      '',
      'Event and Passwala app: ${DeepLinks.eventLink(ticket.event!.id!)}',
    ],
  ].join('\n');

  Future<Uint8List> image() => drawSharePoster(
    heading: 'PASSWALA EVENT PASS',
    title: _title,
    rows: [
      if (when != null) ('Date & time', '${Fmt.date(when)}, ${Fmt.time(when)}'),
      if (_place != null) ('Venue', _place!),
      ('Passes', _passes),
      if ((ticket.attendeeName ?? '').isNotEmpty) ('Name', ticket.attendeeName!),
    ],
    qr: _usable ? ticketQrData(ticket.id!) : null,
    code: ticket.id,
    note: _usable ? _rule : null,
  );
}

/// A UPI ID like name@okaxis.
bool isUpiId(String s) =>
    RegExp(r'^[A-Za-z0-9._-]{2,64}@[A-Za-z][A-Za-z0-9.-]{1,63}$').hasMatch(s);

/// What a UPI QR holds: any app (Paytm, GPay, PhonePe) opens it with the
/// receiver and amount filled in.
String upiPayLink({
  required String upiId,
  required String name,
  required double amount,
  required String note,
}) {
  String e(String s) => Uri.encodeComponent(s);
  final safe = note.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').trim();
  final short = safe.length > 40 ? safe.substring(0, 40) : safe;
  return 'upi://pay?pa=$upiId&pn=${e(name.isEmpty ? 'Friend' : name)}'
      '&am=${amount.toStringAsFixed(2)}&cu=INR'
      '&tn=${e(short.isEmpty ? 'Split bill' : short)}';
}
