import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/info_row.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class GroupSetupScreen extends StatefulWidget {
  const GroupSetupScreen({super.key, required this.roomId});

  final String roomId;

  @override
  State<GroupSetupScreen> createState() => _GroupSetupScreenState();
}

class _GroupSetupScreenState extends State<GroupSetupScreen> {
  final TextEditingController _aliasController = TextEditingController();
  final TextEditingController _rentController = TextEditingController();
  final TextEditingController _dueDayController = TextEditingController();

  Room? _room;
  Property? _property;
  bool _loading = true;
  bool _saving = false;
  bool _touched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _aliasController.dispose();
    _rentController.dispose();
    _dueDayController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final PropertyRepository repo = context.read<PropertyRepository>();
    final Room? room = await repo.getRoom(widget.roomId);
    final Property? property = room == null
        ? null
        : await repo.getProperty(room.propertyId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _room = room;
      _property = property;
      if (room == null) {
        _errorText = 'Room not found.';
      } else if (property == null) {
        _errorText = 'Property not found.';
      }
    });
  }

  int? get _rentCentavos => AppFormat.parsePesoToCentavos(_rentController.text);

  int? get _dueDay => int.tryParse(_dueDayController.text.trim());

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    final String? aliasError = Validators.requiredText(
      _aliasController.text,
      message: 'Group alias is required.',
    );
    final int? rent = _rentCentavos;
    final int? dueDay = _dueDay;
    if (aliasError != null ||
        rent == null ||
        dueDay == null ||
        dueDay < 1 ||
        dueDay > 31) {
      return;
    }
    setState(() => _saving = true);
    try {
      final OccupancyGroup group = await context
          .read<OccupancyRepository>()
          .createOccupancyGroup(
            roomId: widget.roomId,
            groupName: _aliasController.text,
            monthlyRentCentavos: rent,
            dueDay: dueDay,
          );
      if (!mounted) return;
      context.pushReplacement('/owner/groups/${group.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not create the occupancy group. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool aliasValid =
        Validators.requiredText(_aliasController.text) == null;
    final int? rent = _rentCentavos;
    final int? dueDay = _dueDay;
    final bool canSubmit =
        aliasValid &&
        rent != null &&
        dueDay != null &&
        dueDay >= 1 &&
        dueDay <= 31 &&
        !_saving &&
        !_loading &&
        _room != null;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: 'Set up occupancy group',
      subtitle: 'Create the household that will occupy this room. It starts in Setup / Pre-activation and reserves the room.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_room != null && _property != null) ...<Widget>[
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: <Widget>[
                        InfoRow(
                          icon: Icons.apartment_rounded,
                          label: 'Property',
                          value: _property!.name,
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: Icons.meeting_room_outlined,
                          label: 'Room',
                          value: _room!.label,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                AppTextField(
                  label: 'Occupancy group alias',
                  hint: 'e.g. Santos Family',
                  controller: _aliasController,
                  prefixIcon: Icons.groups_outlined,
                  errorText:
                      _touched &&
                          Validators.requiredText(_aliasController.text) != null
                      ? 'Group alias is required.'
                      : null,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 6),
                Text(
                  'Owner-defined label shown to all authorized members (e.g. family name). Group IDs stay unique internally.',
                  style: AppTypography.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Monthly rent (₱)',
                  hint: 'e.g. 3000',
                  controller: _rentController,
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  errorText: _touched && rent == null
                      ? 'Enter a valid rent amount greater than ₱0.'
                      : null,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 6),
                Text(
                  rent == null
                      ? 'Amount is stored in centavos for exact balance math.'
                      : 'Displayed as ${AppFormat.peso(rent)} per month.',
                  style: AppTypography.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Due day of the month',
                  hint: '1–31',
                  controller: _dueDayController,
                  prefixIcon: Icons.event_outlined,
                  keyboardType: TextInputType.number,
                  maxLength: 2,
                  errorText:
                      _touched && (dueDay == null || dueDay < 1 || dueDay > 31)
                      ? 'Due day must be between 1 and 31.'
                      : null,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 6),
                Text(
                  'Due dates clamp to the last day of shorter months (e.g. 31 → Feb 28/29).',
                  style: AppTypography.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.olive,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'The group becomes Active after you accept its first Designated Tenant. Rent and due day can still be changed while in Setup.',
                          style: AppTypography.bodySmall.copyWith(height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 14),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: 'Create setup group',
                  expand: true,
                  isLoading: _saving,
                  onPressed: canSubmit ? _submit : null,
                ),
              ],
            ),
    );
  }
}
