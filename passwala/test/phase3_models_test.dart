// Per-date tickets, service working hours and product stock as the customer
// app reads them from the server.
import 'package:flutter_test/flutter_test.dart';

import 'package:passwala/models/event_model.dart';
import 'package:passwala/screens/product_listing_screen.dart';
import 'package:passwala/screens/service_listing_screen.dart';

void main() {
  test('a day ticket is only on sale for its own date; a pass for any', () {
    final day1 = EventTicketOption.fromServer({
      'id': 't1', 'name': 'Day pass', 'price': 100, 'event_date_id': 'd1',
    });
    final pass = EventTicketOption.fromServer({
      'id': 't2', 'name': 'Festival pass', 'price': 300, 'valid_for': 'all',
    });
    final shared = EventTicketOption.fromServer({'id': 't3', 'name': 'Entry', 'price': 50});
    expect(day1.availableFor('d1'), isTrue);
    expect(day1.availableFor('d2'), isFalse);
    expect(pass.allDates, isTrue);
    expect(pass.availableFor('d2'), isTrue);
    expect(shared.availableFor('d2'), isTrue);
  });

  test('service hours: grouped text and booking times', () {
    final s = ServiceProvider.fromServer({
      'id': 's1',
      'name': 'AC Service',
      'base_price': 499,
      'price_max': 1500,
      'pricing_type': 'starting_from',
      'address': '14 Law Garden',
      'city': 'Ahmedabad',
      'working_hours': {
        'mon': ['09:00', '18:00'],
        'tue': ['09:00', '18:00'],
        'sat': ['10:00', '14:00'],
      },
    });
    expect(s.address, '14 Law Garden, Ahmedabad');
    expect(s.priceMax, 1500);
    expect(s.priceUnit, 'starting price');
    expect(s.workingHours, contains('Mon–Tue 9:00 AM – 6:00 PM'));
    expect(s.workingHours, contains('Sun closed'));
    // 2026-12-21 is a Monday.
    expect(s.opensAt(DateTime(2026, 12, 21, 10)), isTrue);
    expect(s.opensAt(DateTime(2026, 12, 21, 19)), isFalse);
    expect(s.opensAt(DateTime(2026, 12, 23, 10)), isFalse); // Wednesday: closed
  });

  test('product stock: low-stock note, cap and sold out', () {
    final low = ProductItem.fromServer({'id': 'p1', 'name': 'Dal', 'price': 120, 'stock_qty': 3, 'category': 'Pulses'});
    expect(low.stockNote, 'Only 3 left');
    expect(low.maxQuantity, 3);
    expect(low.category, 'Pulses');
    final gone = ProductItem.fromServer({'id': 'p2', 'name': 'Rice', 'price': 90, 'stock_qty': 0, 'in_stock': true});
    expect(gone.isAvailable, isFalse);
    final uncounted = ProductItem.fromServer({'id': 'p3', 'name': 'Salt', 'price': 20});
    expect(uncounted.stockNote, isNull);
    expect(uncounted.maxQuantity, 99);
  });
}
