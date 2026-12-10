import 'dart:convert';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/customer_model.dart';
import 'app_branding_service.dart';

/// Item baris pada tabel III. BERITA PEMASANGAN ALAT
class StabEquipmentItem {
  String name;
  String qty;
  String unit;
  String note;

  StabEquipmentItem({
    required this.name,
    required this.qty,
    required this.unit,
    required this.note,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'qty': qty,
        'unit': unit,
        'note': note,
      };

  factory StabEquipmentItem.fromMap(Map<String, dynamic> map) {
    return StabEquipmentItem(
      name: (map['name'] ?? '').toString(),
      qty: (map['qty'] ?? '').toString(),
      unit: (map['unit'] ?? '').toString(),
      note: (map['note'] ?? '').toString(),
    );
  }
}

/// Model data template STAB (tanpa perlu perubahan skema database)
class StabFormData {
  // I. DATA PELANGGAN
  String namaPelanggan;
  String nik;
  String alamatPelanggan;
  String handphone;
  String email;
  String pic;
  String odc;
  String odp;

  // II. LAYANAN
  /// Nilai checkbox standar sesuai template:
  /// 'Smart Home', 'Happy Home', 'Hemat 1', 'Hemat 2'
  String jenisLayanan;
  String layananLainnya;
  String tanggalAktifasi;
  String idPelanggan;
  String lokasiPenyambungan;

  // III. BERITA PEMASANGAN ALAT
  List<StabEquipmentItem> equipmentList;

  // PENGESAHAN
  String namaPerusahaanTtd;
  Uint8List? companySignatureBytes;
  Uint8List? customerSignatureBytes;

  // METADATA SINKRONISASI
  bool savedByAdmin;
  String? updatedBy;
  DateTime? updatedAt;

