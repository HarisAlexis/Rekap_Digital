import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../models/daily_record_model.dart';
import '../utils/formatters.dart';
import 'state_views.dart';

class RecordsChart extends StatelessWidget {
  const RecordsChart({
    super.key,
    required this.records,
    required this.cartNames,
    this.isVendorView = false,
  });

  final List<DailyRecordModel> records;
  final Map<String, String> cartNames;
  final bool isVendorView;

  @override
  Widget build(BuildContext context) {
    final recent = records.take(7).toList().reversed.toList();
    if (recent.isEmpty) {
      return const EmptyStateView(
        title: 'Grafik Belum Tersedia',
        message: 'Belum ada catatan transaksi untuk ditampilkan pada grafik.',
        icon: Icons.bar_chart,
      );
    }

    int maxVal = 100000;
    for (final r in recent) {
      for (final v in [
        if (!isVendorView) r.salesAmount,
        r.expectedDeposit,
        r.actualDeposit ?? 0,
      ]) {
        if (v > maxVal) maxVal = v;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isVendorView
                  ? 'Grafik Setoran Saya'
                  : 'Grafik Penjualan vs Setoran Aktual',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              children: [
                _legend(
                  isVendorView ? AppColors.navyPrimary : AppColors.orangeAccent,
                  isVendorView ? 'Seharusnya' : 'Penjualan',
                ),
                _legend(AppColors.greenSuccess, 'Setoran Aktual'),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxVal * 1.15,
                  barGroups: List.generate(recent.length, (i) {
                    final r = recent[i];
                    final firstBar = isVendorView
                        ? r.expectedDeposit
                        : r.salesAmount;
                    final secondBar = r.actualDeposit ?? 0;
                    return BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: firstBar.toDouble(),
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                          color: isVendorView
                              ? AppColors.navyPrimary
                              : AppColors.orangeAccent,
                        ),
                        BarChartRodData(
                          toY: secondBar.toDouble(),
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                          color: AppColors.greenSuccess,
                        ),
                      ],
                    );
                  }),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 52,
                        getTitlesWidget: (val, _) => Text(
                          val >= 1000000
                              ? '${(val / 1000000).toStringAsFixed(1)}jt'
                              : '${(val / 1000).toStringAsFixed(0)}rb',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= recent.length) {
                            return const SizedBox.shrink();
                          }
                          final r = recent[idx];
                          final shortDate = r.businessDate.length >= 10
                              ? r.businessDate.substring(5)
                              : r.businessDate;
                          final sLabel = r.session == WorkSession.session1
                              ? 'S1'
                              : 'S2';
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '$shortDate\n$sLabel',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final r = recent[group.x];
                        final name = cartNames[r.cartId] ?? r.cartId;
                        return BarTooltipItem(
                          '$name\n${formatRupiah(rod.toY.round())}',
                          const TextStyle(color: Colors.white, fontSize: 11),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
