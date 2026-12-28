import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/models/property.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class PropertyFormScreen extends StatefulWidget {
  const PropertyFormScreen({super.key, this.propertyId});

  final String? propertyId;

  bool get isEdit => propertyId != null;

  @override
  State<PropertyFormScreen> createState() => _PropertyFormScreenState();
}

class _PropertyFormScreenState extends State<PropertyFormScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  Property? _property;
  bool _loadingInitial = false;
  bool _saving = false;
  bool _touched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    if (widget.isEdit) _loadProperty();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadProperty() async {
    setState(() => _loadingInitial = true);
    final Property? property = await context
        .read<PropertyRepository>()
        .getProperty(widget.propertyId!);
    if (!mounted) return;
    setState(() {
      _loadingInitial = false;
      _property = property;
      if (property == null) {
        _errorText = 'Property not found.';
      } else {
        _nameController.text = property.name;
        _addressController.text = property.address;
        _descriptionController.text = property.description ?? '';
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    final String? nameError = Validators.requiredText(
      _nameController.text,
      message: 'Property name is required.',
    );
    final String? addressError = Validators.requiredText(
      _addressController.text,
      message: 'Address is required.',
    );
    if (nameError != null || addressError != null) return;

    setState(() => _saving = true);
    final PropertyRepository repo = context.read<PropertyRepository>();
    try {
      if (widget.isEdit) {
        final Property existing = _property!;
        await repo.updateProperty(
          existing.copyWith(
            name: _nameController.text,
            address: _addressController.text,
            description: _descriptionController.text,
          ),
        );
      } else {
        final String ownerId = context.read<AppSession>().profile!.id;
        await repo.createProperty(
          ownerId: ownerId,
          name: _nameController.text,
          address: _addressController.text,
          description: _descriptionController.text,
        );
      }
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not save the property. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.isEdit;
    final bool nameValid =
        Validators.requiredText(_nameController.text) == null;
    final bool addressValid =
        Validators.requiredText(_addressController.text) == null;
    final bool canSave = nameValid && addressValid && !_saving;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: isEdit ? 'Edit property' : 'Add property',
      subtitle: isEdit
          ? 'Update your property’s details. The property ID and history stay the same.'
          : 'Add a boarding house or apartment you manage. You can edit these details later.',
      child: _loadingInitial
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (isEdit && _property == null) ...<Widget>[
                  InlineError(message: _errorText ?? 'Property not found.'),
                ] else ...<Widget>[
                  AppTextField(
                    label: 'Property name',
                    hint: 'e.g. Reyes Boarding House',
                    controller: _nameController,
                    prefixIcon: Icons.apartment_rounded,
                    errorText:
                        _touched &&
                            Validators.requiredText(_nameController.text) !=
                                null
                        ? 'Property name is required.'
                        : null,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Address',
                    hint: 'e.g. 123 Gen. Santos Ave., Taguig City',
                    controller: _addressController,
                    prefixIcon: Icons.location_on_outlined,
                    errorText:
                        _touched &&
                            Validators.requiredText(_addressController.text) !=
                                null
                        ? 'Address is required.'
                        : null,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Description / notes (optional)',
                    hint: 'e.g. Main boarding house — three rooms',
                    controller: _descriptionController,
                    maxLines: 2,
                    maxLength: 500,
                  ),
                  if (_errorText != null) ...<Widget>[
                    const SizedBox(height: 14),
                    InlineError(message: _errorText!),
                  ],
                  const SizedBox(height: 20),
                  AppButton(
                    label: isEdit ? 'Save changes' : 'Create property',
                    expand: true,
                    isLoading: _saving,
                    onPressed: canSave ? _save : null,
                  ),
                ],
              ],
            ),
    );
  }
}
