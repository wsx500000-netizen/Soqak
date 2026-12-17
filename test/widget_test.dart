import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/constants/categories.dart';
import 'package:shop/constants/locations.dart';
import 'package:shop/models/listing_model.dart';
import 'package:shop/route/route_constants.dart';
import 'package:shop/screens/onbording/views/onbording_screnn.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Yemeni category tree has ten sections with subcategories', () {
    expect(marketCategories, hasLength(10));
    expect(
        marketCategories.every((category) => category.subcategories.isNotEmpty),
        isTrue);
    expect(canonicalMarketCategory('هواتف'), 'موبايل وتابلت');
  });

  test('location data covers Yemen and all administrative districts', () {
    expect(marketCountries, hasLength(1));
    expect(marketCountries.single.code, 'YE');
    expect(yemenGovernorates, hasLength(22));
    expect(
      yemenDistrictsByGovernorate.values.fold<int>(
        0,
        (total, districts) => total + districts.length,
      ),
      335,
    );
    expect(marketCurrencies.keys, containsAll(['YER', 'SAR', 'USD']));
  });

  test(
    'Yemeni phone formatter converts Arabic digits and country prefixes',
    () {
      const formatter = YemenPhoneInputFormatter();
      final value = formatter.formatEditUpdate(
        const TextEditingValue(),
        const TextEditingValue(
          text: '🇾🇪 +967 ٧٧٩٩٩٩٩٩٩',
          selection: TextSelection.collapsed(offset: 18),
        ),
      );

      expect(value.text, '779999999');
      expect(
        YemenPhoneInputFormatter.internationalNumber(value.text),
        '+967779999999',
      );
    },
  );

  test('listing prices display the selected Yemeni currency', () {
    final listing = ListingModel(
      id: 'usd-listing',
      title: 'جهاز',
      category: 'هواتف',
      location: 'صنعاء',
      city: 'صنعاء',
      price: 250,
      currency: 'USD',
      imageUrl: '',
    );

    expect(listing.formattedPrice, '250 \$');
  });

  testWidgets('skipping onboarding saves the first-run preference',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: const OnBordingScreen(),
        routes: {
          entryPointScreenRoute: (_) => const Scaffold(body: Text('HOME')),
        },
      ),
    );

    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('has_seen_onboarding'), isTrue);
    expect(find.text('HOME'), findsOneWidget);
  });
}
