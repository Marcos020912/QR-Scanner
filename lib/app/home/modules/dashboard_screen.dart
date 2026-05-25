import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  Widget build(BuildContext context) {
    final cashIsOpen = controller.cash.isOpen;
    final sales = controller.sales;
    final stats = cashIsOpen ? _openCashStats() : _closedCashStats();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _CashStatusCard(cashIsOpen: cashIsOpen),
        const SizedBox(height: 14),
        Text(
          cashIsOpen ? 'Resumen de turno activo' : 'Resumen con caja cerrada',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const spacing = 12.0;
            const minTileWidth = 150.0;
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            final rawCount =
                ((constraints.maxWidth + spacing) / (minTileWidth + spacing))
                    .floor();
            final crossAxisCount = rawCount.clamp(1, 2);
            final cardHeight = textScale > 1.2 ? 150.0 : 136.0;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: stats.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                mainAxisExtent: cardHeight,
              ),
              itemBuilder: (BuildContext context, int index) {
                final stat = stats[index];
                return _StatCard(
                  label: stat.label,
                  value: stat.value,
                  icon: stat.icon,
                );
              },
            );
          },
        ),
        const SizedBox(height: 20),
        Text('Ultimas ventas', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (sales.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Aun no hay ventas registradas.'),
            ),
          )
        else
          ...sales.reversed
              .take(8)
              .map(
                (SaleRecord sale) => Card(
                  child: ListTile(
                    title: Text(
                      '${sale.customerName} - ${sale.total.toStringAsFixed(2)}',
                    ),
                    subtitle: Text(
                      '${sale.lines.length} items | ${sale.createdAt}',
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  List<_DashboardStat> _openCashStats() {
    return <_DashboardStat>[
      _DashboardStat(
        label: 'Ventas',
        value: '${controller.sales.length}',
        icon: Icons.receipt_long,
      ),
      _DashboardStat(
        label: 'Total vendido',
        value: controller.totalSales.toStringAsFixed(2),
        icon: Icons.attach_money,
      ),
      _DashboardStat(
        label: 'Pagos transferencia',
        value: '${controller.transferPaymentsCount}',
        icon: Icons.compare_arrows,
      ),
      _DashboardStat(
        label: 'Pagos efectivo',
        value: '${controller.cashPaymentsCount}',
        icon: Icons.payments,
      ),
    ];
  }

  List<_DashboardStat> _closedCashStats() {
    return <_DashboardStat>[
      _DashboardStat(
        label: 'Clientes',
        value: '${controller.customers.length}',
        icon: Icons.people,
      ),
      _DashboardStat(
        label: 'Productos',
        value: '${controller.products.length}',
        icon: Icons.inventory_2,
      ),
      _DashboardStat(
        label: 'Proveedores',
        value: '${controller.providers.length}',
        icon: Icons.local_shipping,
      ),
    ];
  }
}

class _DashboardStat {
  const _DashboardStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}

class _CashStatusCard extends StatelessWidget {
  const _CashStatusCard({required this.cashIsOpen});

  final bool cashIsOpen;

  @override
  Widget build(BuildContext context) {
    final statusText = cashIsOpen ? 'Caja abierta' : 'Caja cerrada';
    final statusColor = cashIsOpen ? Colors.green : Colors.orange;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(Icons.point_of_sale, color: statusColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                statusText,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: theme.colorScheme.primary),
            const Spacer(),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
