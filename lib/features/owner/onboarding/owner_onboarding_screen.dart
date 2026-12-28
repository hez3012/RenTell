import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/brand_hero.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/rentell_logo.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/property_repository.dart';
import '../../auth/widgets/auth_scaffold.dart';

class OwnerOnboardingScreen extends StatefulWidget {
  const OwnerOnboardingScreen({super.key});

  @override
  State<OwnerOnboardingScreen> createState() => _OwnerOnboardingScreenState();
}

class _OwnerOnboardingScreenState extends State<OwnerOnboardingScreen> {
  final TextEditingController _propertyNameController = TextEditingController();
  final TextEditingController _propertyAddressController =
      TextEditingController();
  final TextEditingController _propertyDescriptionController =
      TextEditingController();
  final TextEditingController _roomLabelController = TextEditingController();
  final TextEditingController _roomDescriptionController =
      TextEditingController();

  int _step = 0;
  bool _loading = false;
  bool _propertyTouched = false;
  bool _roomTouched = false;
  String? _errorText;
  Property? _createdProperty;
  Room? _createdRoom;

  @override
  void initState() {
    super.initState();
    final String? saved = context.read<AppSession>().profile?.onboardingStep;
    if (saved == 'property') {
      _step = 1;
    } else if (saved == 'finish') {
      _step = 3;
    }
  }

  @override
  void dispose() {
    _propertyNameController.dispose();
    _propertyAddressController.dispose();
    _propertyDescriptionController.dispose();
    _roomLabelController.dispose();
    _roomDescriptionController.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    setState(() {
      _step = step;
      _errorText = null;
      _propertyTouched = false;
      _roomTouched = false;
    });
    final String? stepName = switch (step) {
      0 => 'welcome',
      1 => 'property',
      3 => 'finish',
      _ => null,
    };
    if (stepName != null) {
      context.read<AppSession>().saveOnboardingStep(stepName);
    }
  }

