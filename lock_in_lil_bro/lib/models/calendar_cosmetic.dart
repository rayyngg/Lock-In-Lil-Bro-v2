import 'package:flutter/material.dart';

class CalendarCosmetic {
  const CalendarCosmetic({
    required this.id,
    required this.name,
    required this.description,
    required this.primaryColor,
    required this.accentColor,
    required this.surfaceColor,
    this.price = 500,
  });

  final String id;
  final String name;
  final String description;
  final Color primaryColor;
  final Color accentColor;
  final Color surfaceColor;
  final int price;

  static const defaultCosmetic = CalendarCosmetic(
    id: 'green',
    name: 'Locked-in Green',
    description: 'The original focused green look.',
    primaryColor: Color(0xFF27A36B),
    accentColor: Color(0xFFC0D8CD),
    surfaceColor: Colors.white,
    price: 0,
  );

  static const all = [
    defaultCosmetic,
    CalendarCosmetic(
      id: 'red',
      name: 'Power Red',
      description: 'A bold red version for high-energy lock-ins.',
      primaryColor: Color(0xFFE84D4D),
      accentColor: Color(0xFFF3C4C4),
      surfaceColor: Colors.white,
    ),
    CalendarCosmetic(
      id: 'blue',
      name: 'Deep Focus Blue',
      description: 'A crisp blue version for calm concentration.',
      primaryColor: Color(0xFF2584D8),
      accentColor: Color(0xFFC2DDF4),
      surfaceColor: Colors.white,
    ),
    CalendarCosmetic(
      id: 'royal-purple',
      name: 'Royal Purple',
      description: 'A rich royal purple version with a regal finish.',
      primaryColor: Color(0xFF7047C8),
      accentColor: Color(0xFFD9CCF2),
      surfaceColor: Colors.white,
    ),
    CalendarCosmetic(
      id: 'yellow',
      name: 'Victory Yellow',
      description: 'A bright yellow version that keeps momentum visible.',
      primaryColor: Color(0xFFF2C94C),
      accentColor: Color(0xFFFFEDAD),
      surfaceColor: Colors.white,
    ),
  ];

  static CalendarCosmetic byId(String? id) {
    return all.firstWhere(
      (cosmetic) => cosmetic.id == id,
      orElse: () => defaultCosmetic,
    );
  }
}
