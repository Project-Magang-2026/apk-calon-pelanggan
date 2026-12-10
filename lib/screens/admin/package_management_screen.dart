import 'package:material_ui/material_ui.dart';
import '../../models/package_model.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';

class PackageManagementScreen extends StatefulWidget {
  const PackageManagementScreen({super.key});

  @override
  State<PackageManagementScreen> createState() =>
      _PackageManagementScreenState();
}

class _PackageManagementScreenState extends State<PackageManagementScreen> {
  final CustomerRepository _repository = CustomerRepository();

  @override
  void initState() {
    super.initState();
    _repository.fetchPackages();
  }

  String _formatSpeedDisplay(int speedMbps) {
    if (speedMbps >= 1000) {
      final gbps = speedMbps / 1000.0;
      if (speedMbps % 1000 == 0) {
        return '${gbps.toInt()} Gbps';
      }
      final formatted = gbps.toStringAsFixed(gbps * 10 % 1 == 0 ? 1 : 2);
      return '$formatted Gbps';
    }
    return '$speedMbps Mbps';
  }

  String _formatRupiah(num value) {
    final intVal = value.round();
    final str = intVal.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final reversedIndex = str.length - i;
      if (i > 0 && reversedIndex % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  void _openPackageFormSheet({PackageModel? existing}) {
    final bool isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final speedCtrl = TextEditingController(
      text: existing != null
          ? (existing.speedMbps >= 1000 && existing.speedMbps % 1000 == 0
              ? (existing.speedMbps ~/ 1000).toString()
              : existing.speedMbps.toString())
          : '',
    );
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toInt().toString() : '',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final List<TextEditingController> featureCtrls =
        (existing != null && existing.features.isNotEmpty)
            ? existing.features
                .map((f) => TextEditingController(text: f))
                .toList()
            : [
                TextEditingController(text: 'Kuota Unlimited tanpa FUP'),
                TextEditingController(text: '100% Kabel Fiber Optic'),
                TextEditingController(text: 'Gratis penjadwalan survei'),
              ];

    String speedUnit = (existing != null &&
            existing.speedMbps >= 1000 &&
            existing.speedMbps % 1000 == 0)
        ? 'Gbps'
        : 'Mbps';
    bool isPopular = existing?.isPopular ?? false;
    bool isActive = existing?.isActive ?? true;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppConstants.hairlineBorderStrong,
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusPill),
                        ),
                      ),
                    ),
                    Text(
                      isEdit ? 'Edit Paket Internet' : 'Tambah Paket Baru',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Perubahan paket langsung disinkronkan ke formulir registrasi pelanggan.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Nama Paket
                    const Text(
                      'Nama Paket',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Mi-Home 50 Mbps',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Kecepatan + Satuan Mbps / Gbps
                    const Text(
                      'Kecepatan Bandwidth',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: speedCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: AppStyle.tabularNumber,
                            decoration: InputDecoration(
                              hintText: speedUnit == 'Gbps' ? '1' : '50',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: AppConstants.canvasBackground,
                            borderRadius:
                                BorderRadius.circular(AppStyle.radiusControl),
                            border: Border.all(
                              color: AppConstants.hairlineBorder,
                            ),
                          ),
                          child: Row(
                            children: ['Mbps', 'Gbps'].map((unit) {
                              final selected = speedUnit == unit;
                              return GestureDetector(
                                onTap: () =>
                                    setSheetState(() => speedUnit = unit),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppConstants.surfacePrimary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                    border: selected
                                        ? Border.all(
                                            color: AppConstants.hairlineBorder,
                                          )
                                        : null,
                                  ),
                                  child: Text(
                                    unit,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected
                                          ? AppConstants.brandNavy
                                          : AppConstants.textSecondary,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Harga Bulanan
                    const Text(
                      'Harga Berlangganan / Bulan (Rp)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      style: AppStyle.tabularNumber,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: 250000',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Deskripsi Singkat
                    const Text(
                      'Keterangan Tambahan (Opsional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText:
                            'Contoh: Ideal untuk 5-8 perangkat, gratis instalasi',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Poin Keunggulan dengan Tanda Centang Otomatis
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Keunggulan Paket (Centang Otomatis)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                          ),
                          onPressed: () {
                            setSheetState(() {
                              featureCtrls.add(TextEditingController());
                            });
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text(
                            'Tambah Poin',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ...List.generate(featureCtrls.length, (index) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              color: AppConstants.statusSuccess,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: featureCtrls[index],
                                style: const TextStyle(fontSize: 13),
                                decoration: const InputDecoration(
                                  hintText: 'Contoh: Kuota Unlimited tanpa FUP',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            if (featureCtrls.length > 1)
                              IconButton(
                                tooltip: 'Hapus poin',
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppConstants.textTertiary,
                                ),
                                onPressed: () {
                                  setSheetState(() {
                                    featureCtrls[index].dispose();
                                    featureCtrls.removeAt(index);
                                  });
                                },
                              ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 10),

                    // Switch Status Populer (On/Off)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: AppStyle.groupedWell(),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tandai sebagai Paket Populer',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppConstants.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Aktifkan untuk menandai paket populer di website',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppConstants.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: isPopular,
                            activeTrackColor: AppConstants.brandNavy,
                            onChanged: (val) =>
                                setSheetState(() => isPopular = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Switch Status Aktif
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: AppStyle.groupedWell(),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tampilkan di Formulir Pendaftaran',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppConstants.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Nonaktifkan jika paket sementara tidak ditawarkan',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppConstants.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: isActive,
                            activeTrackColor: AppConstants.brandNavy,
                            onChanged: (val) =>
                                setSheetState(() => isActive = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Tombol Simpan
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final name = nameCtrl.text.trim();
                                final rawSpeed = double.tryParse(
                                      speedCtrl.text.trim().replaceAll(',', '.'),
                                    ) ??
                                    0;
                                final price = double.tryParse(
                                      priceCtrl.text
                                          .trim()
                                          .replaceAll(RegExp(r'[^0-9]'), ''),
                                    ) ??
                                    0;

                                if (name.isEmpty ||
                                    rawSpeed <= 0 ||
                                    price <= 0) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppConstants.brandRed,
                                      content: Text(
                                        'Nama paket, kecepatan, dan harga wajib diisi dengan benar.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                final int speedMbps = speedUnit == 'Gbps'
                                    ? (rawSpeed * 1000).round()
                                    : rawSpeed.round();

                                final List<String> features = featureCtrls
                                    .map((c) => c.text.trim())
                                    .where((f) => f.isNotEmpty)
                                    .toList();

                                setSheetState(() => isSubmitting = true);

                                final bool ok;
                                if (isEdit) {
                                  ok = await _repository.updatePackage(
                                    id: existing.id,
                                    name: name,
                                    speedMbps: speedMbps,
                                    price: price,
                                    description: descCtrl.text.trim(),
                                    features: features,
                                    isActive: isActive,
                                    isPopular: isPopular,
                                  );
                                } else {
                                  ok = await _repository.addPackage(
                                    name: name,
                                    speedMbps: speedMbps,
                                    price: price,
                                    description: descCtrl.text.trim(),
                                    features: features,
                                    isActive: isActive,
                                    isPopular: isPopular,
                                  );
                                }

                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: ok
                                        ? AppConstants.statusSuccess
                                        : AppConstants.brandRed,
                                    content: Text(
                                      ok
                                          ? (isEdit
                                              ? 'Paket $name berhasil diperbarui.'
                                              : 'Paket $name berhasil ditambahkan.')
                                          : 'Gagal menyimpan paket ke server.',
                                    ),
                                  ),
                                );
                              },
                        child: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(isEdit ? 'Simpan Perubahan' : 'Tambah Paket'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      nameCtrl.dispose();
      speedCtrl.dispose();
      priceCtrl.dispose();
      descCtrl.dispose();
      for (final ctrl in featureCtrls) {
        ctrl.dispose();
      }
    });
  }

  void _confirmDeletePackage(PackageModel pkg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Paket Layanan?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'Paket "${pkg.name}" akan dihapus dari daftar layanan.',
          style: const TextStyle(
            fontSize: 13,
            color: AppConstants.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppConstants.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.brandRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 40),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await _repository.deletePackage(pkg.id);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor:
                      ok ? AppConstants.textPrimary : AppConstants.brandRed,
                  content: Text(
                    ok
                        ? 'Paket ${pkg.name} berhasil dihapus.'
                        : 'Gagal menghapus paket.',
                  ),
                ),
              );
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, _) {
        final packages = _repository.packages;

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            title: const Text('Kelola Paket Internet'),
            actions: [
              IconButton(
                tooltip: 'Muat Ulang',
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () => _repository.fetchPackages(),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppConstants.brandNavy,
            foregroundColor: Colors.white,
            elevation: 0,
            onPressed: () => _openPackageFormSheet(),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Paket Baru',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          body: packages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppConstants.surfacePrimary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppConstants.hairlineBorder,
                            ),
                          ),
                          child: const Icon(
                            Icons.wifi_tethering_off_rounded,
                            size: 26,
                            color: AppConstants.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Belum Ada Paket Tersedia',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Tambahkan paket layanan internet agar muncul di formulir pendaftaran pelanggan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppConstants.brandNavy,
                  onRefresh: () => _repository.fetchPackages(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: packages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final pkg = packages[index];
                      return Container(
                        decoration: AppStyle.card(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pkg.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.25,
                                          color: AppConstants.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppConstants.brandNavySoft,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              _formatSpeedDisplay(
                                                pkg.speedMbps,
                                              ),
                                              style: AppStyle.tabularNumber
                                                  .copyWith(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppConstants.brandNavy,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${_formatRupiah(pkg.price)} / bulan',
                                            style:
                                                AppStyle.tabularNumber.copyWith(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppConstants.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (pkg.isPopular) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppConstants.brandNavySoft,
                                          borderRadius: BorderRadius.circular(
                                            AppStyle.radiusPill,
                                          ),
                                        ),
                                        child: const Text(
                                          'Populer',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppConstants.brandNavy,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pkg.isActive
                                            ? AppConstants.statusSuccessBg
                                            : AppConstants.statusWaitingBg,
                                        borderRadius: BorderRadius.circular(
                                          AppStyle.radiusPill,
                                        ),
                                      ),
                                      child: Text(
                                        pkg.isActive ? 'Aktif' : 'Nonaktif',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: pkg.isActive
                                              ? AppConstants.statusSuccess
                                              : AppConstants.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (pkg.description.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                pkg.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            const Divider(height: 1),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 38,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _openPackageFormSheet(existing: pkg),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Edit Paket'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: AppConstants.surfaceSecondary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppStyle.radiusControl,
                                    ),
                                    side: const BorderSide(
                                      color: AppConstants.hairlineBorder,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppStyle.radiusControl,
                                    ),
                                    onTap: () => _confirmDeletePackage(pkg),
                                    child: const SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: AppConstants.brandRed,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}