import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/main.dart';

void main() {
  test('Never submit empty, partial or nonnumeric email codes', () {
    for (final bad in ['', '123', '12345', '123a56', '12345678901']) {
      expect(validMailCode(bad), isFalse);
    }
    expect(validMailCode('001234'), isTrue);
    expect(validMailCode('12345678'), isTrue);
  });

  test('Brand controls depend on the actual owner role', () {
    final staff = Team('example')
      ..state = {
        'role': 'Manager',
        'rights': ['view', 'title:Super Admin', 'theme', 'icon'],
      };
    expect(staff.admin, isFalse);
    expect(validTitle('Super Admin'), isFalse);
    expect(grants.containsKey('theme'), isFalse);
    expect(grants.containsKey('icon'), isFalse);
    staff.state['role'] = 'Super Admin';
    expect(staff.admin, isTrue);
  });
}
