import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/add_meal/data/dto/sp/sp_const.dart';

void main() {
  group('SPConst.isBackendConfigured', () {
    test('the .env.example placeholders are not a backend', () {
      expect(SPConst.isBackendConfigured('PROJECT_URL', 'ANON_KEY'), isFalse);
    });

    test('an empty URL or key is not a backend', () {
      expect(SPConst.isBackendConfigured('', 'key'), isFalse);
      expect(
        SPConst.isBackendConfigured('https://abc.supabase.co', ''),
        isFalse,
      );
    });

    test('a real URL with the placeholder key is not a backend', () {
      expect(
        SPConst.isBackendConfigured('https://abc.supabase.co', 'ANON_KEY'),
        isFalse,
      );
    });

    test('a project URL and a key are a backend', () {
      expect(
        SPConst.isBackendConfigured('https://abc.supabase.co', 'sb_key'),
        isTrue,
      );
      expect(
        SPConst.isBackendConfigured('http://localhost:54321', 'sb_key'),
        isTrue,
      );
    });
  });
}
