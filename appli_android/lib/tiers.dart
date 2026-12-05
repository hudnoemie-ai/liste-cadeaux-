import 'package:flutter/material.dart';

class Tier {
  final int order;
  final String label;
  const Tier(this.order, this.label);
}

num? parsePrice(dynamic v) {
  if (v == null) return null;
  if (v is num) return v;
  return num.tryParse(v.toString().replaceAll(',', '.'));
}

Tier tierOf(num? price) {
  if (price == null) return const Tier(4, 'Prix non précisé');
  if (price < 20) return const Tier(0, 'Petits plaisirs · moins de 20 €');
  if (price < 50) return const Tier(1, '20 à 50 €');
  if (price < 100) return const Tier(2, '50 à 100 €');
  return const Tier(3, '100 € et plus');
}

String fmtPrice(num? p) {
  if (p == null) return '';
  if (p % 1 == 0) return '${p.toInt()} €';
  return '${p.toStringAsFixed(2).replaceAll('.', ',')} €';
}

IconData visIcon(String? v) {
  switch (v) {
    case 'family':
      return Icons.groups_outlined;
    case 'restricted':
      return Icons.person_add_alt_1_outlined;
    default:
      return Icons.lock_outline;
  }
}

String visLabel(String? v) {
  switch (v) {
    case 'family':
      return 'Visible par tout le groupe';
    case 'restricted':
      return 'Visible par les personnes choisies';
    default:
      return 'Privée';
  }
}
