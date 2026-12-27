import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/capital_metrics.dart';
import '../controllers/laporan_controller.dart';
import '../laporan_style.dart';

class CapitalGrowthSection extends ConsumerWidget {
  const CapitalGrowthSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? colors.onSurface : LaporanStyle.ink;
    final secondary = dark ? colors.onSurfaceVariant : LaporanStyle.secondary;
    final accent = dark ? colors.primary : LaporanStyle.accent;
    final outline = dark ? colors.outlineVariant : LaporanStyle.outline;
    final inset = dark ? theme.scaffoldBackgroundColor : Colors.white;
    final raised = dark
        ? colors.surfaceContainerHighest
        : const Color(0xFFF4F7F6);
    final danger = dark ? colors.error : LaporanStyle.negative;
    final labelStyle = TextStyle(color: secondary, fontSize: 12);
    final capitalAsync = ref.watch(capitalMetricsProvider);

    return capitalAsync.when(
      data: (metrics) {
        final current = metrics.netCapitalValue;
        final growth = current - metrics.initialCapital;
        final roi = metrics.roiPercentage;
        final hasRoi = metrics.initialCapital > 0;
        final empty =
            metrics.historicalCapitals.isEmpty &&
            metrics.initialCapital == 0 &&
            metrics.currentCash == 0 &&
            metrics.currentStockValue == 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Ringkasan Modal', style: labelStyle)),
                const SizedBox(width: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: raised,
                    border: Border.all(color: outline),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    child: Text('Kumulatif', style: labelStyle),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (empty)
              Text('Belum ada data modal', style: labelStyle)
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final cards = [
                    _CapitalValue(
                      label: 'Pengembalian Modal (ROI)',
                      value: hasRoi
                          ? '${roi.toStringAsFixed(1).replaceAll('.', ',')}%'
                          : '—',
                      labelStyle: labelStyle,
                      valueColor: !hasRoi
                          ? secondary
                          : (roi < 0 ? danger : accent),
                      background: inset,
                      outline: outline,
                    ),
                    _CapitalValue(
                      label: 'Pertumbuhan Kapital',
                      value:
                          '${growth > 0 ? '+' : ''}${CurrencyFormatter.format(growth)}',
                      labelStyle: labelStyle,
                      valueColor: growth < 0 ? danger : ink,
                      background: inset,
                      outline: outline,
                    ),
                  ];
                  if (constraints.maxWidth < 270 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: cards,
                    );
                  }
                  return IntrinsicHeight(
                    child: Row(
                      spacing: 10,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final card in cards) Expanded(child: card),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: raised,
                  border: Border.all(color: outline),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 10,
                  children: [
                    _balance(
                      'Modal Tercatat',
                      metrics.initialCapital,
                      labelStyle,
                      ink,
                    ),
                    _balance(
                      'Nilai Modal Saat Ini (Kas + Stok)',
                      current,
                      labelStyle,
                      ink,
                      end: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Riwayat Pertumbuhan Kapital',
                style: TextStyle(
                  color: ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _CapitalGrowthChart(
                metrics: metrics,
                accent: accent,
                outline: outline,
                axisColor: secondary,
                tooltipBackground: dark ? raised : LaporanStyle.ink,
                tooltipForeground: dark ? ink : Colors.white,
              ),
            ],
          ],
        );
      },
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CircularProgressIndicator(color: accent),
        ),
      ),
      error: (_, _) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dark ? colors.errorContainer : const Color(0xFFFFDAD6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Gagal memuat metrik kapital.',
          style: TextStyle(color: danger),
        ),
      ),
    );
  }

  Widget _balance(
    String label,
    double amount,
    TextStyle labelStyle,
    Color ink, {
    bool end = false,
  }) {
    final alignment = end ? TextAlign.end : TextAlign.start;
    return Expanded(
      child: Column(
        crossAxisAlignment: end
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle, textAlign: alignment),
          Text(
            CurrencyFormatter.format(amount),
            textAlign: alignment,
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CapitalValue extends StatelessWidget {
  const _CapitalValue({
    required this.label,
    required this.value,
    required this.labelStyle,
    required this.valueColor,
    required this.background,
    required this.outline,
  });

  final String label;
  final String value;
  final TextStyle labelStyle;
  final Color valueColor;
  final Color background;
  final Color outline;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: outline),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(label, style: labelStyle),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _CapitalGrowthChart extends StatelessWidget {
  const _CapitalGrowthChart({
    required this.metrics,
    required this.accent,
    required this.outline,
    required this.axisColor,
    required this.tooltipBackground,
    required this.tooltipForeground,
  });

  final CapitalMetrics metrics;
  final Color accent;
  final Color outline;
  final Color axisColor;
  final Color tooltipBackground;
  final Color tooltipForeground;

  @override
  Widget build(BuildContext context) {
    final values = [...metrics.historicalCapitals, metrics.netCapitalValue];
    final last = values.length - 1;
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final padding = min == max
        ? math.max(max.abs() * .1, 1.0)
        : (max - min) * .12;
    final axisStyle = TextStyle(fontSize: 10, color: axisColor);
    final compact = NumberFormat.compact(locale: 'id');
    final labelCount = math.min(values.length, 5);
    final indices = {
      0,
      for (var step = 1; step < labelCount; step++)
        (last * step / (labelCount - 1)).round(),
    };

    return SizedBox(
      height: 170,
      child: LineChart(
        LineChartData(
          minX: -.35,
          maxX: last + .35,
          minY: min - padding,
          maxY: max + padding,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: outline, strokeWidth: 1, dashArray: [2, 2]),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 59,
                minIncluded: false,
                maxIncluded: false,
                getTitlesWidget: (value, meta) => SideTitleWidget(
                  meta: meta,
                  space: 4,
                  child: Text(compact.format(value), style: axisStyle),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                minIncluded: false,
                maxIncluded: false,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (!indices.contains(index)) return const SizedBox.shrink();
                  final label = index == last
                      ? 'Skrg'
                      : (index == 0 ? 'Awal' : 'H-$index');
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(label, style: axisStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => tooltipBackground,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    CurrencyFormatter.format(spot.y),
                    TextStyle(
                      color: tooltipForeground,
                      fontFamily: 'Geist',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (final (index, value) in values.indexed)
                  FlSpot(index.toDouble(), value),
              ],
              color: accent,
              barWidth: 2.2,
              isStrokeCapRound: true,
              dotData: FlDotData(show: values.length <= 14),
              belowBarData: BarAreaData(
                show: true,
                color: accent.withValues(alpha: .16),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }
}
