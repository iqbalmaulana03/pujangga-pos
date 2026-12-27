import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/report_period.dart';
import '../../domain/entities/sales_report_snapshot.dart';
import '../laporan_style.dart';

String _formatValueShort(double value) {
  if (value == 0) return '0';
  if (value >= 1000000000000) {
    return '${(value / 1000000000000).toStringAsFixed(1)}T';
  }
  if (value >= 1000000000) {
    return '${(value / 1000000000).toStringAsFixed(1)}B';
  }
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}k';
  }
  return value.toStringAsFixed(0);
}

enum _SalesChartMode { trend, comparison }

class SalesTrendCard extends StatefulWidget {
  const SalesTrendCard({
    required this.trend,
    required this.candles,
    required this.period,
    super.key,
  });

  final List<SalesTrendPoint> trend;
  final List<SalesCandlePoint> candles;
  final ReportPeriod period;

  @override
  State<SalesTrendCard> createState() => _SalesTrendCardState();
}

class _SalesTrendCardState extends State<SalesTrendCard> {
  _SalesChartMode _mode = _SalesChartMode.trend;
  int? _selectedBucketIndex;

  LaporanStyle get style => LaporanStyle.of(context);

  String get _periodText {
    switch (widget.period) {
      case ReportPeriod.harian:
        return 'Hari Ini';
      case ReportPeriod.mingguan:
        return 'Minggu Ini';
      case ReportPeriod.bulanan:
        return 'Bulan Ini';
      case ReportPeriod.tahunan:
        return 'Tahun Ini';
      case ReportPeriod.kustom:
        return 'Kustom';
    }
  }

  SalesCandlePoint? get _selectedCandle {
    if (widget.candles.isEmpty) return null;
    for (final candle in widget.candles) {
      if (candle.bucketIndex == _selectedBucketIndex) return candle;
    }
    return widget.candles.last;
  }

