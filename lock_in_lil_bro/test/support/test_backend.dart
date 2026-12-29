import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Only the HTTP boundary is substituted. The app uses its actual Supabase SDK,
/// repositories, auth events, RPC requests and JSON decoding.
class TestBackend {
  static const userId = '00000000-0000-4000-8000-000000000001';
  static const email = 'tester@example.invalid';
  final requests = <http.Request>[];
  final responseDelays = <String, Future<void>>{};
  final unexpected = <String>[];
  final tasks = <Map<String, dynamic>>[];
  final events = <Map<String, dynamic>>[];
  final taskPayments = <DateTime>[];
  final sessions = <Map<String, dynamic>>[];
  final profile = <String, dynamic>{
    'id': userId,
    'email': email,
    'username': 'Tester',
    'credits': 600,
  };
  final owned = {'green'};
  String equipped = 'green';
  int restores = 0;
  String? reject;
  int _nextId = 0;

  Future<void> initialize() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://fixture.invalid',
      publishableKey: 'test-key',
      httpClient: MockClient(_respond),
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
    );
  }

  Future<void> signIn() async {
    await Supabase.instance.client.auth.signInWithPassword(
      email: email,
      password: 'test-only',
    );
  }

  Future<http.Response> _respond(http.Request request) async {
    // Capture the response before waiting, as a slow read can arrive after
    // the client has already saved a newer version of the same data.
    final response = await _route(request);
    final delay = responseDelays['${request.method} ${request.url.path}'];
    if (delay != null) await delay;
    return response;
  }

  Future<http.Response> _route(http.Request request) async {
    if (!request.url.path.startsWith('/auth/')) requests.add(request);
    final path = request.url.path;
    final route = '${request.method} $path';
    final query = request.url.queryParameters;

    http.Response json(Object? value, [int status = 200]) => http.Response(
      jsonEncode(value),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );
    if (reject == route) {
      return json({
        'message': 'Simulated failure',
        'error': 'Simulated failure',
        'code': '42501',
      }, 403);
    }
    if (route == 'POST /auth/v1/token' || route == 'POST /auth/v1/signup') {
      return json({
        'access_token': 'test-session',
        'token_type': 'bearer',
        'refresh_token': 'test-refresh',
        'expires_in': 3600,
        'user': {
          'id': userId,
          'aud': 'authenticated',
          'email': email,
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': {},
          'user_metadata': {},
        },
      });
    }
    if (route == 'POST /auth/v1/logout') {
      return http.Response('', 204, request: request);
    }
    if (request.headers['authorization'] != 'Bearer test-session') {
      unexpected.add('Missing session for $route');
      return json({'message': 'Missing session'}, 401);
    }
    if (route.startsWith('POST /storage/v1/object/avatars/')) {
      return json({'Key': path.substring('/storage/v1/object/'.length)});
    }
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    switch (route) {
      case 'DELETE /storage/v1/object/avatars':
        return json([]);
      case 'GET /rest/v1/profiles':
        return json(
          request.headers['accept']?.contains('vnd.pgrst.object') == true
              ? profile
              : [profile],
        );
      case 'PATCH /rest/v1/profiles':
      case 'POST /rest/v1/profiles':
        if ((body as Map<String, dynamic>).containsKey('credits')) {
          unexpected.add('Profile writes cannot set credits');
          return json({'message': 'Read-only balance', 'code': '42501'}, 403);
        }
        profile.addAll(body);
        return json(profile);
      case 'POST /rest/v1/user_devices':
        return http.Response('', 201, request: request);
      case 'POST /rest/v1/rpc/complete_task_and_award':
        final task = tasks.singleWhere((row) => row['id'] == body['p_task_id']);
        final now = DateTime.now().toUtc();
        var award = 0;
        if (task['is_completed'] != true) {
          final cutoff = now.subtract(const Duration(hours: 24));
          taskPayments.removeWhere((paid) => !paid.isAfter(cutoff));
          if (!now.isAfter(DateTime.parse(task['due_date'] as String)) &&
              taskPayments.length < 10) {
            award = 1;
            taskPayments.add(now);
          }
          task.addAll({
            'is_completed': true,
            'completed_at': now.toIso8601String(),
            'bro_coins_awarded': award,
          });
          profile['credits'] = (profile['credits'] as int) + award;
        }
        return json([
          {
            ...task,
            'credits_awarded': award,
            'total_credits': profile['credits'],
          },
        ]);
      case 'POST /rest/v1/rpc/calendar_cosmetic_inventory':
        final color = body['p_id'] as String?;
        final action = body['p_action'];
        if (action != 'sync' && color != null) {
          if (!owned.contains(color)) {
            if (action == 'restore' && restores > 0) {
              restores--;
            } else if (action == 'purchase') {
              final credits = profile['credits'] as int;
              if (credits < 500) {
                return json({
                  'code': 'P0001',
                  'message': 'You need ${500 - credits} more Bro Coins.',
                }, 400);
              }
              profile['credits'] = credits - 500;
            } else {
              return json({'code': 'P0001', 'message': 'Not owned'}, 400);
            }
            owned.add(color);
          }
          equipped = color;
        }
        return json({
          'user_id': userId,
          'owned_ids': owned.toList(),
          'equipped_id': equipped,
          'credits': profile['credits'],
          'restores_remaining': restores,
        });
      case 'POST /rest/v1/rpc/complete_focus_session_with_disruptions':
        final session = sessions.singleWhere(
          (row) => row['id'] == body['p_session_id'],
        );
        var focusAward = 0;
        if (session['ended_at'] == null) {
          // The offline fixture accepts simulated time. PostgreSQL tests
          // exercise the authoritative time and overlap checks.
          final duration = body['p_duration_seconds'] as int;
          focusAward = duration >= 1800 ? duration ~/ 60 : 0;
          session.addAll({
            'duration_seconds': duration,
            'disruption_count': body['p_disruption_count'],
            'ended_at': DateTime.now().toUtc().toIso8601String(),
            'bro_coins_awarded': focusAward,
          });
          profile['credits'] = (profile['credits'] as int) + focusAward;
        }
        return json({
          ...session,
          'credits_awarded': focusAward,
          'total_credits': profile['credits'],
        });
      case 'POST /functions/v1/generate-bro-insight':
        final refresh = body['force_refresh'] == true;
        return json({
          'cached': !refresh,
          'metrics': {
            'focus': {
              'total_disruptions': sessions.fold<int>(
                0,
                (sum, s) => sum + (s['disruption_count'] as int? ?? 0),
              ),
            },
          },
          'insight': {
            'headline': refresh ? 'Fresh result' : 'Cached result',
            'summary': 'Keep going',
          },
        });
      case 'POST /functions/v1/generate-big-bro-plan':
        return json({
          'plan_title': 'Study plan',
          'summary': 'Prepare for class',
          'subtasks': [
            for (final name in ['Read', 'Review', 'Practise'])
              {
                'title': name,
                'description': 'Chapter one',
                'importance': 'High',
                'estimated_minutes': 25,
                'due_date': body['due_date'],
                'suggested_time': '14:30',
              },
          ],
        });
    }
    final rows = switch (path) {
      '/rest/v1/tasks' => tasks,
      '/rest/v1/events' => events,
      '/rest/v1/focus_sessions' => sessions,
      _ => null,
    };
    if (rows != null) {
      final match = rows.where(
        (row) => ['id', 'user_id', 'is_completed'].every(
          (key) => !query.containsKey(key) || query[key] == 'eq.${row[key]}',
        ),
      );
      switch (request.method) {
        case 'GET':
          return json(match.toList());
        case 'POST':
          final batch = body is List ? body : [body];
          for (final data in batch) {
            rows.add({
              'id': 'row-${++_nextId}',
              if (rows == tasks) 'is_completed': false,
              if (rows == sessions) 'duration_seconds': 0,
              ...data as Map<String, dynamic>,
            });
          }
          if (body is List) {
            return query.containsKey('select')
                ? json(rows.sublist(rows.length - batch.length), 201)
                : http.Response('', 201, request: request);
          }
          return json(rows.last, 201);
        case 'PATCH':
          final row = match.single;
          row.addAll(body as Map<String, dynamic>);
          return json(path.endsWith('events') ? row : [row]);
        case 'DELETE':
          rows.remove(match.single);
          return http.Response('', 204, request: request);
      }
    }
    unexpected.add(route);
    return json({'message': 'Unexpected request $route'}, 400);
  }
}
