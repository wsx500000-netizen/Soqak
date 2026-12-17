import 'package:flutter/material.dart';

class PrivacyTermsScreen extends StatelessWidget {
  const PrivacyTermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الشروط والخصوصية'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'شروط الاستخدام'),
              Tab(text: 'سياسة الخصوصية'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PolicyTab(
              icon: Icons.gavel_rounded,
              sections: [
                _PolicySection(
                  title: 'طبيعة التطبيق',
                  body:
                      'سوقك منصة إعلانات مبوبة وسيطة داخل اليمن. التطبيق لا يملك المنتجات المعروضة ولا يتدخل في الصفقة بين البائع والمشتري.',
                ),
                _PolicySection(
                  title: 'مسؤولية الإعلانات',
                  body:
                      'يقر البائع بمسؤوليته عن صحة الإعلان وصورته وسعره وحالته وامتلاكه للسلعة. يتحقق المشتري من السلعة ومعاينتها على أرض الواقع قبل إتمام الشراء، ومسؤولية سلامة المعاينة والدفع تقع على الطرفين.',
                ),
                _PolicySection(
                  title: 'المحتوى والاحتيال',
                  body:
                      'يحظر نشر الإعلانات المخالفة للقانون أو المحتوى المسيء أو المنقول دون حق أو أي محتوى احتيالي أو جمع مبالغ مسبقة دون إثبات أو ادعاء تمثيل جهات رسمية بصورة غير صحيحة.',
                ),
                _PolicySection(
                  title: 'المراجعة والإيقاف',
                  body:
                      'يمكن لسوقك مراجعة الإعلانات والحسابات والإبلاغات وإخفاء إعلان أو حظر حساب مخالف بعد التحقق من بلاغات الجدية. لا يقدم التطبيق ضماناً على أي منتج أو نتيجة بيعية.',
                ),
              ],
            ),
            _PolicyTab(
              icon: Icons.privacy_tip_rounded,
              sections: [
                _PolicySection(
                  title: 'البيانات التي نستخدمها',
                  body:
                      'نحفظ بيانات الحساب الأساسية، الإعلانات، المحادثات، صور الإعلانات والملفات المرفوعة في الدردشة، وسجلات الإبلاغ والحسابات وفقاً لتشغيل الميزات المتاحة.',
                ),
                _PolicySection(
                  title: 'أرقام الهاتف والمحادثات',
                  body:
                      'رقم الهاتف يظهر للبائع والمشتري فقط بعد موافقة إجراء الكشف المخصص ولا يُعلن علناً افتراضياً. تخزن المحادثات والوسائط في حسابات Supabase، ويمنع الحظر طرفاً إرسال رسائل للطرف الآخر.',
                ),
                _PolicySection(
                  title: 'الحماية والاستخدام',
                  body:
                      'نستخدم بيانات الحساب لتسجيل الدخول، منع الاحتيال، تشغيل الإشعارات، ومراجعة المخالفات. لا نبيع بيانات المستخدمين ولا نشارك بيانات الدفع مع البائع.',
                ),
                _PolicySection(
                  title: 'الوصول والحذف',
                  body:
                      'يمكن للمستخدم تحديث بياناته وطلب حذف حسابه وما يرتبط به من البيانات من شاشة حسابي، مع مراعاة الاحتفاظ بالسجلات المطلوبة قانونياً أو لحل النزاعات والإبلاغات.',
                ),
                _PolicySection(
                  title: 'التواصل',
                  body:
                  'لطلب الخدمة أو المساعدة أو حذف الحساب: واتساب +967780767767 أو البريد wsx500000@gmail.com.',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyTab extends StatelessWidget {
  const _PolicyTab({required this.icon, required this.sections});

  final IconData icon;
  final List<_PolicySection> sections;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'بالاستخدام أو إنشاء الحساب، يوافق المستخدم على هذه البنود.',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final section in sections)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    section.body,
                    style: const TextStyle(height: 1.55),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PolicySection {
  const _PolicySection({required this.title, required this.body});

  final String title;
  final String body;
}
