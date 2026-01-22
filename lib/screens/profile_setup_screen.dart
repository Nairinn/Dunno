import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_role.dart';
import '../providers/profile_provider.dart';
import '../providers/auth_provider.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  final String userId;

  const ProfileSetupScreen({
    Key? key,
    required this.userId,
  }) : super(key: key);

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  UserRole? _selectedRole;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _handleCreateProfile() {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty || phone.isEmpty || _selectedRole == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields and select a role')),
      );
      return;
    }

    ref.read(profileProvider(widget.userId).notifier).createProfile(
      name: name,
      phone: phone,
      role: _selectedRole!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(profileProvider(widget.userId));

    // Redirect to dashboard once profile is created
    if (profileState.hasProfile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // This will trigger a rebuild in AuthRouter which will route to HomeScreen
      });
    }

    // Show error if one occurs
    if (profileState.error != null && !profileState.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${profileState.error}'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.fromARGB(255,249,244,232), Color.fromARGB(255,249,244,232)],
              ),
            ),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                // Icon
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.fromARGB(255,	166, 123, 91),
                  ),
                  child: const Icon(
                    Icons.person_add,
                    size: 64,
                    color: Color.fromARGB(255, 255, 255, 255),
                  ),
                ),
                const SizedBox(height: 32),

                // Title
                Text(
                  'Complete Your Profile',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: Color.fromARGB(255,	166, 123, 91),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                // Subtitle
                Text(
                  'Tell us about yourself',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Color.fromARGB(255,	166, 123, 91),
                  ),
                ),
                const SizedBox(height: 48),

                // Name field
                TextField(
                  controller: _nameController,
                  enabled: !profileState.isLoading,
                  decoration: InputDecoration(
                    hintText: 'Full Name',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    prefixIcon: const Icon(Icons.person, color: Color.fromARGB(255,	166, 123, 91)),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Phone field
                TextField(
                  controller: _phoneController,
                  enabled: !profileState.isLoading,
                  decoration: InputDecoration(
                    hintText: 'Phone Number',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    prefixIcon: const Icon(Icons.phone, color: Color.fromARGB(255,	166, 123, 91)),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 32),

                // Role selection
                Text(
                  'What would you like to do?',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Color.fromARGB(255,	166, 123, 91),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),

                // Rider option
                _buildRoleCard(
                  icon: Icons.directions_walk,
                  title: 'I want to ride',
                  subtitle: 'Request rides and get around',
                  isSelected: _selectedRole == UserRole.rider,
                  onTap: profileState.isLoading
                      ? null
                      : () {
                    setState(() {
                      _selectedRole = UserRole.rider;
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Driver option
                _buildRoleCard(
                  icon: Icons.directions_car,
                  title: 'I want to drive',
                  subtitle: 'Earn money by giving rides',
                  isSelected: _selectedRole == UserRole.driver,
                  onTap: profileState.isLoading
                      ? null
                      : () {
                    setState(() {
                      _selectedRole = UserRole.driver;
                    });
                  },
                ),
                const SizedBox(height: 32),

                // Create Profile button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: profileState.isLoading ? null : _handleCreateProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Color.fromARGB(255,	166, 123, 91),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: profileState.isLoading
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.purple),
                      ),
                    )
                        : const Text(
                      'Create Profile',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
              ),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                ref.read(authProvider.notifier).signOut();
                Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? Color.fromARGB(255,249,244,232) : Colors.white,
          border: Border.all(
            color: isSelected ? Color.fromARGB(255,	166, 123, 91) : Colors.white30,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color.fromARGB(255,	166, 123, 91),
              ),
              child: Icon(
                icon,
                size: 32,
                color: isSelected ? Colors.white : Colors.white,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: Color.fromARGB(255,	166, 123, 91),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                size: 28,
                color: Color.fromARGB(255,	166, 123, 91),
              ),
          ],
        ),
      ),
    );
  }
}
