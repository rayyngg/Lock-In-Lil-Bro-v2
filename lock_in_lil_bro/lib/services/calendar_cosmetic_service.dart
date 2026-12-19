import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';

typedef CosmeticInventory = ({
  Set<String> owned,
  String equipped,
  int credits,
  int restores,
});

enum CosmeticAction { sync, equip, purchase, restore }

class CalendarCosmeticService {
  static final equippedId = ValueNotifier(CalendarCosmetic.defaultCosmetic.id);
  static String? get _account => Supabase.instance.client.auth.currentUser?.id;
  static int _revision = 0;

  static Future<void> loadCachedTheme() async {
    final account = _account;
    final revision = ++_revision;
    final prefs = await SharedPreferences.getInstance();
    if (account != _account || revision != _revision) return;
    final id = account == null
        ? null
        : prefs.getString('calendar_cosmetics_${account}_equipped');
    equippedId.value = CalendarCosmetic.byId(id).id;
  }

  static Future<CosmeticInventory> inventory({
    CosmeticAction action = CosmeticAction.sync,
    String? id,
  }) async {
    final account = _account;
    if (account == null) throw Exception('No logged-in user.');
    final revision = ++_revision;
    final key = 'calendar_cosmetics_$account';
    final prefs = await SharedPreferences.getInstance();
    final sync = action == CosmeticAction.sync;
    final Map<String, dynamic> row;
    try {
      row = await Supabase.instance.client.rpc(
        'calendar_cosmetic_inventory',
        params: {
          'p_account_id': account,
          'p_action': action.name,
          'p_id': sync ? prefs.getString('${key}_equipped') : id,
          if (sync)
            'p_legacy_ids': prefs.getStringList('${key}_owned') ?? <String>[],
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == 'P0001') throw Exception(error.message);
      rethrow;
    }
    if (account != _account || row['user_id'] != account) {
      throw Exception('Account changed. Reopen the shop.');
    }
    final snapshot = (
      owned: (row['owned_ids'] as List).cast<String>().toSet(),
      equipped: row['equipped_id'] as String,
      credits: row['credits'] as int,
      restores: row['restores_remaining'] as int,
    );
    // A slow startup sync must not undo a more recent selection or sign-out.
    if (revision == _revision) {
      equippedId.value = snapshot.equipped;
      try {
        await Future.wait([
          prefs.setString('${key}_equipped', snapshot.equipped),
          prefs.setStringList('${key}_owned', snapshot.owned.toList()),
        ]);
      } catch (error) {
        debugPrint('Could not cache cosmetic inventory: $error');
      }
    }
    return snapshot;
  }
}
