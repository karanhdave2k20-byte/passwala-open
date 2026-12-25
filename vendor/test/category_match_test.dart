// The vendor's service categories must land in the right Passwala category
// (an "AC Repair & Service" vendor's service used to become "Home Cleaning").
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/state/vendor_sync.dart';

const server = [
  'Home Cleaning',
  'Electrician',
  'Plumbing',
  'Beauty & Salon',
  'AC Repair',
  'Mobile Repair',
  'Carpentry',
  'Painting',
  'Pest Control',
];

void main() {
  test('vendor category names map to the right server category', () {
    final expected = {
      'AC Repair & Service': 'AC Repair',
      'Plumbing Services': 'Plumbing',
      'Electrician & Wiring': 'Electrician',
      'Cleaning Services': 'Home Cleaning',
      'Painting & Polishing': 'Painting',
      'Carpentry & Woodwork': 'Carpentry',
      'Pest Control': 'Pest Control',
      'Salon & Personal Care': 'Beauty & Salon',
      'AC Repair': 'AC Repair',
    };
    expected.forEach((vendor, want) {
      expect(VendorSync.closestCategory(vendor, server), want, reason: vendor);
    });
  });

  test('no match gives null, never a silent wrong category', () {
    expect(VendorSync.closestCategory('Other Local Services', server), isNull);
    expect(VendorSync.closestCategory('', server), isNull);
  });
}
