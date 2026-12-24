import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/notification_parser.dart';

/// Grup "contoh dari gambar" dan teks BCA (D-12) disalin dari notifikasi yang
/// nyata; teks lain adalah perkiraan.
void main() {
  ParsedNotification? parse(String text, {List<NotificationRule>? rules}) =>
      parseNotification(text, rules: rules ?? const []);

  void expectParsed(String text, double amount, String type, String? merchant) {
    final p = parse(text);
    expect(p, isNotNull, reason: text);
    expect(p!.amount, amount, reason: text);
    expect(p.type, type, reason: text);
    expect(p.merchant, merchant, reason: text);
  }

  group('uang keluar', () {
    test('contoh asli myBCA', () {
      expectParsed('You spent IDR 45,800.00 at Transportation.', 45800, 'out',
          'Transportation');
    });
    test('contoh asli BCA mobile: kategori bukan nama tempat', () {
      expectParsed(
          'Financial Diary: Pengeluaran sebesar IDR 45,800.00 di kategori '
              'Transportasi.',
          45800,
          'out',
          null);
    });
    test('QRIS dengan tempat', () {
      expectParsed('Pembayaran QRIS Rp45.000 ke WARUNG BU SRI berhasil', 45000,
          'out', 'WARUNG BU SRI');
    });
    test('judul dan isi terpisah', () {
      expectParsed('Pembayaran berhasil\nRp 25.000 ke GoFood pakai GoPay',
          25000, 'out', 'GoFood');
    });
    test('transfer ke orang lain', () {
      expectParsed(
          'Transfer berhasil\nTransfer Rp1.250.000,00 ke BUDI SANTOSO berhasil.',
          1250000,
          'out',
          'BUDI SANTOSO');
    });
    test('biaya admin dan saldo bukan nominal transaksi', () {
      expectParsed(
          'Biaya admin Rp2.500. Pembayaran Rp100.000 di Indomaret berhasil. '
              'Sisa saldo Rp900.000',
          100000,
          'out',
          'Indomaret');
    });
  });

  group('uang masuk', () {
    test('menerima dari', () {
      expectParsed('Kamu menerima Rp50.000 dari Ani', 50000, 'in', 'Ani');
    });
    test('dana masuk', () {
      expectParsed('Dana masuk Rp1.500.000 dari BUDI', 1500000, 'in', 'BUDI');
    });
    test('transfer dari orang ke rekening sendiri', () {
      expectParsed('Transfer dari BUDI ke rekening Anda Rp75.000 berhasil',
          75000, 'in', 'BUDI');
    });
    test('refund', () {
      expectParsed('Pengembalian dana Rp30.000 dari Tokopedia berhasil', 30000,
          'in', 'Tokopedia');
    });
  });

  group('contoh dari gambar (Dwiky, 24 Des 2026)', () {
    const livinTitle = 'Ini Dia Transaksi Terbaru Anda';
    const livinEnd = "Login ke Livin' by Mandiri untuk cek Mutasi Transaksi.";

    test("Livin' masuk dan keluar", () {
      for (final (verb, type) in [
        ('masuk ke', 'in'),
        ('didebit dari', 'out'),
      ]) {
        final text =
            '$livinTitle\nDana Rp 1.000,00 $verb rek. ****3625. $livinEnd';
        expectParsed(text, 1000, type, null);
        expect(parse(text)!.last4, '3625');
      }
    });
    test('myBCA masuk, nama disamarkan bank', () {
      expectParsed(
          'Catatan Finansial\nPemasukan sebesar IDR 100,000.00 dari '
              'A****** P****.',
          100000,
          'in',
          'A****** P****');
    });
    test('BCA mobile BI-Fast', () {
      expectParsed(
          'BCA mobile\nDana masuk melalui layanan BI-Fast sebesar '
              'Rp 22,000,000.00',
          22000000,
          'in',
          null);
    });
    test('GoPay menerima', () {
      expectParsed('GoPay\nAnda telah menerima GoPay sebanyak Rp5.000.', 5000,
          'in', null);
    });
    test('GoPay isi saldo: nominal isi, bukan saldo akhir', () {
      expectParsed(
          'GO-PAY\nKamu berhasil isi saldo GO-PAY sebesar Rp366.600. '
              'Saldomu sekarang: Rp779.961.',
          366600,
          'transfer',
          null);
      expectParsed('Saldomu sekarang Rp779.961. Isi saldo Rp366.600 berhasil',
          366600, 'transfer', null);
    });
    test('promo GoFood', () {
      expect(
          parse('Diskon Rp 5.000 di Kedai Boboko\nNikmati potongan harga '
              'senilai Rp 5.000 untuk pembelian di Kedai Boboko Penyet'),
          isNull);
    });
  });

  test('isi saldo dan antar-rekening sendiri = transfer', () {
    expect(parse('Top up GoPay Rp100.000 berhasil')!.type, 'transfer');
    expect(parse('Transfer antar rekening sendiri Rp100.000 berhasil')!.type,
        'transfer');
  });

  test('nomor rekening tidak ikut menjadi nama', () {
    expect(
        parse('Transfer Rp50.000 ke rekening BCA 1234567890 a.n. BUDI '
                'SANTOSO berhasil')!
            .merchant,
        'BUDI SANTOSO');
    expect(parse('Transfer Rp50.000 ke 1234567890 berhasil')!.merchant, isNull);
  });

  group('bukan transaksi', () {
    for (final text in [
      'Kode OTP 123456 untuk transaksi Rp50.000. Jangan berikan ke siapa pun',
      'Cashback hingga Rp50.000 buat kamu! Yuk bayar pakai GoPay',
      'Diskon Rp20.000 di Kopi Kenangan',
      'Bayar cuma Rp1 di merchant pilihan, klaim voucher sekarang',
      'Pembayaran Rp45.000 ke WARUNG gagal',
      'Transfer Rp45.000 tidak berhasil',
      'Tagihan listrik Rp200.000 jatuh tempo besok',
      'Budi minta Rp50.000',
      'Login baru di perangkat lain',
      'Hadiah Rp10 juta menanti',
      'Pembayaran Rp0 berhasil',
      '',
    ]) {
      test(text.isEmpty ? '(kosong)' : text, () => expect(parse(text), isNull));
    }
  });

  group('aturan dari config_parser', () {
    const rule = NotificationRule(
      pattern: r'^Debet (?<amt>[\d.,]+) (?<toko>.+?) x(?<akun>\d{4})$',
      fieldMap: {
        'amount': 'amt',
        'merchant': 'toko',
        'account_last4': 'akun',
        'direction_fixed': 'out',
        'amount_format': {'thousands': '.', 'decimal': ','},
      },
    );

    test('dipakai lebih dulu', () {
      final p = parse('Debet 45.800,00 Toko Maju x1234', rules: [rule])!;
      expect(p.amount, 45800);
      expect(p.merchant, 'Toko Maju');
      expect(p.last4, '1234');
      expect(p.type, 'out');
    });

    test('arah dari kata kunci, prioritas transfer lalu in lalu out', () {
      const r = NotificationRule(
        pattern: r'IDR (?<amount>[\d.,]+)',
        fieldMap: {
          'amount': 'amount',
          'direction_rules': {
            'transfer': ['transfer'],
            'in': ['received'],
            'out': ['spent'],
          },
          'amount_format': {'thousands': ',', 'decimal': '.'},
        },
      );
      expect(parse('Received IDR 1,234', rules: [r])!.type, 'in');
      expect(
          parse('Transfer received IDR 1,234', rules: [r])!.type, 'transfer');
    });

    test('grup nomor (pola tanpa nama) dibaca', () {
      const r = NotificationRule(
        pattern: r'Debet ([\d.]+)',
        fieldMap: {'amount': '1', 'direction_fixed': 'out'},
      );
      expect(parse('Debet 12.000', rules: [r])!.amount, 12000);
    });

    test('pola rusak atau tidak cocok → aturan bawaan', () {
      const broken = NotificationRule(pattern: '(', fieldMap: {'amount': 'a'});
      const wrongGroup = NotificationRule(
          pattern: 'Pembayaran',
          fieldMap: {'amount': 'tidakada', 'direction_fixed': 'out'});
      expect(
          parse('Pembayaran Rp45.000 ke WARUNG berhasil',
                  rules: [broken, wrongGroup, rule])!
              .amount,
          45000);
    });
  });

  test('parseAmount tanpa konfigurasi', () {
    expect(parseAmount('45,800.00'), 45800);
    expect(parseAmount('45.800,00'), 45800);
    expect(parseAmount('1.234.567'), 1234567);
    expect(parseAmount('1,234'), 1234);
    expect(parseAmount('12,50'), 12.5);
    expect(parseAmount('abc'), isNull);
  });
}