  StabFormData({
    required this.namaPelanggan,
    this.nik = '',
    required this.alamatPelanggan,
    required this.handphone,
    this.email = '',
    this.pic = '',
    this.odc = '',
    this.odp = '',
    this.jenisLayanan = '',
    this.layananLainnya = '',
    required this.tanggalAktifasi,
    required this.idPelanggan,
    required this.lokasiPenyambungan,
    required this.equipmentList,
    this.namaPerusahaanTtd = '',
    this.companySignatureBytes,
    this.customerSignatureBytes,
    this.savedByAdmin = false,
    this.updatedBy,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'namaPelanggan': namaPelanggan,
      'nik': nik,
      'alamatPelanggan': alamatPelanggan,
      'handphone': handphone,
      'email': email,
      'pic': pic,
      'odc': odc,
      'odp': odp,
      'jenisLayanan': jenisLayanan,
      'layananLainnya': layananLainnya,
      'tanggalAktifasi': tanggalAktifasi,
      'idPelanggan': idPelanggan,
      'lokasiPenyambungan': lokasiPenyambungan,
      'equipmentList': equipmentList.map((e) => e.toMap()).toList(),
      'namaPerusahaanTtd': namaPerusahaanTtd,
      'companySignatureBase64': companySignatureBytes != null &&
              companySignatureBytes!.isNotEmpty
          ? base64Encode(companySignatureBytes!)
          : null,
      'customerSignatureBase64': customerSignatureBytes != null &&
              customerSignatureBytes!.isNotEmpty
          ? base64Encode(customerSignatureBytes!)
          : null,
      'savedByAdmin': savedByAdmin,
      'updatedBy': updatedBy,
      'updatedAtIso': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  factory StabFormData.fromMap(Map<String, dynamic> map) {
    Uint8List? decodeSig(dynamic raw) {
      if (raw is String && raw.trim().isNotEmpty) {
        try {
          return base64Decode(raw.trim());
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    final rawEquip = map['equipmentList'];
    final equipList = <StabEquipmentItem>[];
    if (rawEquip is List) {
      for (final item in rawEquip) {
        if (item is Map) {
          equipList.add(
            StabEquipmentItem.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    DateTime? parsedDate;
    final iso = map['updatedAtIso'];
    if (iso is String && iso.isNotEmpty) {
      parsedDate = DateTime.tryParse(iso);
    }

    return StabFormData(
      namaPelanggan: (map['namaPelanggan'] ?? '').toString(),
      nik: (map['nik'] ?? '').toString(),
      alamatPelanggan: (map['alamatPelanggan'] ?? '').toString(),
      handphone: (map['handphone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      pic: (map['pic'] ?? '').toString(),
      odc: (map['odc'] ?? '').toString(),
      odp: (map['odp'] ?? '').toString(),
      jenisLayanan: (map['jenisLayanan'] ?? '').toString(),
      layananLainnya: (map['layananLainnya'] ?? '').toString(),
      tanggalAktifasi: (map['tanggalAktifasi'] ?? '').toString(),
      idPelanggan: (map['idPelanggan'] ?? '').toString(),
      lokasiPenyambungan: (map['lokasiPenyambungan'] ?? '').toString(),
      equipmentList: equipList,
      namaPerusahaanTtd: (map['namaPerusahaanTtd'] ?? '').toString(),
      companySignatureBytes: decodeSig(map['companySignatureBase64']),
      customerSignatureBytes: decodeSig(map['customerSignatureBase64']),
      savedByAdmin: map['savedByAdmin'] == true,
      updatedBy: map['updatedBy']?.toString(),
      updatedAt: parsedDate,
    );
  }

  static const List<String> standardServices = [
    'Smart Home',
    'Happy Home',
    'Hemat 1',
    'Hemat 2',
  ];

  /// Membuat data awal otomatis dari CustomerModel (field yang belum ada dibiarkan kosong)
  factory StabFormData.fromCustomer(CustomerModel customer) {
    final pkgLower = customer.selectedPackage.toLowerCase();
    String matchedService = '';
    String otherService = '';

    for (final svc in standardServices) {
      if (pkgLower.contains(svc.toLowerCase())) {
        matchedService = svc;
        break;
      }
    }
    if (matchedService.isEmpty && customer.selectedPackage.trim().isNotEmpty) {
      otherService = customer.selectedPackage.trim();
    }

    final odpCombined = () {
      final code = customer.nearestOdpCode.trim();
      final port = (customer.odpPortUsed ?? '').trim();
      if (code.isNotEmpty && port.isNotEmpty) {
        return '$code ($port)';
      }
      return code.isNotEmpty ? code : port;
    }();

    final activationDate = customer.completedAt ?? DateTime.now();

    final apName = (customer.modemSerialNumber != null &&
            customer.modemSerialNumber!.trim().isNotEmpty)
        ? 'Access Point (SN: ${customer.modemSerialNumber!.trim()})'
        : 'Access Point';

    return StabFormData(
      namaPelanggan: customer.fullName.trim(),
      nik: '',
      alamatPelanggan: customer.address.trim(),
      handphone: customer.phoneNumber.trim(),
      email: '',
      pic: (customer.assignedTechnician ?? '').trim(),
      odc: '',
      odp: odpCombined,
      jenisLayanan: matchedService,
      layananLainnya: otherService,
      tanggalAktifasi: _formatIndonesianDate(activationDate),
      idPelanggan: customer.registrationCode.trim(),
      lokasiPenyambungan: customer.address.trim(),
      equipmentList: [
        StabEquipmentItem(
          name: apName,
          qty: '1',
          unit: 'Unit',
          note: 'Status dipinjamkan',
        ),
        StabEquipmentItem(
          name: 'Drop Core',
          qty: '1',
          unit: 'Lot',
          note: 'Status dipinjamkan',
        ),
        StabEquipmentItem(name: '', qty: '', unit: '', note: ''),
        StabEquipmentItem(name: '', qty: '', unit: '', note: ''),
        StabEquipmentItem(name: '', qty: '', unit: '', note: ''),
      ],
      namaPerusahaanTtd: '',
    );
  }

  static String _formatIndonesianDate(DateTime date) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class StabPdfService {
  static const PdfColor _navyPrimary = PdfColor.fromInt(0xFF1F4E79);
  static const PdfColor _bannerBlue = PdfColor.fromInt(0xFF2B6097);
  static const PdfColor _bannerDarkBox = PdfColor.fromInt(0xFF1E4976);
  static const PdfColor _textDark = PdfColor.fromInt(0xFF1A1A1A);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF4A4A4A);
  static const PdfColor _borderDark = PdfColor.fromInt(0xFF222222);

static Future<Uint8List> generatePdf(StabFormData data) async {
    final branding = AppBrandingService();
    final doc = pw.Document(
      title: 'STAB - ${data.namaPelanggan}',
      author: branding.appName,
    );

    pw.MemoryImage? logoImage;
    try {
      final bytes = await branding.getLogoBytesForPdf();
      if (bytes != null && bytes.isNotEmpty) {
        logoImage = pw.MemoryImage(bytes);
      }
    } catch (_) {
      logoImage = null;
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(30, 22, 30, 20),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildHeader(logoImage),
              pw.SizedBox(height: 6),
              pw.Container(height: 1.5, color: _navyPrimary),
              pw.SizedBox(height: 8),

              // I. DATA PELANGGAN
              _buildSectionTitle('I.', 'DATA PELANGGAN'),
              pw.SizedBox(height: 3),
              _buildFieldRow('Nama Pelanggan', data.namaPelanggan),
              _buildFieldRow('NIK', data.nik),
              _buildFieldRow('Alamat Pelanggan', data.alamatPelanggan),
              _buildFieldRow('Handphone', data.handphone),
              _buildFieldRow('Email', data.email),
              _buildFieldRow('PIC', data.pic),
              _buildFieldRow('ODC', data.odc),
              _buildFieldRow('ODP', data.odp),

              pw.SizedBox(height: 6),

              // II. LAYANAN
              _buildSectionTitle('II.', 'LAYANAN'),
              pw.SizedBox(height: 3),
              _buildServiceCheckboxRow(data),
              _buildFieldRow('Tanggal Aktifasi', data.tanggalAktifasi),
              _buildFieldRow('ID Pelanggan', data.idPelanggan),
              _buildFieldRow('Lokasi Penyambungan', data.lokasiPenyambungan),

              pw.SizedBox(height: 6),

              // III. BERITA PEMASANGAN ALAT
              _buildSectionTitle('III.', 'BERITA PEMASANGAN ALAT'),
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 24, top: 2, bottom: 4),
                child: pw.Text(
                  'Telah mengetahui dan menyetujui untuk pemasangan alat sebagai berikut:',
                  style: const pw.TextStyle(fontSize: 8.5, color: _textDark),
                ),
              ),
              _buildEquipmentTable(data.equipmentList, logoImage),

              pw.SizedBox(height: 8),

              // PERNYATAAN
              _buildStatementSection(),

              pw.SizedBox(height: 8),

              // PENGESAHAN
              _buildSignatureSection(data),

              pw.Spacer(),

              // FOOTER: Prosedur Penanganan Gangguan
              _buildFooterProcedure(),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader(pw.MemoryImage? logoImage) {
    final branding = AppBrandingService();
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        // Kiri: Logo Aplikasi
        pw.Expanded(
          flex: 3,
          child: logoImage != null
              ? pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Image(logoImage, height: 38, fit: pw.BoxFit.contain),
                )
              : pw.Text(
                  branding.appName,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: _navyPrimary,
                  ),
                ),
        ),

        // Tengah: Judul Surat dalam Kotak
        pw.Expanded(
          flex: 4,
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderDark, width: 1.0),
            ),
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'SURAT TANDA AKTIVASI',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  'BERLANGGANAN',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Kanan: Info Perusahaan
        pw.Expanded(
          flex: 3,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                branding.appName.toUpperCase(),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _navyPrimary,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'sales@mmd.net.id',
                style: const pw.TextStyle(fontSize: 6.8, color: _textMuted),
              ),
              pw.Text(
                '+62 254 3200 000 / +62 817 707 88',
                style: const pw.TextStyle(fontSize: 6.8, color: _textMuted),
              ),
              pw.Text(
                'www.mmd.co.id',
                style: const pw.TextStyle(fontSize: 6.8, color: _textMuted),
              ),
              if (branding.officeAddress.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 1.5),
                  child: pw.Text(
                    branding.officeAddress,
                    textAlign: pw.TextAlign.right,
                    maxLines: 2,
                    style: const pw.TextStyle(fontSize: 6.0, color: _textMuted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSectionTitle(String roman, String title) {
    return pw.Row(
      children: [
        pw.SizedBox(
          width: 24,
          child: pw.Text(
            roman,
            style: pw.TextStyle(
              fontSize: 8.8,
              fontWeight: pw.FontWeight.bold,
              color: _textDark,
            ),
          ),
        ),
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 8.8,
            fontWeight: pw.FontWeight.bold,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildFieldRow(String label, String value) {
    final trimmed = value.trim();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 24, bottom: 3.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 118,
            child: pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8.5, color: _textDark),
            ),
          ),
          pw.SizedBox(
            width: 10,
            child: pw.Text(
              ':',
              style: const pw.TextStyle(fontSize: 8.5, color: _textDark),
            ),
          ),
          pw.Expanded(
            child: trimmed.isEmpty
                ? pw.Container(
                    height: 10,
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(
                          color: PdfColors.grey700,
                          width: 0.6,
                          style: pw.BorderStyle.dotted,
                        ),
                      ),
                    ),
                  )
                : pw.Text(
                    trimmed,
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildServiceCheckboxRow(StabFormData data) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 24, bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: 118,
            child: pw.Text(
              'Jenis Layanan',
              style: const pw.TextStyle(fontSize: 8.5, color: _textDark),
            ),
          ),
          pw.SizedBox(
            width: 10,
            child: pw.Text(
              ':',
              style: const pw.TextStyle(fontSize: 8.5, color: _textDark),
            ),
          ),
          pw.Expanded(
            child: pw.Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: pw.WrapCrossAlignment.center,
              children: [
                ...StabFormData.standardServices.map((svc) {
                  final checked = data.jenisLayanan.trim().toLowerCase() ==
                      svc.toLowerCase();
                  return _buildCheckboxItem(svc, checked);
                }),
                if (data.layananLainnya.trim().isNotEmpty)
                  _buildCheckboxItem(data.layananLainnya.trim(), true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCheckboxItem(String label, bool checked) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 9.5,
          height: 9.5,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _borderDark, width: 0.8),
          ),
          child: checked
              ? pw.Text(
                  'v',
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                )
              : pw.SizedBox(),
        ),
        pw.SizedBox(width: 4),
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 8.2,
            fontWeight: checked ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildEquipmentTable(
    List<StabEquipmentItem> items,
    pw.MemoryImage? logoImage,
  ) {
    final rows = items
        .where(
          (item) =>
              item.name.trim().isNotEmpty ||
              item.qty.trim().isNotEmpty ||
              item.unit.trim().isNotEmpty ||
              item.note.trim().isNotEmpty,
        )
        .toList();
    while (rows.length < 5) {
      rows.add(StabEquipmentItem(name: '', qty: '', unit: '', note: ''));
    }

    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 24),
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          if (logoImage != null)
            pw.Opacity(
              opacity: 0.18,
              child: pw.Image(logoImage, height: 76, fit: pw.BoxFit.contain),
            ),
          pw.Table(
            border: pw.TableBorder.all(color: _borderDark, width: 0.7),
            columnWidths: const {
              0: pw.FixedColumnWidth(26),
              1: pw.FlexColumnWidth(3.4),
              2: pw.FixedColumnWidth(36),
              3: pw.FixedColumnWidth(48),
              4: pw.FlexColumnWidth(2.6),
            },
            children: [
              // Header
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF3F5F8),
                ),
                children: [
                  _tableHeaderCell('No'),
                  _tableHeaderCell('Nama Barang/Alat'),
                  _tableHeaderCell('Qty'),
                  _tableHeaderCell('Satuan'),
                  _tableHeaderCell('Ket'),
                ],
              ),
              // Data rows
              ...List.generate(rows.length, (i) {
                final item = rows[i];
                final hasContent = item.name.trim().isNotEmpty ||
                    item.qty.trim().isNotEmpty ||
                    item.unit.trim().isNotEmpty ||
                    item.note.trim().isNotEmpty;
                final noLabel = hasContent ? '${i + 1}' : '';
                return pw.TableRow(
                  children: [
                    _tableDataCell(noLabel, align: pw.TextAlign.center),
                    _tableDataCell(item.name.trim()),
                    _tableDataCell(item.qty.trim(), align: pw.TextAlign.center),
                    _tableDataCell(item.unit.trim(), align: pw.TextAlign.center),
                    _tableDataCell(item.note.trim(), align: pw.TextAlign.center),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _tableHeaderCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 8.2,
          fontWeight: pw.FontWeight.bold,
          color: _textDark,
        ),
      ),
    );
  }

  static pw.Widget _tableDataCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Container(
      height: 17,
      alignment: align == pw.TextAlign.center
          ? pw.Alignment.center
          : pw.Alignment.centerLeft,
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: pw.Text(
        text,
        textAlign: align,
        maxLines: 1,
        style: const pw.TextStyle(fontSize: 8.0, color: _textDark),
      ),
    );
  }

  static pw.Widget _buildStatementSection() {
    const terms = [
      'Penyelenggara Jasa layanan Internet, berkewajiban memberikan jasa layanan berupa koneksi internet sebagaimana yang tertera di atas.',
      'Penyelenggara Jasa Layanan Internet, berkewajiban menyediakan layanan bantuan teknis ditangani langsung oleh Technical Support melalui layanan telepon/SMS selama 24 jam penuh dan kunjungan jika diperlukan.',
      'Penyelenggara Jasa Layanan Internet, memberikan jaminan koneksi sebesar 98% dihitung 24 jam penuh dan dikalkulasi pada tiap bulannya.',
      'Pelanggan aktif bersedia untuk menjaga alat yang telah terpasang, yang bersifat dipinjamkan, bersedia untuk bekerjasama dan jika sudah menjadi pelanggan tidak aktif maka alat akan diambil oleh penyelenggara layanan internet.',
      'Surat Tanda Aktifasi Berlangganan bersifat Kontrak dan secara otomatis diperpanjang jika Klien Aktif tidak menyatakan Non-Aktif Secara Tertulis.',
      'Pelanggan tidak diperbolehkan mendistribusikan/menjual kembali layanan internet.',
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'PERNYATAAN',
          style: pw.TextStyle(
            fontSize: 8.8,
            fontWeight: pw.FontWeight.bold,
            decoration: pw.TextDecoration.underline,
            color: _textDark,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          'Telah selesai dipasang dan ditest dengan hasil baik serta dinyatakan siap digunakan/dioperasikan terhitung sejak tanggal penandatanganan Surat Tanda Aktifasi Berlangganan ini. Dan dinyatakan sebagai Klien Aktif.',
          textAlign: pw.TextAlign.justify,
          style: const pw.TextStyle(fontSize: 7.8, color: _textDark, lineSpacing: 1.2),
        ),
pw.SizedBox(height: 4),
        pw.Text(
          'Adapun sebagai Klien Aktif akan mendapatkan Hak dan Kewajiban dari ${AppBrandingService().appName} sebagai berikut :',
          style: const pw.TextStyle(fontSize: 7.8, color: _textDark),
        ),
        pw.SizedBox(height: 2),
        ...List.generate(terms.length, (index) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(left: 10, bottom: 1.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 13,
                  child: pw.Text(
                    '${index + 1}.',
                    style: const pw.TextStyle(fontSize: 7.6, color: _textDark),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    terms[index],
                    textAlign: pw.TextAlign.justify,
                    style: const pw.TextStyle(
                      fontSize: 7.6,
                      color: _textDark,
                      lineSpacing: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  static pw.Widget _buildSignatureSection(StabFormData data) {
    final companySignName = data.namaPerusahaanTtd.trim();
    final customerSignName = data.namaPelanggan.trim();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'PENGESAHAN',
          style: pw.TextStyle(
            fontSize: 8.8,
            fontWeight: pw.FontWeight.bold,
            decoration: pw.TextDecoration.underline,
            color: _textDark,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          'Demikian Surat Tanda Aktifasi Berlangganan ini dibuat dalam rangkap 2 (dua) asli yang sama bunyinya dan mempunyai kekuatan hukum yang sama setelah ditandatangani oleh para pihak.',
          textAlign: pw.TextAlign.justify,
          style: const pw.TextStyle(fontSize: 7.8, color: _textDark, lineSpacing: 1.2),
        ),
        pw.SizedBox(height: 12),
pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            _buildSignatureBox(
              title: AppBrandingService().appName,
              signerName: companySignName,
              signatureBytes: data.companySignatureBytes,
            ),
            _buildSignatureBox(
              title: 'Pelanggan',
              signerName: customerSignName,
              signatureBytes: data.customerSignatureBytes,
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildSignatureBox({
    required String title,
    required String signerName,
    Uint8List? signatureBytes,
  }) {
    final hasSignature = signatureBytes != null && signatureBytes.isNotEmpty;
    return pw.SizedBox(
      width: 170,
      child: pw.Column(
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _textDark,
            ),
          ),
          pw.Container(
            height: 46,
            alignment: pw.Alignment.center,
            padding: const pw.EdgeInsets.symmetric(vertical: 2),
            child: hasSignature
                ? pw.Image(
                    pw.MemoryImage(signatureBytes),
                    height: 42,
                    fit: pw.BoxFit.contain,
                  )
                : pw.SizedBox(),
          ),
          pw.Container(
            width: 145,
            decoration: signerName.isEmpty
                ? const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(
                        color: _borderDark,
                        width: 0.7,
                        style: pw.BorderStyle.dotted,
                      ),
                    ),
                  )
                : null,
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text(
              signerName.isEmpty ? ' ' : '( $signerName )',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 8.2,
                fontWeight: pw.FontWeight.bold,
                color: _textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooterProcedure() {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Center(
          child: pw.Text(
            'Prosedur Penanganan Gangguan',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              decoration: pw.TextDecoration.underline,
              color: _textDark,
            ),
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(
            color: _bannerBlue,
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // Step 1
              pw.Expanded(
                flex: 2,
                child: pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.amber200,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        'TICKET',
                        style: pw.TextStyle(
                          fontSize: 7.0,
                          fontWeight: pw.FontWeight.bold,
                          color: _navyPrimary,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Support Ticket',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 7.2,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ),

              _buildArrowSeparator(),

              // Step 2: Level III
              pw.Expanded(
                flex: 3,
                child: _buildEscalationStage(
                  level: 'Level III (± 60 Menit)',
                  role: 'Customer Support\nNOC',
                  detail: '(Network Operation Center)',
                ),
              ),

              _buildArrowSeparator(),

              // Step 3: Level II
              pw.Expanded(
                flex: 4,
                child: _buildEscalationStage(
                  level: 'Level II (± 120 Menit)',
                  role: 'Head of NOC',
                  detail:
                      'Email : Firman.Riyadhi@mmd.net.id\nHP/WA : +62 877-7400-2089\nTelp : (0254) 3200 000',
                ),
              ),

              _buildArrowSeparator(),

              // Step 4: Level I
              pw.Expanded(
                flex: 3,
                child: _buildEscalationStage(
                  level: 'Level I (± 180 Menit)',
                  role: 'Head Operation and\nMaintenance',
                  detail: 'Email : erik@mmd.net.id',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildArrowSeparator() {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4),
      child: pw.Text(
        '>>',
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.lightBlue100,
        ),
      ),
    );
  }

  static pw.Widget _buildEscalationStage({
    required String level,
    required String role,
    required String detail,
  }) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: pw.BoxDecoration(
            color: _bannerDarkBox,
            borderRadius: pw.BorderRadius.circular(2),
          ),
          child: pw.Text(
            level,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 6.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.amber200,
            ),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          role,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 7.0,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          detail,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(
            fontSize: 5.8,
            color: PdfColor.fromInt(0xFFE2ECF7),
            lineSpacing: 1.15,
          ),
        ),
      ],
    );
  }
}
