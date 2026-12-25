import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/services/category_search.dart';

void main() {
  const words = [
    'School', 'College', 'University', 'Coaching Center', 'Tuition Classes', 'Temple', 'Mosque', 'Church', 'Gurudwara',
    'Gym', 'Fitness Center', 'Hospital', 'Clinic', 'Medical Store', 'Pharmacy', 'Shopping Mall', 'Supermarket',
    'Grocery Store', 'Restaurant', 'Cafe', 'Hotel', 'Cinema', 'Bus Station', 'Railway Station', 'Airport',
    'Metro Station', 'Petrol Pump', 'EV Charging Station', 'Bank', 'ATM', 'Post Office', 'Police Station',
    'Fire Station', 'Government Office', 'Court', 'Park', 'Garden', 'Playground', 'Stadium', 'Sports Club',
    'Swimming Pool', 'Library', 'Museum', 'Tourist Attraction', 'Beach', 'Wedding Hall', 'Community Hall', 'Office',
    'IT Company', 'Factory', 'Industrial Area', 'Market', 'Salon', 'Spa', 'Laundry', 'Automobile Garage',
    'Car Service Center', 'Parking', 'Residential Society', 'Apartment', 'Township', 'Village', 'City Center',
    'Main road', 'Pol', 'Chowk',
  ];

  test('every suggestion is a known place type', () {
    for (final w in words) {
      expect(CategorySearch.categoryOf(w), isNotNull, reason: w);
    }
  });

  test('plural, "near me" and spelling variants work', () {
    expect(CategorySearch.categoryOf('schools near me'), CategorySearch.categoryOf('school'));
    expect(CategorySearch.categoryOf('City Centre'), CategorySearch.categoryOf('city center'));
    expect(CategorySearch.categoryOf('Varachha'), isNull);
  });
}
