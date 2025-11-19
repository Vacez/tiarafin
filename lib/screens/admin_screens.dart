import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:tiara_fin/models.dart';
import 'package:tiara_fin/screens/auth_screens.dart';
import 'package:tiara_fin/screens/user_screens.dart';
import 'package:tiara_fin/services.dart';

// --- ADMIN MAIN ---
class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});
  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  int _idx = 0;
  final List<Widget> _screens = [
    const AdminDashboardScreen(),
    const AdminTransaksiScreen(),
    const AdminUserScreen(),
    const AdminProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_idx],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _idx,
        onTap: (i) => setState(() => _idx = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.pie_chart), label: 'Stats'),
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt),
            label: 'Transaksi',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Users'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// --- ADMIN DASHBOARD (STATS & ADD EXPENSE) ---
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final FirestoreService fs = FirestoreService();

    return Scaffold(
      appBar: AppBar(title: const Text("Admin Dashboard")),
      body: StreamBuilder<List<TransaksiModel>>(
        stream: fs.getTransaksiList(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final list = snapshot.data!;

          double totalMasuk = list
              .where((e) => e.tipe == 'pemasukan')
              .fold(0, (p, e) => p + e.uang);
          double totalKeluar = list
              .where((e) => e.tipe == 'pengeluaran')
              .fold(0, (p, e) => p + e.uang);

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                const Text(
                  "Ringkasan Keuangan",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          value: totalMasuk,
                          color: Colors.green,
                          title: "Masuk",
                          radius: 60,
                        ),
                        PieChartSectionData(
                          value: totalKeluar,
                          color: Colors.red,
                          title: "Keluar",
                          radius: 60,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      "In: ${Utils.formatCurrency(totalMasuk.toInt())}",
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "Out: ${Utils.formatCurrency(totalKeluar.toInt())}",
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                ElevatedButton.icon(
                  icon: const Icon(Icons.dataset),
                  label: const Text("Generate Iuran Default"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final fs = FirestoreService();
                    await fs.seedDefaultIuran();

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Berhasil generate iuran default!"),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 30),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text("Tambah Pengeluaran Baru"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _showAddExpenseDialog(context),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_circle),
                  label: const Text("Buat Jenis Iuran Baru"),
                  onPressed: () => _showAddIuranDialog(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAddExpenseDialog(BuildContext context) {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final FirestoreService fs = FirestoreService();
    final AuthService auth = AuthService();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Catat Pengeluaran"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: "Alasan Pengeluaran",
              ),
            ),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Jumlah Uang"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
          ElevatedButton(
            onPressed: () async {
              final user = await auth.getCurrentUser();
              if (user != null && amountCtrl.text.isNotEmpty) {
                await fs.tambahPengeluaranAdmin(
                  user.id,
                  user.nama,
                  int.parse(amountCtrl.text),
                  descCtrl.text,
                );
                Navigator.pop(ctx);
              }
            },
            child: const Text("Simpan"),
          ),
        ],
      ),
    );
  }

  void _showAddIuranDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final FirestoreService fs = FirestoreService();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Tambah Jenis Iuran"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: "Nama Iuran (cth: Kas Januari)",
              ),
            ),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Harga"),
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: "Deskripsi"),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              if (priceCtrl.text.isNotEmpty) {
                await fs.tambahIuran(
                  nameCtrl.text,
                  int.parse(priceCtrl.text),
                  descCtrl.text,
                );
                Navigator.pop(ctx);
              }
            },
            child: const Text("Buat"),
          ),
        ],
      ),
    );
  }
}

// --- ADMIN TRANSAKSI (VERIFIKASI) ---
class AdminTransaksiScreen extends StatelessWidget {
  const AdminTransaksiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final FirestoreService fs = FirestoreService();

    return Scaffold(
      appBar: AppBar(title: const Text("Kelola Transaksi")),
      body: StreamBuilder<List<TransaksiModel>>(
        stream: fs.getTransaksiList(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final list = snapshot.data!;

          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, index) {
              final item = list[index];
              Color statusColor = Colors.grey;
              if (item.status == 'sukses') statusColor = Colors.green;
              if (item.status == 'gagal') statusColor = Colors.red;
              if (item.status == 'menunggu') statusColor = Colors.orange;

              return Card(
                child: ListTile(
                  leading: Icon(
                    item.tipe == 'pemasukan'
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    color: item.tipe == 'pemasukan' ? Colors.green : Colors.red,
                  ),
                  title: Text("${item.userName} - ${item.tipe.toUpperCase()}"),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${Utils.formatCurrency(item.uang)} | ${item.deskripsi}",
                      ),
                      Text(
                        "Status: ${item.status}",
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  onTap: () {
                    // Detail Transaksi
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DetailTransaksiScreen(transaksi: item),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class DetailTransaksiScreen extends StatelessWidget {
  final TransaksiModel transaksi;
  const DetailTransaksiScreen({super.key, required this.transaksi});

  @override
  Widget build(BuildContext context) {
    final FirestoreService fs = FirestoreService();

    return Scaffold(
      appBar: AppBar(title: const Text("Detail Transaksi")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              title: const Text("Nama"),
              subtitle: Text(transaksi.userName),
            ),
            ListTile(
              title: const Text("Jumlah"),
              subtitle: Text(Utils.formatCurrency(transaksi.uang)),
            ),
            ListTile(
              title: const Text("Deskripsi"),
              subtitle: Text(transaksi.deskripsi),
            ),
            const SizedBox(height: 20),
            if (transaksi.buktiGambar != null)
              Column(
                children: [
                  const Text("Bukti Pembayaran:"),
                  const SizedBox(height: 10),
                  Image.network(
                    transaksi.buktiGambar!,
                    height: 300,
                    errorBuilder: (c, e, s) => const Text("Gagal muat gambar"),
                  ),
                ],
              )
            else
              const Text("Tidak ada bukti gambar (Mungkin pengeluaran admin)"),

            const SizedBox(height: 30),
            if (transaksi.status == 'menunggu')
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    onPressed: () {
                      fs.updateStatusTransaksi(transaksi.id, 'gagal');
                      Navigator.pop(context);
                    },
                    child: const Text("Tolak"),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                    onPressed: () {
                      fs.updateStatusTransaksi(transaksi.id, 'sukses');
                      Navigator.pop(context);
                    },
                    child: const Text("Terima"),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// --- ADMIN USER LIST ---
class AdminUserScreen extends StatelessWidget {
  const AdminUserScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final FirestoreService fs = FirestoreService();
    return Scaffold(
      appBar: AppBar(title: const Text("Daftar User")),
      body: StreamBuilder<List<UserModel>>(
        stream: fs.getUsers(),
        builder: (ctx, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          return ListView.builder(
            itemCount: snap.data!.length,
            itemBuilder: (c, i) {
              final u = snap.data![i];
              return ListTile(
                leading: CircleAvatar(child: Text(u.nama[0])),
                title: Text(u.nama),
                subtitle: Text("${u.email} (${u.role})"),
                trailing: const Icon(Icons.edit),
                onTap: () {
                  // Bisa tambah fitur edit user disini jika mau
                },
              );
            },
          );
        },
      ),
    );
  }
}

// --- ADMIN PROFILE (reuse UserProfile but specialized if needed) ---
class AdminProfileScreen extends StatelessWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Reuse profile screen logic or custom
    return const UserProfileScreen(); // Reuse aja biar hemat code
  }
}
