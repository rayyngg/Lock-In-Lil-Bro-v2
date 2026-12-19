import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';

class CalendarShopView extends StatefulWidget {
  const CalendarShopView({super.key, required this.initialCredits});

  final int initialCredits;

  @override
  State<CalendarShopView> createState() => _CalendarShopViewState();
}

class _CalendarShopViewState extends State<CalendarShopView> {
  late int _credits;
  Set<String> _owned = {CalendarCosmetic.defaultCosmetic.id};
  String _equipped = CalendarCosmetic.defaultCosmetic.id;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _credits = widget.initialCredits;
    _load();
  }

  Future<void> _load() async {
    final owned = await CalendarCosmeticService.loadOwned();
    final equipped = await CalendarCosmeticService.loadEquipped();
    if (!mounted) return;
    setState(() {
      _owned = owned;
      _equipped = equipped;
    });
  }

  Future<void> _select(CalendarCosmetic cosmetic) async {
    setState(() => _busyId = cosmetic.id);
    try {
      if (_owned.contains(cosmetic.id)) {
        await CalendarCosmeticService.equip(cosmetic.id);
      } else {
        final credits = await CalendarCosmeticService.purchase(cosmetic);
        _credits = credits;
        _owned = await CalendarCosmeticService.loadOwned();
      }
      if (!mounted) return;
      setState(() => _equipped = cosmetic.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${cosmetic.name} is now equipped.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _preview(CalendarCosmetic cosmetic) {
    return Container(
      height: 110,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cosmetic.surfaceColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Container(
            height: 28,
            decoration: BoxDecoration(
              color: cosmetic.primaryColor,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: cosmetic.accentColor),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: cosmetic.accentColor.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 18,
                        decoration: BoxDecoration(
                          color: cosmetic.primaryColor,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cosmetic Shop'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              avatar: const Icon(Icons.monetization_on, size: 18),
              label: Text('$_credits'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'App cosmetics',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Change the look of the whole app for 500 Bro Coins. Equip any owned style anytime.',
          ),
          const SizedBox(height: 16),
          for (final cosmetic in CalendarCosmetic.all)
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _preview(cosmetic),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cosmetic.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(cosmetic.description),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: _busyId == null || _busyId == cosmetic.id
                              ? () => _select(cosmetic)
                              : null,
                          child: _busyId == cosmetic.id
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  _equipped == cosmetic.id
                                      ? 'Equipped'
                                      : _owned.contains(cosmetic.id)
                                      ? 'Equip'
                                      : '${cosmetic.price} coins',
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
