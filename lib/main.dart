import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiara_fin/firebase_options.dart';
import 'package:tiara_fin/screens/auth_screens.dart';
import 'package:tiara_fin/screens/user_screens.dart'; // Import user screens
import 'package:tiara_fin/screens/admin_screens.dart'; // Import admin screens
import 'package:tiara_fin/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Init Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Init Supabase
  await Supabase.initialize(
    url: 'https://sofrnepvtfwexcthmgwh.supabase.co',
    anonKey:
        'sb_publishable_Xp2rAPiwf_ZgwzlSQvdlww_IqaCTxF5', // Perhatikan, key ini terlihat sangat pendek/terpotong dari pesan kakak, pastikan pakai yang FULL KEY dari dashboard Supabase ya!
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tiara Fin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const AuthCheck(),
    );
  }
}

class AuthCheck extends StatefulWidget {
  const AuthCheck({super.key});

  @override
  State<AuthCheck> createState() => _AuthCheckState();
}

class _AuthCheckState extends State<AuthCheck> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  void _checkAuth() async {
    final AuthService auth = AuthService();
    final userId = await auth.getCurrentUserId();
    final user = await auth.getCurrentUser();

    if (!mounted) return;

    if (userId != null && user != null) {
      if (user.role == 'admin') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const AdminMainScreen()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const UserMainScreen()),
        );
      }
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
