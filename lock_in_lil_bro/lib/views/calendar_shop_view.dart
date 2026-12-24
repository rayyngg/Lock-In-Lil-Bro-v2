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
  CosmeticInventory? _inventory;
  String? _busyId;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _credits = widget.initialCredits;
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final inventory = await CalendarCosmeticService.inventory();
      if (!mounted) return;
      setState(() {
        _inventory = inventory;
        _credits = inventory.credits;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _select(CalendarCosmetic cosmetic) async {
    final current = _inventory;
    if (_busyId != null || current == null) return;
    final action = current.owned.contains(cosmetic.id)
        ? CosmeticAction.equip
        : current.restores > 0
        ? CosmeticAction.restore
        : CosmeticAction.purchase;
    setState(() => _busyId = cosmetic.id);
    try {
      final updated = await CalendarCosmeticService.inventory(
        action: action,
        id: cosmetic.id,
      );
      if (!mounted) return;
      setState(() {
        _inventory = updated;
        _credits = updated.credits;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${cosmetic.name} is now equipped.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().startsWith('Exception: ')
                ? error.toString().substring('Exception: '.length)
                : 'Could not confirm the change. Reload your colors before trying again.',
          ),
          action: SnackBarAction(
            label: 'Reload',
            onPressed: () {
              if (!mounted || _busyId != null) return;
              setState(() => _inventory = null);
              _load();
            },
          ),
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
    final inventory = _inventory;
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
      body: _failed
          ? Center(
              child: TextButton(
                onPressed: _load,
                child: const Text('Could not load your colors. Retry'),
              ),
            )
          : inventory == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'App cosmetics',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Change the look of the whole app for 500 Bro Coins. Equip any owned style anytime.',
                  ),
                  const SizedBox(height: 16),
                  if (inventory.restores > 0)
                    Text(
                      inventory.restores == 1
                          ? 'You can restore one previous purchase for free.'
                          : 'You can restore ${inventory.restores} previous purchases for free.',
                    ),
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
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final compact = constraints.maxWidth < 300;
                                return Flex(
                                  direction: compact
                                      ? Axis.vertical
                                      : Axis.horizontal,
                                  crossAxisAlignment: compact
                                      ? CrossAxisAlignment.stretch
                                      : CrossAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      flex: compact ? 0 : 1,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            cosmetic.name,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                          ),
                                          Text(cosmetic.description),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12, height: 12),
                                    FilledButton(
                                      onPressed:
                                          _busyId == null &&
                                              inventory.equipped != cosmetic.id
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
                                              inventory.equipped == cosmetic.id
                                                  ? 'Equipped'
                                                  : inventory.owned.contains(
                                                      cosmetic.id,
                                                    )
                                                  ? 'Equip'
                                                  : inventory.restores > 0
                                                  ? 'Restore'
                                                  : '${cosmetic.price} coins',
                                            ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
