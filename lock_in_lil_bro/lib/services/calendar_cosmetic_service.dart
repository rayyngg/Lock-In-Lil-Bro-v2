import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';

class CalendarCosmeticService {
  static final ValueNotifier<String> equippedId = ValueNotifier(
    CalendarCosmetic.defaultCosmetic.id,
  );

  static String _userKey(String suffix) {
    final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    return 'calendar_cosmetics_${userId}_$suffix';
  }

  static Future<Set<String>> loadOwned() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      CalendarCosmetic.defaultCosmetic.id,
      ...prefs.getStringList(_userKey('owned')) ?? const <String>[],
    };
  }

  static Future<String> loadEquipped() async {
    final prefs = await SharedPreferences.getInstance();
    final id =
        prefs.getString(_userKey('equipped')) ??
        CalendarCosmetic.defaultCosmetic.id;
    equippedId.value = CalendarCosmetic.byId(id).id;
    return equippedId.value;
  }

  static Future<void> equip(String id) async {
    final owned = await loadOwned();
    if (!owned.contains(id)) {
      throw Exception('Purchase this cosmetic before equipping it.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey('equipped'), id);
    equippedId.value = id;
  }

  static Future<int> purchase(CalendarCosmetic cosmetic) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw Exception('No logged-in user.');

    final owned = await loadOwned();
    if (owned.contains(cosmetic.id)) {
      await equip(cosmetic.id);
      final profile = await client
          .from('profiles')
          .select('credits')
          .eq('id', user.id)
          .single();
      return profile['credits'] as int? ?? 0;
    }

    final profile = await client
        .from('profiles')
        .select('credits')
        .eq('id', user.id)
        .single();
    final currentCredits = profile['credits'] as int? ?? 0;
    if (currentCredits < cosmetic.price) {
      throw Exception(
        'You need ${cosmetic.price - currentCredits} more Bro Coins.',
      );
    }

    final newCredits = currentCredits - cosmetic.price;
    final updated = await client
        .from('profiles')
        .update({'credits': newCredits})
        .eq('id', user.id)
        .eq('credits', currentCredits)
        .select('credits')
        .maybeSingle();
    if (updated == null) {
      throw Exception('Your coin balance changed. Please try again.');
    }

    final prefs = await SharedPreferences.getInstance();
    owned.add(cosmetic.id);
    await prefs.setStringList(_userKey('owned'), owned.toList());
    await equip(cosmetic.id);
    return updated['credits'] as int? ?? newCredits;
  }
}