  @override
  Widget build(BuildContext context) {
    final selectedCandle = _selectedCandle;
    final title = _mode == _SalesChartMode.trend
        ? 'Tren Omzet'
        : 'Perbandingan Transaksi';
    final description = _mode == _SalesChartMode.trend
        ? 'Omzet pada setiap interval waktu.'
        : 'Lilin merangkum transaksi pertama, tertinggi, terendah, dan terakhir.';

    return Container(
      padding: style.isDark ? EdgeInsets.zero : const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.isDark ? null : style.surface,
        borderRadius: BorderRadius.circular(12),
        border: style.isDark
            ? null
            : Border.all(color: style.outline.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: style.ink,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: style.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: style.divider),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Wrap(
                      spacing: 2,
                      children: [
                        _modeChip('Tren', _SalesChartMode.trend),
                        _modeChip('Perbandingan', _SalesChartMode.comparison),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$_periodText · $description',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 11,
              color: style.secondary,
            ),
          ),
          const SizedBox(height: 12),
          if (_mode == _SalesChartMode.trend)
            _buildLineChart()
          else if (widget.candles.isEmpty)
            SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'Belum ada transaksi pada rentang ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 12,
                    color: style.secondary,
                  ),
                ),
              ),
            )
          else
            Column(
              children: [
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          if (widget.trend.isEmpty) return;
                          const left = 52.0;
                          const rightInset = 8.0;
                          final plotWidth =
                              constraints.maxWidth - left - rightInset;
                          if (plotWidth <= 0) return;
                          final relative =
                              ((details.localPosition.dx - left) / plotWidth)
                                  .clamp(0.0, 1.0);
                          final target = (relative * (widget.trend.length - 1))
                              .round();
                          final nearest = widget.candles.reduce((a, b) {
                            return (a.bucketIndex - target).abs() <=
                                    (b.bucketIndex - target).abs()
                                ? a
                                : b;
                          });
                          setState(() {
                            _selectedBucketIndex = nearest.bucketIndex;
                          });
                        },
                        child: CustomPaint(
                          painter: _SalesCandlestickPainter(
                            style: style,
                            trend: widget.trend,
                            candles: widget.candles,
                            selectedBucketIndex: selectedCandle?.bucketIndex,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                _buildCandleLegend(),
                if (selectedCandle != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${selectedCandle.label} · ${selectedCandle.transactionCount} transaksi',
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: style.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ohlcValue('Buka', selectedCandle.open),
                      _ohlcValue('Tertinggi', selectedCandle.high),
                      _ohlcValue('Terendah', selectedCandle.low),
                      _ohlcValue('Tutup', selectedCandle.close),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, _SalesChartMode mode) {
    final selected = _mode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _mode = mode);
      },
      showCheckmark: false,
      selectedColor: style.selection,
      backgroundColor: style.background,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        fontFamily: 'Geist',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: selected ? style.accent : style.secondary,
      ),
    );
  }

  Widget _buildLineChart() {
    final style = this.style;
    if (widget.trend.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Belum ada data laporan.',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 12,
              color: style.secondary,
            ),
          ),
        ),
      );
    }

    final maxValue = widget.trend.fold<double>(
      0,
      (maximum, point) => point.value > maximum ? point.value : maximum,
    );
    final chartMax = maxValue > 0 ? maxValue * 1.2 : 1.0;
    final interval = chartMax / 4;
    final labelIndices = widget.trend.length > 8
        ? List<int>.generate(
            8,
            (step) => ((widget.trend.length - 1) * step / 7).round(),
          ).toSet()
        : Set<int>.from(
            List<int>.generate(widget.trend.length, (index) => index),
          );

    return SizedBox(
      height: 190,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: math.max(1, widget.trend.length - 1).toDouble(),
          minY: 0,
          maxY: chartMax,
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => style.tooltipBackground,
              getTooltipItems: (spots) => spots
                  .map(
                    (spot) => LineTooltipItem(
                      CurrencyFormatter.format(spot.y),
                      TextStyle(
                        color: style.tooltipText,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        fontFamily: 'Geist',
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 ||
                      index >= widget.trend.length ||
                      !labelIndices.contains(index)) {
                    return const SizedBox();
                  }
                  var label = widget.trend[index].label;
                  if (widget.trend.length >= 24 && label.contains(':')) {
                    label = label.split(':').first;
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: style.secondary,
                        fontSize: 8,
                        fontFamily: 'Geist',
                      ),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: interval,
                getTitlesWidget: (value, meta) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      _formatValueShort(value),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: style.secondary,
                        fontSize: 10,
                        fontFamily: 'Geist',
                      ),
                    ),
                  );
                },
              ),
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
            horizontalInterval: interval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: style.divider,
              strokeWidth: 1,
              dashArray: style.isDark && value != 0 ? const [2, 2] : null,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < widget.trend.length; i++)
                  FlSpot(i.toDouble(), widget.trend[i].value),
              ],
              isCurved: false,
              color: style.accent,
              barWidth: 2.5,
              dotData: FlDotData(
                show: widget.trend.length <= 14,
                getDotPainter: (spot, percent, bar, index) =>
                    FlDotCirclePainter(
                      radius: 3,
                      color: style.surface,
                      strokeWidth: 2,
                      strokeColor: style.accent,
                    ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: style.isDark
                    ? style.selection.withValues(alpha: 0.6)
                    : style.accent.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }

  Widget _buildCandleLegend() {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        _legendSwatch(style.accent, 'Naik'),
        _legendSwatch(style.chartDecrease, 'Turun'),
        Text(
          'Ketuk lilin untuk rincian',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 10,
            color: style.secondary,
          ),
        ),
      ],
    );
  }

  Widget _legendSwatch(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 10,
            color: style.secondary,
          ),
        ),
      ],
    );
  }

  Widget _ohlcValue(String label, double value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 9,
                color: style.secondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              CurrencyFormatter.format(value),
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: style.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesCandlestickPainter extends CustomPainter {
  const _SalesCandlestickPainter({
    required this.style,
    required this.trend,
    required this.candles,
    required this.selectedBucketIndex,
  });

  final LaporanStyle style;
  final List<SalesTrendPoint> trend;
  final List<SalesCandlePoint> candles;
  final int? selectedBucketIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (trend.isEmpty ||
        candles.isEmpty ||
        size.width <= 64 ||
        size.height <= 40) {
      return;
    }

    const left = 52.0;
    const right = 8.0;
    const top = 8.0;
    const bottom = 30.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (plot.width <= 0 || plot.height <= 0) return;

    var minValue = candles.first.low;
    var maxValue = candles.first.high;
    for (final candle in candles.skip(1)) {
      if (candle.low < minValue) minValue = candle.low;
      if (candle.high > maxValue) maxValue = candle.high;
    }
    final rawRange = maxValue - minValue;
    final padding = math
        .max(math.max(rawRange * 0.1, maxValue.abs() * 0.1), 1.0)
        .toDouble();
    final minY = math.max(0.0, minValue - padding).toDouble();
    final maxY = maxValue + padding;
    final yRange = math.max(maxY - minY, 1.0).toDouble();

    double yFor(double value) =>
        plot.bottom - ((value - minY) / yRange) * plot.height;
    double xFor(int index) => trend.length <= 1
        ? plot.left + plot.width / 2
        : plot.left + (index / (trend.length - 1)) * plot.width;

    final gridPaint = Paint()
      ..color = style.divider
      ..strokeWidth = 1;
    for (var step = 0; step <= 4; step++) {
      final fraction = step / 4;
      final y = plot.bottom - fraction * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final value = minY + fraction * yRange;
      _drawText(
        canvas,
        _formatValueShort(value),
        Offset(0, y - 6),
        TextStyle(color: style.secondary, fontSize: 9, fontFamily: 'Geist'),
        maxWidth: left - 5,
        textAlign: TextAlign.right,
      );
    }

    final labelIndices = trend.length > 8
        ? List<int>.generate(
            8,
            (step) => ((trend.length - 1) * step / 7).round(),
          ).toSet()
        : Set<int>.from(List<int>.generate(trend.length, (index) => index));
    for (final index in labelIndices) {
      var label = trend[index].label;
      if (trend.length >= 24 && label.contains(':')) {
        label = label.split(':').first;
      }
      _drawText(
        canvas,
        label,
        Offset(xFor(index) - 18, plot.bottom + 7),
        TextStyle(color: style.secondary, fontSize: 8, fontFamily: 'Geist'),
        maxWidth: 36,
        textAlign: TextAlign.center,
      );
    }

    final slotWidth = plot.width / trend.length;
    final bodyWidth = (slotWidth * 0.52).clamp(2.0, 12.0).toDouble();
    for (final candle in candles) {
      final x = xFor(candle.bucketIndex);
      if (candle.bucketIndex == selectedBucketIndex) {
        final selectedPaint = Paint()
          ..color = style.selection.withValues(alpha: 0.55);
        canvas.drawRect(
          Rect.fromLTRB(
            x - slotWidth / 2,
            plot.top,
            x + slotWidth / 2,
            plot.bottom,
          ),
          selectedPaint,
        );
      }

      final color = candle.close >= candle.open
          ? style.accent
          : style.chartDecrease;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(x, yFor(candle.high)),
        Offset(x, yFor(candle.low)),
        paint,
      );

      final openY = yFor(candle.open);
      final closeY = yFor(candle.close);
      final bodyTop = math.min(openY, closeY).toDouble();
      final bodyBottom = math.max(openY, closeY).toDouble();
      final bodyHeight = math.max(bodyBottom - bodyTop, 2.0).toDouble();
      canvas.drawRect(
        Rect.fromLTWH(
          x - bodyWidth / 2,
          bodyTop - (bodyHeight == 2.0 && bodyBottom == bodyTop ? 1 : 0),
          bodyWidth,
          bodyHeight,
        ),
        paint,
      );
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    required double maxWidth,
    TextAlign textAlign = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _SalesCandlestickPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.trend != trend ||
      oldDelegate.candles != candles ||
      oldDelegate.selectedBucketIndex != selectedBucketIndex;
}
