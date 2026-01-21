import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_role.dart';
import '../services/supabase_service.dart';

class ProfileState {
  final Map<String, dynamic>? profile;
  final bool isLoading;
  final String? error;

  ProfileState({
    this.profile,
    this.isLoading = false,
    this.error,
  });

  ProfileState copyWith({
    Map<String, dynamic>? profile,
    bool? isLoading,
    String? error,
  }) {
    return ProfileState(
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }

  bool get hasProfile => profile != null;
  UserRole? get role {
    if (profile == null) return null;
    final roleStr = profile!['role'] as String?;
    if (roleStr == null) return null;
    return roleStr == 'rider' ? UserRole.rider : UserRole.driver;
  }
}

class ProfileNotifier extends StateNotifier<ProfileState> {
  final SupabaseService supabaseService;
  final String userId;

  ProfileNotifier(this.supabaseService, this.userId) : super(ProfileState()) {
    _fetchProfile();
  }

  void _fetchProfile() async {
    state = state.copyWith(isLoading: true);
    try {
      print('[PROFILE] Fetching profile for user: $userId');
      final response = await supabaseService.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (response != null) {
        print('[PROFILE] Profile found: ${response['role']}');
        state = ProfileState(profile: response);
      } else {
        print('[PROFILE] No profile found');
        state = ProfileState();
      }
    } catch (e) {
      print('[PROFILE] Error fetching: $e');
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> createProfile({
    required String name,
    required String phone,
    required UserRole role,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[PROFILE] Creating profile: $name, $role');
      await supabaseService.client.from('profiles').insert({
        'id': userId,
        'name': name,
        'phone': phone,
        'role': role == UserRole.rider ? 'rider' : 'driver',
        'rating': 5.0,
        'total_rides': 0,
      });

      // Fetch the created profile
      final response = await supabaseService.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();

      state = ProfileState(profile: response);
      print('[PROFILE] Profile created successfully');
    } catch (e) {
      print('[PROFILE] Error creating: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateRole(UserRole role) async {
    state = state.copyWith(isLoading: true);
    try {
      print('[PROFILE] Updating role to: $role');
      await supabaseService.client.from('profiles').update({
        'role': role == UserRole.rider ? 'rider' : 'driver',
      }).eq('id', userId);

      state = state.copyWith(
        profile: {...?state.profile, 'role': role == UserRole.rider ? 'rider' : 'driver'},
        isLoading: false,
      );
      print('[PROFILE] Role updated successfully');
    } catch (e) {
      print('[PROFILE] Error updating role: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}

// Provider for supabase service
final profileServiceProvider = Provider((ref) {
  return SupabaseService();
});

// Provider for current user ID
final userIdProvider = Provider((ref) {
  // This will be set from auth provider
  return '';
});

// Provider for user profile
final profileProvider = StateNotifierProvider.family<ProfileNotifier, ProfileState, String>(
  (ref, userId) {
    final supabaseService = ref.watch(profileServiceProvider);
    return ProfileNotifier(supabaseService, userId);
  },
);

// Helper provider to check if user has profile
final hasProfileProvider = Provider((ref) {
  final userId = ref.watch(userIdProvider);
  if (userId.isEmpty) return false;
  final profileState = ref.watch(profileProvider(userId));
  return profileState.hasProfile;
});

// Helper provider to get user role
final userRoleProvider = Provider((ref) {
  final userId = ref.watch(userIdProvider);
  if (userId.isEmpty) return null;
  final profileState = ref.watch(profileProvider(userId));
  return profileState.role;
});
