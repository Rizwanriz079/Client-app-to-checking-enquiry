import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ridge/main.dart';

void main() {
  test(
    'New owner signup creates a PKCE challenge and waits for verification',
    () async {
      var signup = false;
      await http.runWithClient(
        () async {
          final team = CloudTeam('https://test.invalid', 'test');
          try {
            await expectLater(
              team.authenticate('register', {
                'login': 'owner@example.org',
                'password': 'exampleonly123',
                'company': 'Test',
                'name': 'Owner',
              }),
              throwsA(predicate((e) => e.toString().contains('verification'))),
            );
            expect(signup, true);
          } finally {
            await team.db.dispose();
          }
        },
        () => MockClient((req) async {
          if (req.url.path.endsWith('/token')) {
            return http.Response(
              '{"code":"invalid_credentials","message":"Invalid login credentials"}',
              400,
              headers: {
                'content-type': 'application/json',
                'x-supabase-api-version': '2024-01-01',
              },
            );
          }
          expect(req.url.path, endsWith('/signup'));
          expect(jsonDecode(req.body)['code_challenge'], isNotEmpty);
          signup = true;
          return http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
    },
  );
}
