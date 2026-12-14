import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';

void main() {
  test('حزمة الرفع تجمع الملفات والنصوص والصور في مجلد واحد', () {
    final files = playUploadFiles(
      slug: 'burj',
      name: 'برج الأرقام',
      storeTextAr: 'لعبة قصيرة.',
      storeTextEn: 'A short game.',
      screenshots: const ['screenshots/phone-1.png', 'screenshots/phone-2.png'],
      aabUrl: 'https://example.com/app.aab',
      releaseUrl: 'https://example.com/release',
      privacyUrl: 'https://example.com/privacy',
    );
    expect(files.keys, containsAll(['play/burj/README.md', 'play/burj/listing.md']));
    final readme = files['play/burj/README.md']!;
    expect(readme, contains('https://example.com/app.aab'));
    expect(readme, contains('phone-1.png'));
    expect(readme, contains('سياسة الخصوصية'));
    expect(readme, contains('Play Console'));
    expect(readme.toLowerCase(), isNot(contains('نرفع تلقائيًا')),
        reason: 'لا يجوز الإيحاء بأن التطبيق يرفع بنفسه');
  });

  test('بلا AAB أو صور تقول الحزمة ذلك صراحة', () {
    final files = playUploadFiles(
      slug: 'burj',
      name: 'برج الأرقام',
      storeTextAr: '',
      storeTextEn: '',
      screenshots: const [],
      aabUrl: '',
      releaseUrl: '',
    );
    final readme = files['play/burj/README.md']!;
    expect(readme, contains('لسه ما انبنى'));
    expect(readme, contains('لا توجد'));
    final listing = files['play/burj/listing.md']!;
    expect(listing, contains('لم يكتب قسم الجودة'));
    expect(listing, contains('has not written'));
  });
}
