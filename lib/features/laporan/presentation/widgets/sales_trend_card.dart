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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LaporanStyle.outline.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: LaporanStyle.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _periodText,
                style: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 11,
                  color: LaporanStyle.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _modeChip('Tren', _SalesChartMode.trend),
              _modeChip('Perbandingan', _SalesChartMode.comparison),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 11,
              color: LaporanStyle.secondary,
            ),
          ),
          const SizedBox(height: 12),
          if (_mode == _SalesChartMode.trend)
            _buildLineChart()
          else if (widget.candles.isEmpty)
            const SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'Belum ada transaksi pada rentang ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 12,
                    color: LaporanStyle.secondary,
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
                          const left = 54.0;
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
                      style: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: LaporanStyle.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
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
      selectedColor: LaporanStyle.selection,
      backgroundColor: const Color(0xFFF3F6F5),
      side: BorderSide(
        color: selected ? LaporanStyle.accent : LaporanStyle.outline,
      ),
      labelStyle: TextStyle(
        fontFamily: 'Geist',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: selected ? LaporanStyle.accent : LaporanStyle.secondary,
      ),
    );
  }

  Widget _buildLineChart() {
    if (widget.trend.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Belum ada data laporan.',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 12,
              color: LaporanStyle.secondary,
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
              getTooltipColor: (_) => LaporanStyle.ink,
              getTooltipItems: (spots) => spots
                  .map(
                    (spot) => LineTooltipItem(
                      CurrencyFormatter.format(spot.y),
                      const TextStyle(
                        color: Colors.white,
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
                      style: const TextStyle(
                        color: LaporanStyle.secondary,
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
                  if (value == 0) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      _formatValueShort(value),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: LaporanStyle.secondary,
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
            getDrawingHorizontalLine: (_) =>
                const FlLine(color: Color(0xFFECEEED), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < widget.trend.length; i++)
                  FlSpot(i.toDouble(), widget.trend[i].value),
              ],
              isCurved: false,
              color: LaporanStyle.accent,
              barWidth: 2.5,
              dotData: FlDotData(show: widget.trend.length <= 14),
              belowBarData: BarAreaData(
                show: true,
                color: LaporanStyle.accent.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }

  Widget _buildCandleLegend() {
    return Row(
      children: [
        _legendSwatch(LaporanStyle.accent, 'Naik'),
        const SizedBox(width: 16),
        _legendSwatch(const Color(0xFFB3261E), 'Turun'),
        const Spacer(),
        const Text(
          'Ketuk lilin untuk rincian',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 10,
            color: LaporanStyle.secondary,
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
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 10,
            color: LaporanStyle.secondary,
          ),
        ),
      ],
    );
  }

  Widget _ohlcValue(String label, double value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 9,
              color: LaporanStyle.secondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            CurrencyFormatter.format(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: LaporanStyle.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesCandlestickPainter extends CustomPainter {
  const _SalesCandlestickPainter({
    required this.trend,
    required this.candles,
    required this.selectedBucketIndex,
  });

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
      ..color = const Color(0xFFECEEED)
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
        const TextStyle(
          color: LaporanStyle.secondary,
          fontSize: 9,
          fontFamily: 'Geist',
        ),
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
        const TextStyle(
          color: LaporanStyle.secondary,
          fontSize: 8,
          fontFamily: 'Geist',
        ),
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
          ..color = LaporanStyle.selection.withValues(alpha: 0.55);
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
          ? LaporanStyle.accent
          : const Color(0xFFB3261E);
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
      oldDelegate.trend != trend ||
      oldDelegate.candles != candles ||
      oldDelegate.selectedBucketIndex != selectedBucketIndex;
}
