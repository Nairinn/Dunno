import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'services/supabase_service.dart';
import 'screens/auth_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables from .env file
  await dotenv.load(fileName: ".env");

  // Initialize Supabase with credentials from .env
  final supabase = SupabaseService();
  print('[SUPABASE] Starting initialization...');
  print('[SUPABASE] URL: ${dotenv.env['SUPABASE_URL']}');
  
  try {
    await supabase.initialize(
      url: dotenv.env['SUPABASE_URL'] ?? '',
      anonKey: dotenv.env['SUPABASE_ANON_KEY'] ?? '',
    );
    print('[SUPABASE] ✓ Initialization successful');
    
    // Test database connection
    print('[SUPABASE] Testing database connection...');
    final response = await supabase.client
        .from('profiles')
        .select('count')
        .limit(1);
    print('[SUPABASE] ✓ Database connection successful! Response: $response');
  } catch (e) {
    print('[SUPABASE] ✗ Error: $e');
    print('[SUPABASE] Make sure your .env file has valid SUPABASE_URL and SUPABASE_ANON_KEY');
  }

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ride-Share MVP',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const AuthRouter(),
    );
  }
}

// Router that switches between auth, profile setup, and app based on state
class AuthRouter extends ConsumerWidget {
  const AuthRouter({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    // Not authenticated - show login/signup
    if (!authState.isAuthenticated) {
      return const AuthScreen();
    }

    // Authenticated but no profile - show profile setup
    final userId = authState.user!.id;
    final profileState = ref.watch(profileProvider(userId));

    if (!profileState.hasProfile) {
      return ProfileSetupScreen(userId: userId);
    }

    // Has profile - show dashboard
    return const HomeScreen();
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride-Share MVP'),
        centerTitle: true,
        actions: [
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                child: const Text('Sign Out'),
                onTap: () {
                  // Use context.read after frame to avoid issues
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final ref = ProviderScope.containerOf(context, listen: false);
                    ref.read(authProvider.notifier).signOut();
                  });
                },
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.directions_car, size: 64, color: Colors.blue),
            const SizedBox(height: 24),
            const Text(
              'Welcome to Ride-Share MVP',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Built with Flutter & Supabase',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 48),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Dashboard coming soon!')),
                );
              },
              child: const Text('View Dashboard'),
            ),
          ],
        ),
      ),
    );
  }
}
