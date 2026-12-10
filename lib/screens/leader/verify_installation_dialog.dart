import 'package:material_ui/material_ui.dart';
import '../../models/customer_model.dart';
import '../admin/report_verification_dialog.dart';

/// Dialog Leader untuk memeriksa laporan instalasi teknisi,
/// lalu menyetujui (Selesai) atau meminta revisi.
///
/// Memakai ulang [ReportVerificationDialog] agar logika approve/revisi
/// tetap di satu tempat.
class VerifyInstallationDialog extends StatelessWidget {
  final CustomerModel customer;

  const VerifyInstallationDialog({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    return ReportVerificationDialog(customer: customer);
  }
}
