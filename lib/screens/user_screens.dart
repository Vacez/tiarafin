import 'dart:io';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tiara_fin/models.dart';
import 'package:tiara_fin/screens/auth_screens.dart';
import 'package:tiara_fin/services.dart';

// --- MAIN WRAPPER ---
class UserMainScreen extends StatefulWidget {
  const UserMainScreen({super.key});
  @override
  State<UserMainScreen> createState() => _UserMainScreenState();
}

class _UserMainScreenState extends State<UserMainScreen> {
  int _selectedIndex = 0;
  final List<Widget> _screens = [
    const UserHomeScreen(),
    const UserTransaksiScreen(),
    const UserProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (idx) => setState(() => _selectedIndex = idx),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.payment), label: 'Bayar'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// --- USER HOME (CHART & NOTIF) ---
class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  final FirestoreService _fs = FirestoreService();
  final AuthService _auth = AuthService();
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _checkNotification();
  }

  void _checkNotification() async {
    _currentUser = await _auth.getCurrentUser();
    setState(() {});

    // Cek Tanggal 11
    final now = DateTime.now();
    if (now.day > 11) {
      // Cek apakah sudah bayar bulan ini (Logic sederhana: cek transaksi bulan ini)
      // Di real app bisa lebih kompleks, ini simulasi notifikasi
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "🔔 Hai! Udah lewat tanggal 11 nih, cek tagihan iuran yuk!",
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Halo, ${_currentUser?.nama ?? 'User'}! 👋")),
      body: StreamBuilder<List<TransaksiModel>>(
        stream: _fs.getTransaksiList(), // Ambil semua buat grafik global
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

          // Cek pengeluaran terbaru
          final lastExpense = list.firstWhere(
            (e) => e.tipe == 'pengeluaran',
            orElse: () => TransaksiModel(
              id: '',
              userId: '',
              userName: '',
              uang: 0,
              tipe: '',
              timestamp: DateTime.now(),
              deskripsi: '',
              status: '',
            ),
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Notifikasi Pengeluaran
                if (lastExpense.id.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.red),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Pengeluaran Terbaru: ${lastExpense.deskripsi} (${Utils.formatCurrency(lastExpense.uang)})",
                          ),
                        ),
                      ],
                    ),
                  ),

                const Text(
                  "Statistik Keuangan (Global)",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          value: totalMasuk,
                          title: "Masuk",
                          color: Colors.green,
                          radius: 50,
                        ),
                        PieChartSectionData(
                          value: totalKeluar,
                          title: "Keluar",
                          color: Colors.red,
                          radius: 50,
                        ),
                      ],
                      centerSpaceRadius: 40,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statCard("Pemasukan", totalMasuk, Colors.green),
                    _statCard("Pengeluaran", totalKeluar, Colors.red),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _statCard(String title, double value, Color color) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
        Text(
          Utils.formatCurrency(value.toInt()),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

// --- USER TRANSAKSI (BAYAR IURAN) ---
class UserTransaksiScreen extends StatefulWidget {
  const UserTransaksiScreen({super.key});

  @override
  State<UserTransaksiScreen> createState() => _UserTransaksiScreenState();
}

class _UserTransaksiScreenState extends State<UserTransaksiScreen> {
  final FirestoreService _fs = FirestoreService();
  final SupabaseService _ss = SupabaseService();
  final AuthService _auth = AuthService();
  UserModel? _user;

  @override
  void initState() {
    super.initState();
    _auth.getCurrentUser().then((u) => setState(() => _user = u));
  }

  void _bayarIuran(IuranModel iuran) async {
    if (_user == null) return;

    // Pick Image
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image == null) return;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Mengupload bukti... Tunggu ya!")),
    );

    // Upload ke Supabase
    String? url = await _ss.uploadImage(File(image.path));

    if (url != null) {
      // Save ke Firestore
      await _fs.bayarIuran(_user!, iuran, url);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Berhasil kirim bukti! Tunggu admin verifikasi ya."),
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Gagal upload gambar. Coba lagi.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Bayar Iuran")),
      body: StreamBuilder<List<IuranModel>>(
        stream: _fs.getIuranList(),
        builder: (context, snapIuran) {
          if (!snapIuran.hasData)
            return const Center(child: CircularProgressIndicator());
          final iurans = snapIuran.data!;

          return StreamBuilder<List<TransaksiModel>>(
            stream: _fs.getUserTransaksi(_user?.id ?? 'none'),
            builder: (context, snapTrans) {
              final myTrans = snapTrans.data ?? [];

              return ListView.builder(
                itemCount: iurans.length,
                itemBuilder: (ctx, i) {
                  final item = iurans[i];
                  // Cek apakah iuran ini SUDAH dibayar dan sukses/menunggu
                  // Logic sederhana: kalo ada transaksi dengan iuran_id ini
                  final paidTrans = myTrans
                      .where(
                        (t) =>
                            t.iuranId == item.id &&
                            (t.status == 'menunggu' || t.status == 'sukses'),
                      )
                      .toList();
                  bool isPaid = paidTrans.isNotEmpty;
                  String statusText = isPaid
                      ? paidTrans.first.status.toUpperCase()
                      : "BELUM BAYAR";

                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ListTile(
                      title: Text(item.nama),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${Utils.formatCurrency(item.harga)} - ${item.deskripsi}",
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isPaid
                                  ? (statusText == 'SUKSES'
                                        ? Colors.green
                                        : Colors.orange)
                                  : Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                color: isPaid ? Colors.white : Colors.black,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: isPaid
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : ElevatedButton(
                              onPressed: () => _bayarIuran(item),
                              child: const Text("Bayar"),
                            ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// --- USER PROFILE ---
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});
  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final AuthService _auth = AuthService();
  final FirestoreService _fs = FirestoreService();
  final _namaCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  UserModel? _user;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  void _loadUser() async {
    final u = await _auth.getCurrentUser();
    if (u != null) {
      setState(() {
        _user = u;
        _namaCtrl.text = u.nama;
        _emailCtrl.text = u.email;
        _passCtrl.text = u.password;
      });
    }
  }

  void _save() async {
    if (_user == null) return;
    await _fs.updateUserProfile(
      _user!.id,
      _namaCtrl.text,
      _emailCtrl.text,
      _passCtrl.text,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Profile Updated!")));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Profile Saya")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 40)),
          const SizedBox(height: 20),
          TextField(
            controller: _namaCtrl,
            decoration: const InputDecoration(labelText: "Nama"),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _emailCtrl,
            decoration: const InputDecoration(labelText: "Email"),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _passCtrl,
            decoration: const InputDecoration(labelText: "Password"),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _save,
            child: const Text("Simpan Perubahan"),
          ),
          const Divider(height: 40),
          TextButton.icon(
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text("Logout", style: TextStyle(color: Colors.red)),
            onPressed: () async {
              await _auth.logout();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
    );
  }
}
