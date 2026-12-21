import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/account_data.dart';
import 'package:ulvenik/data/dogs_store.dart';
import 'package:ulvenik/data/persist.dart';
import 'package:ulvenik/services/api_client.dart';
import 'package:ulvenik/services/auth_session_store.dart';
import 'package:ulvenik/services/sync_engine.dart';

UlvenikApiClient _client() => UlvenikApiClient(
      baseUrl: 'http://test',
      httpClient: MockClient((r) async {
        final email = r.url.path.endsWith('/auth/login') ? (jsonDecode(r.body) as Map)['email'] : null;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'access_token': 'a',
              'refresh_token': 'r',
              'user': {'id': email, 'email': email},
            },
          }),
          200,
        );
      }),
    );

Future<void> _signIn(String who) async {
  await _client().login(email: who, password: 'x');
}

List<String> _dogs() => [for (final d in DogsStore.instance.all) d.name];

Future<void> _addDog(String name) async {
  DogsStore.instance.create(name: name, breed: '', age: '', sex: 'Male');
  await pumpEventQueue();
  await Persist.flush();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthSessionStore.instance.clearSession();
    DogsStore.instance.reset();
    SyncEngine.instance.reset();
    await Persist.flush();
    (await SharedPreferences.getInstance()).clear();
  });

  test('a second account sees none of the first one, and nothing is lost', () async {
    await _signIn('one');
    await _addDog('Rex');
    expect(SyncEngine.instance.pendingCount, greaterThan(0));
    final queued = SyncEngine.instance.pendingCount;

    await AuthSessionStore.instance.clearSession();
    await _signIn('two');
    expect(_dogs(), isEmpty);
    expect(SyncEngine.instance.pendingCount, 0, reason: "must not upload the other account's changes");
    await _addDog('Bella');

    await AuthSessionStore.instance.clearSession();
    await _signIn('one');
    expect(_dogs(), ['Rex']);
    expect(SyncEngine.instance.pendingCount, queued);

    await AuthSessionStore.instance.clearSession();
    await _signIn('two');
    expect(_dogs(), ['Bella']);
  });

  test('signing back in to the same account changes nothing', () async {
    await _signIn('one');
    await _addDog('Rex');
    await AuthSessionStore.instance.clearSession();
    await _signIn('one');
    expect(_dogs(), ['Rex']);
  });

  test('records from before this change belong to whoever is signed in', () async {
    await _addDog('Rex');
    await AccountData.prepare('one');
    await _signIn('two');
    expect(_dogs(), isEmpty);
    await _signIn('one');
    expect(_dogs(), ['Rex']);
  });

  test('device settings are shared, personal ones are not', () async {
    final p = await SharedPreferences.getInstance();
    await _signIn('one');
    await p.setString('app.themeMode', 'Light');
    await p.setString('profile.first', 'Ann');
    await _signIn('two');
    expect(p.getString('app.themeMode'), 'Light');
    expect(p.getString('profile.first'), isNull);
  });

  test('a switch cut off halfway is finished at the next launch', () async {
    SharedPreferences.setMockInitialValues({
      'data.owner': 'one',
      'data.switching': 'two',
      'acct/one/profile.first': 'Ann',
      'acct/two/profile.first': 'Bo',
    });
    await AccountData.prepare(null);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('profile.first'), 'Bo');
    expect(p.getString('data.owner'), 'two');
    expect(p.getString('acct/one/profile.first'), 'Ann');
    expect(p.getString('acct/two/profile.first'), isNull);
    expect(p.getString('data.switching'), isNull);
  });
}
