import 'package:flutter/material.dart';

import '../models/listing_model.dart';
import 'supabase_service.dart';

class YemeniCurrencyEstimate extends StatefulWidget {
  const YemeniCurrencyEstimate({
    super.key,
    required this.listing,
  });

  final ListingModel listing;

  @override
  State<YemeniCurrencyEstimate> createState() =>
      _YemeniCurrencyEstimateState();
}

class _YemeniCurrencyEstimateState extends State<YemeniCurrencyEstimate> {
  Map<String, double> _rates = const {
    'SAR_TO_YER': 640,
    'USD_TO_YER': 2400,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rates = await SupabaseService.loadExchangeRates();
      if (mounted) setState(() => _rates = rates);
    } catch (_) {
      // Reference defaults remain available while Supabase is unreachable.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.listing.currency == 'YER') {
      return const SizedBox.shrink();
    }
    final rate = widget.listing.currency == 'SAR'
        ? _rates['SAR_TO_YER']!
        : _rates['USD_TO_YER']!;
    final yer = (widget.listing.price * rate).round();
    final formatted = yer.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '،',
        );
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1C2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '≈ $formatted ر.ي',
        style: const TextStyle(
          color: Color(0xFF8A6100),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
