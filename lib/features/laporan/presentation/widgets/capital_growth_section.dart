import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../controllers/laporan_controller.dart';
import '../laporan_style.dart';

class CapitalGrowthSection extends ConsumerWidget {
  const CapitalGrowthSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = LaporanStyle.of(context);
    final capitalAsync = ref.watch(capitalMetricsProvider);

    return capitalAsync.when(
      data: (metrics) {
        final roi = metrics.roiPercentage;
        final isPositive = roi >= 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('Kumulatif')),
            ),
            const SizedBox(height: 8),
            // ROI Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: style.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: style.isDark
                      ? style.divider
                      : style.outline.withValues(alpha: 0.3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Pengembalian Modal (ROI)',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: style.secondary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isPositive
                              ? style.selection
                              : style.negativeBackground,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPositive
                                  ? Icons.trending_up
                                  : Icons.trending_down,
                              size: 14,
                              color: isPositive ? style.accent : style.negative,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${roi.toStringAsFixed(1).replaceAll('.', ',')}%',
                              style: TextStyle(
                                fontFamily: 'Geist',
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isPositive
                                    ? style.accent
                                    : style.negative,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    CurrencyFormatter.format(
                      metrics.netCapitalValue - metrics.initialCapital,
                    ),
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: style.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pertumbuhan Kapital',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 11,
                      color: style.secondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: style.isDark
                          ? style.surfaceRaised
                          : const Color(0xFFF4F7F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Modal Tercatat: ${CurrencyFormatter.format(metrics.initialCapital)}\n'
                      'Nilai Modal Saat Ini (Kas + Stok): ${CurrencyFormatter.format(metrics.netCapitalValue)}',
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: style.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Growth Chart
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: style.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: style.isDark
                      ? style.divider
                      : style.outline.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Riwayat Pertumbuhan Kapital',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: style.ink,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 180,
                    child: Builder(
                      builder: (context) {
                        double maxY = metrics.netCapitalValue;
                        for (final cap in metrics.historicalCapitals) {
                          if (cap > maxY) maxY = cap;
                        }

                        final groups = <BarChartGroupData>[];
                        for (
                          int i = 0;
                          i < metrics.historicalCapitals.length;
                          i++
                        ) {
                          final cap = metrics.historicalCapitals[i];
                          groups.add(
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: cap,
                                  color: style.outline,
                                  width: 20,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        groups.add(
                          BarChartGroupData(
                            x: metrics.historicalCapitals.length,
                            barRods: [
                              BarChartRodData(
                                toY: metrics.netCapitalValue,
                                color: isPositive
                                    ? style.accent
                                    : style.negative,
                                width: 20,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        );

                        return BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.spaceAround,
                            maxY: maxY * 1.2,
                            barTouchData: BarTouchData(
                              enabled: true,
                              touchTooltipData: BarTouchTooltipData(
                                getTooltipColor: (_) => style.tooltipBackground,
                                getTooltipItem:
                                    (group, groupIndex, rod, rodIndex) {
                                      return BarTooltipItem(
                                        CurrencyFormatter.format(rod.toY),
                                        TextStyle(
                                          color: style.tooltipText,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          fontFamily: 'Geist',
                                        ),
                                      );
                                    },
                              ),
                            ),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, meta) {
                                    final index = value.toInt();
                                    String text = '';
                                    if (index == 0 &&
                                        metrics.historicalCapitals.length ==
                                            1) {
                                      text = 'Modal';
                                    } else if (index == 0) {
                                      text = 'Awal';
                                    } else if (index ==
                                        metrics.historicalCapitals.length) {
                                      text = 'Skrg';
                                    } else {
                                      text = 'H-$index';
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Text(
                                        text,
                                        style: TextStyle(
                                          color: style.secondary,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Geist',
                                        ),
                                      ),
                                    );
                                  },
                                  reservedSize: 28,
                                ),
                              ),
                              leftTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (value) {
                                return FlLine(
                                  color: style.divider,
                                  strokeWidth: 1,
                                );
                              },
                            ),
                            borderData: FlBorderData(show: false),
                            barGroups: groups,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (_, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: style.negativeBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Gagal memuat metrik kapital.',
          style: TextStyle(color: style.negative),
        ),
      ),
    );
  }
}
