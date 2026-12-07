import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';

/// Opens a scrollable modal bottom sheet displaying digital payslip breakdown
/// (`Gaji Pokok + Insentif Delivery - Potongan = Gaji Bersih`) and delivery commissions.
Future<void> showPayrollDetailSheet(
  BuildContext context, {
  required PayrollModel payroll,
  Future<PayrollModel?> Function(int id)? onLoadDetail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) =>
        PayrollDetailSheet(payroll: payroll, onLoadDetail: onLoadDetail),
  );
}

/// Interactive payslip detail modal with overflow protection and Rupiah formatting.
class PayrollDetailSheet extends StatefulWidget {
  /// Creates a [PayrollDetailSheet].
  const PayrollDetailSheet({
    required this.payroll,
    this.onLoadDetail,
    super.key,
  });

  /// Initial payroll record.
  final PayrollModel payroll;

  /// Optional detail loader calling `GET /api/v1/finance/payroll/{id}`.
  final Future<PayrollModel?> Function(int id)? onLoadDetail;

  @override
  State<PayrollDetailSheet> createState() => _PayrollDetailSheetState();
}

class _PayrollDetailSheetState extends State<PayrollDetailSheet> {
  late PayrollModel _payroll;
  bool _isLoadingDetail = false;

  @override
  void initState() {
    super.initState();
    _payroll = widget.payroll;
    if (widget.onLoadDetail != null && _payroll.id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _hydrateDetail();
      });
    }
  }

  Future<void> _hydrateDetail() async {
    setState(() => _isLoadingDetail = true);
    try {
      final detailed = await widget.onLoadDetail!.call(_payroll.id);
      if (mounted && detailed != null) {
        setState(() => _payroll = detailed);
      }
    } finally {
      if (mounted) setState(() => _isLoadingDetail = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final statusColor = _payroll.status.colorFor(palette);
    final statusBg = _payroll.status.softColorFor(palette);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _payroll.nomorSlip,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _payroll.namaKaryawan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            '${_payroll.roleKaryawan} • ${_payroll.periodLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _payroll.status.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 14),
                Text(
                  'Rincian Komponen Gaji',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    children: [
                      _ComponentLine(
                        label: 'Gaji Pokok',
                        value: CurrencyFormatter.formatIdr(_payroll.gajiPokok),
                      ),
                      const SizedBox(height: 8),
                      _ComponentLine(
                        label: '+ Insentif Delivery',
                        value: CurrencyFormatter.formatIdr(
                          _payroll.totalInsentif,
                        ),
                        valueColor: palette.info,
                      ),
                      const SizedBox(height: 8),
                      _ComponentLine(
                        label: '- Potongan',
                        value:
                            '-${CurrencyFormatter.formatIdr(_payroll.totalPotongan)}',
                        valueColor: _payroll.totalPotongan > 0
                            ? palette.danger
                            : palette.textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Divider(height: 1, color: palette.border),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '= Gaji Bersih',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyFormatter.formatIdr(_payroll.gajiBersih),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: palette.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rincian Insentif Pengantaran (${_payroll.incentiveDetails.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (_isLoadingDetail)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_payroll.incentiveDetails.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      _isLoadingDetail
                          ? 'Memuat rincian komisi pengantaran...'
                          : 'Tidak ada rincian bonus pengantaran tambahan pada periode ini.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._payroll.incentiveDetails.map(
                    (item) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                if (item.subtitle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyFormatter.formatIdr(item.amount),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_payroll.tanggalDibayar != null) ...[
                  const SizedBox(height: 8),
                  _ComponentLine(
                    label: 'Tanggal Pencairan',
                    value: DateFormatter.formatDateTime(
                      _payroll.tanggalDibayar!,
                    ),
                  ),
                ],
                if (_payroll.catatan != null &&
                    _payroll.catatan!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      'Catatan: ${_payroll.catatan}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextButton(
                  key: const ValueKey('payroll_detail_close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComponentLine extends StatelessWidget {
  const _ComponentLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: palette.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor ?? palette.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
