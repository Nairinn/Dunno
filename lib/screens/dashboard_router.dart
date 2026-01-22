import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_role.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import 'rider_dashboard.dart';
import 'driver_dashboard.dart';

// Router that shows the right dashboard based on user role
class DashboardRouter extends ConsumerWidget {
  const DashboardRouter({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final userId = authState.user?.id ?? '';
    final profileState = ref.watch(profileProvider(userId));

    // Still loading profile
    if (!profileState.hasProfile) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Show appropriate dashboard based on role
    final role = profileState.role;
    if (role == UserRole.rider) {
      return const RiderDashboard();
    } else {
      return const DriverDashboard();
    }
  }
}
