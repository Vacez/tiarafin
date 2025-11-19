import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiara_fin/models.dart';
import 'package:uuid/uuid.dart';

class Utils {
  static String formatCurrency(int amount) {
    return "Rp ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}";
  }
}

class SupabaseService {
  final SupabaseClient client = Supabase.instance.client;

  Future<String?> uploadImage(File file) async {
    try {
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${const Uuid().v4()}.jpg';

      await client.storage.from('tiara finance').upload(fileName, file);

      final String publicUrl = client.storage
          .from('tiara finance')
          .getPublicUrl(fileName);
      return publicUrl;
    } catch (e) {
      print("Supabase Error: $e");
      return null;
    }
  }
}

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> seedDefaultIuran() async {
    final seeds = [
      {
        'nama': 'Iuran Rutin Bulanan',
        'harga': 50000,
        'deskripsi': 'Iuran wajib bulanan warga.',
      },
      {
        'nama': 'Iuran Keamanan',
        'harga': 30000,
        'deskripsi': 'Untuk menjaga keamanan lingkungan.',
      },
      {
        'nama': 'Iuran Kesehatan',
        'harga': 20000,
        'deskripsi': 'Dana kesehatan darurat warga.',
      },
      {
        'nama': 'Iuran Kebersihan',
        'harga': 15000,
        'deskripsi': 'Untuk menjaga kebersihan lingkungan.',
      },
    ];

    final col = _db.collection('iuran');

    for (var s in seeds) {
      // Cek apakah sudah ada iuran dengan nama tersebut
      final check = await col.where('nama', isEqualTo: s['nama']).get();
      if (check.docs.isEmpty) {
        await col.add(s);
      }
    }
  }

  Stream<List<IuranModel>> getIuranList() {
    return _db.collection('iuran').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => IuranModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  Future<void> tambahIuran(String nama, int harga, String deskripsi) async {
    await _db.collection('iuran').add({
      'nama': nama,
      'harga': harga,
      'deskripsi': deskripsi,
    });
  }

  Stream<List<TransaksiModel>> getTransaksiList() {
    return _db
        .collection('transaksi')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => TransaksiModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Stream<List<TransaksiModel>> getUserTransaksi(String userId) {
    return _db
        .collection('transaksi')
        .where('user_id', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => TransaksiModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Future<void> bayarIuran(
    UserModel user,
    IuranModel iuran,
    String buktiUrl,
  ) async {
    await _db.collection('transaksi').add({
      'iuran_id': iuran.id,
      'user_id': user.id,
      'user_name': user.nama,
      'uang': iuran.harga,
      'tipe': 'pemasukan',
      'timestamp': Timestamp.now(),
      'deskripsi': 'Bayar: ${iuran.nama}',
      'bukti_gambar': buktiUrl,
      'status': 'menunggu',
    });
  }

  Future<void> tambahPengeluaranAdmin(
    String adminId,
    String adminName,
    int jumlah,
    String alasan,
  ) async {
    await _db.collection('transaksi').add({
      'iuran_id': null,
      'user_id': adminId,
      'user_name': adminName,
      'uang': jumlah,
      'tipe': 'pengeluaran',
      'timestamp': Timestamp.now(),
      'deskripsi': alasan,
      'bukti_gambar': null,
      'status': 'sukses',
    });
  }

  Future<void> updateStatusTransaksi(String transaksiId, String status) async {
    await _db.collection('transaksi').doc(transaksiId).update({
      'status': status,
    });
  }

  Stream<List<UserModel>> getUsers() {
    return _db.collection('users').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  Future<void> updateUserProfile(
    String uid,
    String nama,
    String email,
    String password,
  ) async {
    await _db.collection('users').doc(uid).update({
      'nama': nama,
      'email': email,
      'password': password,
    });
  }
}

class AuthService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<String?> register(String nama, String email, String password) async {
    try {
      final query = await _db
          .collection('users')
          .where('email', isEqualTo: email)
          .get();
      if (query.docs.isNotEmpty) return "Email sudah terdaftar";

      await _db.collection('users').add({
        'nama': nama,
        'email': email,
        'password': password,
        'role': 'user',
      });
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<UserModel?> login(String email, String password) async {
    try {
      final query = await _db
          .collection('users')
          .where('email', isEqualTo: email)
          .where('password', isEqualTo: password)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final user = UserModel.fromMap(
          query.docs.first.data(),
          query.docs.first.id,
        );
        await _saveUserSession(user);
        return user;
      }
      return null;
    } catch (e) {
      print(e);
      return null;
    }
  }

  Future<void> _saveUserSession(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userId', user.id);
    await prefs.setString('userRole', user.role);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('userId');
  }

  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('userId');
    if (id != null) {
      final doc = await _db.collection('users').doc(id).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
    }
    return null;
  }
}
