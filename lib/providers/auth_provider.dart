import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';

// Auth state class
class AuthState {
  final User? user;
  final bool isLoading;
  final String? error;

  AuthState({
    this.user,
    this.isLoading = false,
    this.error,
  });

  AuthState copyWith({
    User? user,
    bool? isLoading,
    String? error,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }

  bool get isAuthenticated => user != null;
}

// Auth state notifier
class AuthNotifier extends StateNotifier<AuthState> {
  final SupabaseService supabaseService;

  AuthNotifier(this.supabaseService) : super(AuthState()) {
    _initializeAuth();
  }

  void _initializeAuth() {
    // Check if user is already logged in
    final currentUser = supabaseService.client.auth.currentUser;
    if (currentUser != null) {
      state = AuthState(user: currentUser);
      print('[AUTH] User already logged in: ${currentUser.email}');
    }

    // Listen for auth changes
    supabaseService.client.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session != null) {
        state = AuthState(user: session.user);
        print('[AUTH] User logged in: ${session.user.email}');
      } else {
        state = AuthState();
        print('[AUTH] User logged out');
      }
    });
  }

  Future<void> signUp(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[AUTH] Signing up: $email');
      final response = await supabaseService.client.auth.signUp(
        email: email,
        password: password,
      );

      if (response.user != null) {
        state = AuthState(user: response.user);
        print('[AUTH] Sign up successful: ${response.user!.email}');
      }
    } catch (e) {
      final errorMsg = e.toString();
      print('[AUTH] Sign up error: $errorMsg');
      state = state.copyWith(isLoading: false, error: errorMsg);
    }
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[AUTH] Signing in: $email');
      final response = await supabaseService.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null) {
        state = AuthState(user: response.user);
        print('[AUTH] Sign in successful: ${response.user!.email}');
      }
    } catch (e) {
      final errorMsg = e.toString();
      print('[AUTH] Sign in error: $errorMsg');
      state = state.copyWith(isLoading: false, error: errorMsg);
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    try {
      print('[AUTH] Signing out');
      await supabaseService.client.auth.signOut();
      state = AuthState();
      print('[AUTH] Sign out successful');
    } catch (e) {
      final errorMsg = e.toString();
      print('[AUTH] Sign out error: $errorMsg');
      state = state.copyWith(isLoading: false, error: errorMsg);
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}

// Providers
final supabaseServiceProvider = Provider((ref) {
  return SupabaseService();
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final supabaseService = ref.watch(supabaseServiceProvider);
  return AuthNotifier(supabaseService);
});

// Helper provider to check if user is authenticated
final isAuthenticatedProvider = Provider((ref) {
  final authState = ref.watch(authProvider);
  return authState.isAuthenticated;
});

// Helper provider to get current user
final currentUserProvider = Provider((ref) {
  final authState = ref.watch(authProvider);
  return authState.user;
});
