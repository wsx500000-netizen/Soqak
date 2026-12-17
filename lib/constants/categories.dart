import 'package:flutter/material.dart';

class MarketCategory {
  const MarketCategory({
    required this.name,
    required this.icon,
    required this.color,
    required this.subcategories,
    this.legacyNames = const [],
  });

  final String name;
  final IconData icon;
  final Color color;
  final List<String> subcategories;
  final List<String> legacyNames;
}

const marketCategories = <MarketCategory>[
  MarketCategory(
    name: 'سيارات ومركبات',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF167D65),
    subcategories: [
      'سيارات للبيع',
      'سيارات للإيجار',
      'دراجات نارية',
      'شاحنات ومعدات',
      'قطع غيار',
    ],
    legacyNames: ['السيارات', 'سيارات'],
  ),
  MarketCategory(
    name: 'عقارات للبيع',
    icon: Icons.home_work_rounded,
    color: Color(0xFF4775B8),
    subcategories: ['شقق', 'فلل', 'أراضي', 'عمائر', 'محلات تجارية'],
    legacyNames: ['العقارات'],
  ),
  MarketCategory(
    name: 'عقارات للإيجار',
    icon: Icons.key_rounded,
    color: Color(0xFF8061A8),
    subcategories: ['شقق', 'محلات', 'مكاتب', 'استراحات'],
    legacyNames: ['العقارات'],
  ),
  MarketCategory(
    name: 'موبايل وتابلت',
    icon: Icons.phone_android_rounded,
    color: Color(0xFF3287A6),
    subcategories: [
      'آيفون',
      'سامسونج',
      'شاومي',
      'هواوي',
      'آيباد وتابلت',
      'إكسسوارات',
    ],
    legacyNames: ['هواتف'],
  ),
  MarketCategory(
    name: 'لابتوب وكمبيوتر',
    icon: Icons.laptop_mac_rounded,
    color: Color(0xFF5C708A),
    subcategories: ['لابتوب', 'كمبيوتر مكتبي', 'طابعات وشبكات'],
    legacyNames: ['أجهزة كمبيوتر'],
  ),
  MarketCategory(
    name: 'إلكترونيات وشاشات',
    icon: Icons.tv_rounded,
    color: Color(0xFF397E96),
    subcategories: ['شاشات تلفزيون', 'كاميرات', 'ألعاب فيديو'],
    legacyNames: ['الإلكترونيات', 'الكترونيات'],
  ),
  MarketCategory(
    name: 'أجهزة منزلية',
    icon: Icons.kitchen_rounded,
    color: Color(0xFF568C55),
    subcategories: [
      'ثلاجات',
      'غسالات',
      'مكيفات',
      'طاقة شمسية وبطاريات',
      'أدوات مطبخ'
    ],
    legacyNames: ['الأجهزة المنزلية'],
  ),
  MarketCategory(
    name: 'منزل وحديقة',
    icon: Icons.weekend_rounded,
    color: Color(0xFFAD7450),
    subcategories: ['غرف نوم', 'مجالس وكنب', 'مطابخ', 'مفروشات'],
    legacyNames: ['الأثاث والديكور', 'اثاث'],
  ),
  MarketCategory(
    name: 'موضة وأطفال',
    icon: Icons.checkroom_rounded,
    color: Color(0xFFB05D88),
    subcategories: ['ملابس', 'ساعات وعطور', 'مستلزمات أطفال'],
    legacyNames: ['الموضة والجمال'],
  ),
  MarketCategory(
    name: 'وظائف وخدمات',
    icon: Icons.work_rounded,
    color: Color(0xFFB27A1F),
    subcategories: ['وظائف شاغرة', 'صيانة', 'نقل عفش', 'مقاولات'],
    legacyNames: ['الوظائف', 'الخدمات'],
  ),
];

MarketCategory? marketCategoryByName(String name) {
  for (final category in marketCategories) {
    if (category.name == name) return category;
  }
  return null;
}

MarketCategory? marketCategoryForListing(String name) {
  for (final category in marketCategories) {
    if (category.name == name || category.legacyNames.contains(name)) {
      return category;
    }
  }
  return null;
}

String canonicalMarketCategory(String name) =>
    marketCategoryForListing(name)?.name ?? name;