  Future<void> _createProperty() async {
    FocusScope.of(context).unfocus();
    setState(() => _propertyTouched = true);
    final String? nameError = Validators.requiredText(
      _propertyNameController.text,
      message: 'Property name is required.',
    );
    final String? addressError = Validators.requiredText(
      _propertyAddressController.text,
      message: 'Address is required.',
    );
    if (nameError != null || addressError != null) return;

    final String ownerId = context.read<AppSession>().profile!.id;
    final PropertyRepository repo = context.read<PropertyRepository>();
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final Property property = await repo.createProperty(
        ownerId: ownerId,
        name: _propertyNameController.text,
        address: _propertyAddressController.text,
        description: _propertyDescriptionController.text,
      );
      if (!mounted) return;
      _createdProperty = property;
      setState(() => _loading = false);
      _goTo(2);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'Could not save the property. Please try again.';
      });
    }
  }

  Future<void> _createRoom() async {
    FocusScope.of(context).unfocus();
    setState(() => _roomTouched = true);
    final String? labelError = Validators.requiredText(
      _roomLabelController.text,
      message: 'Room label is required.',
    );
    if (labelError != null) return;
    final Property? property = _createdProperty;
    if (property == null) {
      _goTo(3);
      return;
    }
    final PropertyRepository repo = context.read<PropertyRepository>();
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final Room room = await repo.createRoom(
        propertyId: property.id,
        label: _roomLabelController.text,
        description: _roomDescriptionController.text,
      );
      if (!mounted) return;
      _createdRoom = room;
      setState(() => _loading = false);
      _goTo(3);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'Could not save the room. Please try again.';
      });
    }
  }

  Future<void> _finish() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await context.read<AppSession>().completeOwnerOnboarding();
      if (!mounted) return;
      context.go('/owner');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'Could not finish setup. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppSession>().profile;
    if (profile == null) return const SizedBox.shrink();

    final bool canGoBack = _step == 1 || _step == 2;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 48,
                    child: canGoBack
                        ? IconButton(
                            tooltip: 'Back',
                            onPressed: _loading ? null : () => _goTo(_step - 1),
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        const Text(
                          'OWNER SETUP',
                          style: TextStyle(
                            fontFamily: AppTypography.family,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: AppColors.olive,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Step ${_step + 1} of 4',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: _loading
                        ? null
                        : () => context.read<AppSession>().signOut(),
                    icon: const Icon(Icons.logout_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_step + 1) / 4,
                  minHeight: 6,
                  backgroundColor: AppColors.limeCream,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.olive,
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
                child: switch (_step) {
                  0 => _buildWelcome(profile.displayName.split(' ').first),
                  1 => _buildPropertyStep(),
                  2 => _buildRoomStep(),
                  _ => _buildFinishStep(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcome(String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        BrandHero(
          borderRadius: BorderRadius.circular(24),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const RentellLogo(size: 58),
              const SizedBox(height: 16),
              Text(
                'Welcome to RenTell, $firstName!',
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 22,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: AppColors.limeCream,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Let’s set up your first property in a few quick steps. You can skip any step and finish it later from your dashboard.',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.limeCream.withValues(alpha: 0.76),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: const <Widget>[
              _SetupPoint(
                icon: Icons.apartment_rounded,
                title: 'Create your first property',
                subtitle: 'Name and address of the boarding house.',
              ),
              Divider(height: 1),
              _SetupPoint(
                icon: Icons.meeting_room_outlined,
                title: 'Add your first room',
                subtitle: 'Rooms reserve, occupy, and free up automatically.',
              ),
              Divider(height: 1),
              _SetupPoint(
                icon: Icons.person_add_alt_1_outlined,
                title: 'Invite your tenants',
                subtitle: 'Share a one-time invitation code per household.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AppButton(
          label: 'Start setup',
          expand: true,
          onPressed: () => _goTo(1),
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Skip for now',
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () => _goTo(3),
        ),
      ],
    );
  }

  Widget _buildPropertyStep() {
    final String? nameError = _propertyTouched
        ? Validators.requiredText(
            _propertyNameController.text,
            message: 'Property name is required.',
          )
        : null;
    final String? addressError = _propertyTouched
        ? Validators.requiredText(
            _propertyAddressController.text,
            message: 'Address is required.',
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Create your first property', style: AppTypography.h1),
        const SizedBox(height: 6),
        Text(
          'Add the boarding house or apartment you manage. You can edit these details later.',
          style: AppTypography.bodyLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Property name',
          hint: 'e.g. Reyes Boarding House',
          controller: _propertyNameController,
          prefixIcon: Icons.apartment_rounded,
          errorText: nameError,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Address',
          hint: 'e.g. 123 Gen. Santos Ave., Taguig City',
          controller: _propertyAddressController,
          prefixIcon: Icons.location_on_outlined,
          errorText: addressError,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Description / notes (optional)',
          hint: 'e.g. Main boarding house — three rooms',
          controller: _propertyDescriptionController,
          maxLines: 2,
          maxLength: 500,
        ),
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 12),
          InlineError(message: _errorText!),
        ],
        const SizedBox(height: 20),
        AppButton(
          label: 'Save & continue',
          expand: true,
          isLoading: _loading,
          onPressed: _loading ? null : _createProperty,
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Skip for now',
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: _loading ? null : () => _goTo(3),
        ),
      ],
    );
  }

  Widget _buildRoomStep() {
    final String? labelError = _roomTouched
        ? Validators.requiredText(
            _roomLabelController.text,
            message: 'Room label is required.',
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Add your first room', style: AppTypography.h1),
        const SizedBox(height: 6),
        Text(
          '${_createdProperty?.name ?? 'Your property'} · Add a room so you can start an occupancy group later.',
          style: AppTypography.bodyLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Room label / number',
          hint: 'e.g. Room 101',
          controller: _roomLabelController,
          prefixIcon: Icons.meeting_room_outlined,
          errorText: labelError,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Description / notes (optional)',
          hint: 'e.g. Corner room near the shared CR',
          controller: _roomDescriptionController,
          maxLines: 2,
          maxLength: 300,
        ),
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 12),
          InlineError(message: _errorText!),
        ],
        const SizedBox(height: 20),
        AppButton(
          label: 'Save & finish',
          expand: true,
          isLoading: _loading,
          onPressed: _loading ? null : _createRoom,
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Skip for now',
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: _loading ? null : () => _goTo(3),
        ),
      ],
    );
  }

  Widget _buildFinishStep() {
    final Property? property = _createdProperty;
    final Room? room = _createdRoom;
    final String summary = property == null
        ? 'You can create your first property anytime from your dashboard.'
        : '${property.name}${room != null ? ' · ${room.label}' : ''} is ready. You can add more rooms and invite tenants from your dashboard.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 18),
        Center(
          child: Container(
            width: 86,
            height: 86,
            decoration: const BoxDecoration(
              color: AppColors.limeCream,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 48,
              color: AppColors.olive,
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'You’re all set!',
          textAlign: TextAlign.center,
          style: AppTypography.display,
        ),
        const SizedBox(height: 8),
        Text(
          summary,
          textAlign: TextAlign.center,
          style: AppTypography.bodyLarge.copyWith(
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        if (property != null) ...<Widget>[
          const SizedBox(height: 20),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                InfoRow(
                  icon: Icons.apartment_rounded,
                  label: 'Property',
                  value: property.name,
                ),
                if (room != null) ...<Widget>[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1),
                  ),
                  InfoRow(
                    icon: Icons.meeting_room_outlined,
                    label: 'Room',
                    value: room.label,
                  ),
                ],
              ],
            ),
          ),
        ],
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 14),
          InlineError(message: _errorText!),
        ],
        const SizedBox(height: 24),
        AppButton(
          label: 'Go to Dashboard',
          expand: true,
          isLoading: _loading,
          onPressed: _loading ? null : _finish,
        ),
      ],
    );
  }
}

class _SetupPoint extends StatelessWidget {
  const _SetupPoint({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.limeCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: AppColors.forestDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTypography.title.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(subtitle, style: AppTypography.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
