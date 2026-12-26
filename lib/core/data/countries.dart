import 'package:q_smart/core/l10n/l10n.dart';

/// دولة المستخدم + مفتاح الاتصال (تُحفظ في users/{uid}.country برمزها: SA)
class Country {
  const Country(this.code, this.dial, this.ar, this.en, this.fr);

  final String code;
  final String dial;
  final String ar;
  final String en;
  final String fr;

  String get name => switch (AppLocale.code) {
        'en' => en,
        'fr' => fr,
        _ => ar,
      };

  bool get isSaudi => code == 'SA';
}

const List<Country> kCountries = [
  Country('SA', '966', 'السعودية', 'Saudi Arabia', 'Arabie saoudite'),
  Country('AE', '971', 'الإمارات', 'United Arab Emirates', 'Émirats arabes unis'),
  Country('KW', '965', 'الكويت', 'Kuwait', 'Koweït'),
  Country('QA', '974', 'قطر', 'Qatar', 'Qatar'),
  Country('BH', '973', 'البحرين', 'Bahrain', 'Bahreïn'),
  Country('OM', '968', 'عُمان', 'Oman', 'Oman'),
  Country('YE', '967', 'اليمن', 'Yemen', 'Yémen'),
  Country('EG', '20', 'مصر', 'Egypt', 'Égypte'),
  Country('SD', '249', 'السودان', 'Sudan', 'Soudan'),
  Country('JO', '962', 'الأردن', 'Jordan', 'Jordanie'),
  Country('PS', '970', 'فلسطين', 'Palestine', 'Palestine'),
  Country('LB', '961', 'لبنان', 'Lebanon', 'Liban'),
  Country('SY', '963', 'سوريا', 'Syria', 'Syrie'),
  Country('IQ', '964', 'العراق', 'Iraq', 'Irak'),
  Country('LY', '218', 'ليبيا', 'Libya', 'Libye'),
  Country('TN', '216', 'تونس', 'Tunisia', 'Tunisie'),
  Country('DZ', '213', 'الجزائر', 'Algeria', 'Algérie'),
  Country('MA', '212', 'المغرب', 'Morocco', 'Maroc'),
  Country('MR', '222', 'موريتانيا', 'Mauritania', 'Mauritanie'),
  Country('SO', '252', 'الصومال', 'Somalia', 'Somalie'),
  Country('DJ', '253', 'جيبوتي', 'Djibouti', 'Djibouti'),
  Country('KM', '269', 'جزر القمر', 'Comoros', 'Comores'),
  Country('TR', '90', 'تركيا', 'Türkiye', 'Turquie'),
  Country('PK', '92', 'باكستان', 'Pakistan', 'Pakistan'),
  Country('IN', '91', 'الهند', 'India', 'Inde'),
  Country('BD', '880', 'بنغلاديش', 'Bangladesh', 'Bangladesh'),
  Country('ID', '62', 'إندونيسيا', 'Indonesia', 'Indonésie'),
  Country('PH', '63', 'الفلبين', 'Philippines', 'Philippines'),
  Country('GB', '44', 'بريطانيا', 'United Kingdom', 'Royaume-Uni'),
  Country('FR', '33', 'فرنسا', 'France', 'France'),
  Country('DE', '49', 'ألمانيا', 'Germany', 'Allemagne'),
  Country('US', '1', 'الولايات المتحدة', 'United States', 'États-Unis'),
  Country('CA', '1', 'كندا', 'Canada', 'Canada'),
];
