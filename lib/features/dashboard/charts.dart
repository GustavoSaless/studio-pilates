import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

/// Barras verticais por mês (faturamento). O mês atual fica em dourado.
class MonthBars extends StatelessWidget {
  const MonthBars({super.key, required this.serie});
  final List<SerieMes> serie;

  @override
  Widget build(BuildContext context) {
    if (serie.isEmpty) return const SizedBox(height: 40);
    final max = serie.map((s) => s.valorCents).fold<int>(0, (a, b) => a > b ? a : b);
    final fmtMes = DateFormat('MMM', 'pt_BR');
    return SizedBox(
      height: 210,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < serie.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                FittedBox(
                  child: Text(
                    serie[i].valorCents == 0 ? '—' : formatMoney(serie[i].valorCents).replaceAll(',00', ''),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  height: max == 0 ? 4 : (140 * serie[i].valorCents / max).clamp(4, 140).toDouble(),
                  decoration: BoxDecoration(
                    color: i == serie.length - 1 ? AppColors.gold : AppColors.primary,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(fmtMes.format(serie[i].mes).replaceAll('.', ''),
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Barras horizontais com rótulo e quantidade.
class HorizontalBars extends StatelessWidget {
  const HorizontalBars({super.key, required this.items});
  final List<(String, int)> items;

  @override
  Widget build(BuildContext context) {
    final max = items.map((e) => e.$2).fold<int>(0, (a, b) => a > b ? a : b);
    return Column(children: [
      for (final (nome, qtd) in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(width: 130, child: Text(nome, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: max == 0 ? 0 : qtd / max,
                  minHeight: 12,
                  backgroundColor: AppColors.neutralSoft,
                  color: AppColors.primary,
                ),
              ),
            ),
            SizedBox(
                width: 36,
                child: Text('$qtd', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
    ]);
  }
}

/// Barra única dividida por situação, com legenda.
class StackedStatus extends StatelessWidget {
  const StackedStatus({super.key, required this.items});
  final List<(String, int, Color)> items;

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (a, b) => a + b.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 18,
          child: total == 0
              ? Container(color: AppColors.neutralSoft)
              : Row(children: [
                  for (final (_, n, c) in items)
                    if (n > 0) Expanded(flex: n, child: Container(color: c)),
                ]),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 18, runSpacing: 8, children: [
        for (final (label, n, c) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('$label: $n', style: const TextStyle(fontSize: 13)),
          ]),
      ]),
    ]);
  }
}
