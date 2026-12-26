import 'package:flutter/material.dart';
import 'models/faq_item.dart';

/// The questions and answers of the Help page.
class VendorSupportStore extends ChangeNotifier {
  VendorSupportStore._();
  static final VendorSupportStore instance = VendorSupportStore._();

  final List<FaqItem> _faqs = FaqItem.getDefaultFaqs();
  List<FaqItem> get faqs => List.unmodifiable(_faqs);
}
