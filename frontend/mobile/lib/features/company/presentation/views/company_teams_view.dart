import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/company/data/models/company_area.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_teams_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_teams_state.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/navigation/company_bottom_nav.dart';

class CompanyTeamsView extends StatelessWidget {
  const CompanyTeamsView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CompanyTeamsCubit, CompanyTeamsState>(
      listener: (context, state) {
        final messenger = ScaffoldMessenger.of(context);

        if (state.successMessage != null) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(state.successMessage!),
              backgroundColor: CompanyUiTokens.success,
            ),
          );
          context.read<CompanyTeamsCubit>().clearMessages();
        } else if (state.errorMessage != null) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(state.errorMessage!),
                backgroundColor: CompanyUiTokens.error,
              ),
            );
          if (!state.hasStateConflict) {
            context.read<CompanyTeamsCubit>().clearMessages();
          }
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: const Color(0xFFFAF8F5),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Color(0xFFFAF8F5)],
              ),
            ),
            child: SafeArea(child: _buildBody(context, state)),
          ),
          bottomNavigationBar: CompanyBottomNav(
            currentIndex: 3,
            onTap: (index) {
              switch (index) {
                case 0:
                  context.go('/company/dashboard');
                  break;
                case 1:
                  context.go('/company/profile');
                  break;
                case 2:
                  context.go('/company/staff');
                  break;
                case 3:
                  break;
                case 4:
                  context.go('/company/tickets');
                  break;
              }
            },
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, CompanyTeamsState state) {
    if (state.status == CompanyTeamsStatus.initial ||
        (state.status == CompanyTeamsStatus.loading && state.teams.isEmpty)) {
      return const _TeamsLoadingView();
    }

    if (state.status == CompanyTeamsStatus.failure && state.teams.isEmpty) {
      return _TeamsErrorView(
        message: state.errorMessage ?? 'Could not load teams.',
        onRetry: () => context.read<CompanyTeamsCubit>().loadTeams(),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFFF58220),
      onRefresh: () => context.read<CompanyTeamsCubit>().refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        children: [
          const _TeamsHeader(),
          const SizedBox(height: 20),

          if (state.hasStateConflict) ...[
            _StateConflictBanner(
              message:
                  state.errorMessage ??
                  'Team cannot be activated. Complete the required setup first.',
              onDismiss: () => context.read<CompanyTeamsCubit>().clearMessages(),
            ),
            const SizedBox(height: 16),
          ],

          _CreateTeamButton(onTap: () => _showTeamForm(context, state)),

          const SizedBox(height: 16),

          if (state.teams.isEmpty)
            const _EmptyTeamsCard()
          else
            ...state.teams.map(
              (team) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _TeamCard(
                  team: team,
                  state: state,
                  onEditTeam: () => _showTeamForm(context, state, team: team),
                  onEditArea: () => _showAreaForm(context, team),
                  onActivate: () => _activateTeam(context, team),
                  onDeactivate: () => _deactivateTeam(context, team),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CREATE / EDIT TEAM
  // ---------------------------------------------------------------------------

  Future<void> _showTeamForm(
    BuildContext context,
    CompanyTeamsState state, {
    CompanyTeam? team,
  }) async {
    final nameController = TextEditingController(text: team?.name ?? '');

    final companyLimit = state.maxCompanyTeamMembers;
    var maxMembers =
        team?.maxMembers ??
        (companyLimit != null ? math.min(8, companyLimit) : 8);
    String? selectedManagerId = team?.operationsManager?.id;
    String? validationError;
    var isSaving = false;

    final managers = [...state.availableOperationsManagers];

    final currentManager = team?.operationsManager;

    if (currentManager != null &&
        !managers.any((member) => member.id == currentManager.id)) {
      managers.add(currentManager);
    }

    final cubit = context.read<CompanyTeamsCubit>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _SheetHandle(),
                        const SizedBox(height: 18),

                        _SheetHeader(
                          title: team == null ? 'Create Team' : 'Edit Team',
                          onClose: () => Navigator.pop(sheetContext),
                        ),

                        const SizedBox(height: 26),

                        const _FormLabel('Team name'),
                        const SizedBox(height: 8),

                        TextField(
                          controller: nameController,
                          decoration: _teamInputDecoration(
                            hint: 'e.g. Nasr City — Team A',
                            focused: true,
                          ),
                          onChanged: (_) {
                            if (validationError != null) {
                              setModalState(() {
                                validationError = null;
                              });
                            }
                          },
                        ),

                        const SizedBox(height: 16),

                        const _FormLabel('Operations Manager (ACTIVE only)'),
                        const SizedBox(height: 8),

                        DropdownButtonFormField<String>(
                          initialValue: selectedManagerId,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFF8A93A6),
                          ),
                          decoration: _teamInputDecoration(
                            hint: 'Select an Operations Manager',
                          ),
                          items: managers.map((member) {
                            return DropdownMenuItem<String>(
                              value: member.id,
                              child: Text(
                                member.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 14,
                                  color: Color(0xFF0B1F3B),
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: managers.isEmpty
                              ? null
                              : (value) {
                                  setModalState(() {
                                    selectedManagerId = value;
                                    validationError = null;
                                  });
                                },
                        ),

                        if (managers.isEmpty) ...[
                          const SizedBox(height: 8),
                          const _NoFreeManagerNotice(),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                context.go('/company/staff');
                              },
                              child: const Text(
                                'Go to Staff  →',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFF58220),
                                ),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 16),

                        _MembersStepper(
                          value: maxMembers,
                          maxAllowed: companyLimit,
                          onChanged: (value) {
                            setModalState(() {
                              maxMembers = value;
                              validationError = null;
                            });
                          },
                        ),

                        const SizedBox(height: 18),

                        _TeamFormNotice(
                          message: team == null
                              ? 'New teams start INACTIVE until paired with an Area and at least 1 active cleaner.'
                              : 'Changing the Operations Manager or max members applies to the team immediately.',
                        ),

                        if (validationError != null) ...[
                          const SizedBox(height: 12),
                          _InlineValidationError(message: validationError!),
                        ],

                        const SizedBox(height: 26),

                        _OutlinedPrimaryButton(
                          label: team == null ? 'Create Team' : 'Save Changes',
                          isLoading: isSaving,
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameController.text.trim();

                                  if (name.isEmpty) {
                                    setModalState(() {
                                      validationError =
                                          'Please enter a team name.';
                                    });
                                    return;
                                  }

                                  if (selectedManagerId == null) {
                                    setModalState(() {
                                      validationError =
                                          'Please select an Operations Manager.';
                                    });
                                    return;
                                  }

                                  if (team != null &&
                                      maxMembers < team.occupiedMembersCount) {
                                    setModalState(() {
                                      validationError =
                                          'Maximum members cannot be lower than the current occupied members.';
                                    });
                                    return;
                                  }

                                  setModalState(() {
                                    isSaving = true;
                                  });

                                  final ok = team == null
                                      ? await cubit.createTeam(
                                          name: name,
                                          operationsManagerId:
                                              selectedManagerId!,
                                          maxMembers: maxMembers,
                                        )
                                      : await cubit.updateTeam(
                                          teamId: team.id,
                                          name: name,
                                          operationsManagerId:
                                              selectedManagerId!,
                                          maxMembers: maxMembers,
                                        );

                                  if (!sheetContext.mounted) return;

                                  if (ok) {
                                    Navigator.pop(sheetContext);
                                  } else {
                                    setModalState(() {
                                      isSaving = false;
                                      validationError =
                                          cubit.state.errorMessage ??
                                          'Could not save team. Please try again.';
                                    });
                                  }
                                },
                        ),

                        const SizedBox(height: 12),

                        _OutlinedSecondaryButton(
                          label: 'Cancel',
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();
  }

  // ---------------------------------------------------------------------------
  // DEFINE / EDIT AREA
  // ---------------------------------------------------------------------------

  Future<void> _showAreaForm(BuildContext context, CompanyTeam team) async {
    final existingArea = team.area;

    final nameController = TextEditingController(
      text: existingArea?.name ?? '',
    );

    final zoneCodeController = TextEditingController(
      text: existingArea?.zoneCode ?? '',
    );

    final descriptionController = TextEditingController(
      text: existingArea?.description ?? '',
    );

    var latitude = existingArea?.latitude ?? 30.0444;
    var longitude = existingArea?.longitude ?? 31.2357;
    var radiusKm = existingArea?.radiusKm ?? 2.0;
    var address = existingArea?.address;
    var isSaving = false;
    String? validationError;

    final cubit = context.read<CompanyTeamsCubit>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> openMapPicker() async {
              final locationService = getIt.isRegistered<LocationService>()
                  ? getIt<LocationService>()
                  : null;
              final selection = await CleanOpsMapPicker.show(
                sheetContext,
                mode: CleanOpsMapMode.circle,
                title: existingArea == null
                    ? 'Define Service Area'
                    : 'Edit Service Area',
                initialLatitude: latitude,
                initialLongitude: longitude,
                initialRadiusKm: radiusKm,
                minRadiusKm: 0.5,
                maxRadiusKm: 15,
                fetchCurrentPosition: locationService == null
                    ? null
                    : () async {
                        final res = await locationService.getCurrentLocation();
                        return (
                          latitude: res.latitude,
                          longitude: res.longitude,
                          areaName: null,
                          address: null,
                        );
                      },
                reverseGeocode: locationService == null
                    ? null
                    : locationService.reverseGeocode,
              );

              if (selection == null || !sheetContext.mounted) return;

              setModalState(() {
                latitude = selection.latitude;
                longitude = selection.longitude;
                radiusKm = selection.radiusKm ?? radiusKm;
                address = selection.address ?? address;
              });
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Container(
                height: MediaQuery.sizeOf(context).height * 0.88,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SheetHandle(),
                              const SizedBox(height: 18),

                              _SheetHeader(
                                title: existingArea == null
                                    ? 'Define Area'
                                    : 'Edit Area',
                                onClose: () => Navigator.pop(sheetContext),
                              ),

                              const SizedBox(height: 26),

                              const _FormLabel('Team (paired 1:1)'),
                              const SizedBox(height: 8),

                              Container(
                                height: 54,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2F8),
                                  border: Border.all(
                                    color: const Color(0xFFE3E7EE),
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        team.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Plus Jakarta Sans',
                                          fontSize: 14,
                                          color: Color(0xFF4B5563),
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 17,
                                      color: Color(0xFF8A93A6),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              const _FormLabel('Area name'),
                              const SizedBox(height: 8),

                              TextField(
                                controller: nameController,
                                onChanged: (_) {
                                  if (validationError != null) {
                                    setModalState(() => validationError = null);
                                  }
                                },
                                decoration: _teamInputDecoration(
                                  hint: 'e.g. Nasr City Zone 1',
                                ),
                              ),

                              const SizedBox(height: 16),

                              const _FormLabel('Zone code (optional)'),
                              const SizedBox(height: 8),

                              TextField(
                                controller: zoneCodeController,
                                decoration: _teamInputDecoration(
                                  hint: 'e.g. NC-01',
                                ),
                              ),

                              const SizedBox(height: 22),

                              const Text(
                                'COVERAGE AREA — TAP MAP TO ADJUST',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: Color(0xFFF58220),
                                ),
                              ),

                              const SizedBox(height: 10),

                              InkWell(
                                onTap: openMapPicker,
                                borderRadius: BorderRadius.circular(12),
                                child: _AreaMapPreview(
                                  height: 150,
                                  latitude: latitude,
                                  longitude: longitude,
                                  radiusKm: radiusKm,
                                  interactive: true,
                                ),
                              ),

                              const SizedBox(height: 10),

                              Row(
                                children: [
                                  Expanded(
                                    child: _CoordinateChip(
                                      label:
                                          'Lat  ${latitude.toStringAsFixed(4)}',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _CoordinateChip(
                                      label:
                                          'Lng  ${longitude.toStringAsFixed(4)}',
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Coverage radius (km)',
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF4B5563),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${radiusKm.toStringAsFixed(1)} km',
                                    style: const TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0B1F3B),
                                    ),
                                  ),
                                ],
                              ),

                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: const Color(0xFFF58220),
                                  inactiveTrackColor: const Color(0xFFEEF2F8),
                                  thumbColor: Colors.white,
                                  overlayColor: const Color(0x22F58220),
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 10,
                                    elevation: 3,
                                  ),
                                  trackHeight: 6,
                                ),
                                child: Slider(
                                  min: 0.5,
                                  max: 15,
                                  divisions: 29,
                                  value: radiusKm.clamp(0.5, 15),
                                  onChanged: (value) {
                                    setModalState(() {
                                      radiusKm = value;
                                    });
                                  },
                                ),
                              ),

                              const SizedBox(height: 6),

                              const _FormLabel('Description (optional)'),
                              const SizedBox(height: 8),

                              TextField(
                                controller: descriptionController,
                                minLines: 3,
                                maxLines: 3,
                                decoration: _teamInputDecoration(
                                  hint:
                                      'Describe the service area boundaries...',
                                  contentPadding: const EdgeInsets.fromLTRB(
                                    15,
                                    14,
                                    15,
                                    14,
                                  ),
                                ),
                              ),

                              if (validationError != null) ...[
                                const SizedBox(height: 12),
                                _InlineValidationError(
                                  message: validationError!,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                        child: _OutlinedPrimaryButton(
                          label: existingArea == null
                              ? 'Save Area'
                              : 'Save Changes',
                          isLoading: isSaving,
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final areaName = nameController.text.trim();

                                  if (areaName.isEmpty) {
                                    setModalState(() {
                                      validationError =
                                          'Please enter an area name.';
                                    });
                                    return;
                                  }

                                  setModalState(() {
                                    isSaving = true;
                                    validationError = null;
                                  });

                                  final area = CompanyArea(
                                    id:
                                        existingArea?.id ??
                                        'area-${DateTime.now().microsecondsSinceEpoch}',
                                    name: areaName,
                                    latitude: latitude,
                                    longitude: longitude,
                                    radiusKm: radiusKm,
                                    zoneCode:
                                        zoneCodeController.text.trim().isEmpty
                                        ? null
                                        : zoneCodeController.text.trim(),
                                    description:
                                        descriptionController.text
                                            .trim()
                                            .isEmpty
                                        ? null
                                        : descriptionController.text.trim(),
                                    address: address,
                                  );

                                  final ok = await cubit.saveTeamArea(
                                    teamId: team.id,
                                    area: area,
                                  );

                                  if (!sheetContext.mounted) return;

                                  if (ok) {
                                    Navigator.pop(sheetContext);
                                  } else {
                                    setModalState(() {
                                      isSaving = false;
                                      validationError =
                                          cubit.state.errorMessage ??
                                          'Could not save service area. Please try again.';
                                    });
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();
    zoneCodeController.dispose();
    descriptionController.dispose();
  }

  // ---------------------------------------------------------------------------
  // ACTIVATE TEAM
  // ---------------------------------------------------------------------------

  Future<void> _activateTeam(BuildContext context, CompanyTeam team) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Activate Team?',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0B1F3B),
            ),
          ),
          content: Text(
            'Are you sure you want to activate ${team.name}?',
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: Color(0xFF4B5563),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF58220),
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Activate'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    // Let the mock repository validate activation requirements.
    // STATE_CONFLICT is displayed as the Figma inline banner.
    await context.read<CompanyTeamsCubit>().activateTeam(team.id);
  }

  Future<void> _deactivateTeam(BuildContext context, CompanyTeam team) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Deactivate Team?',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0B1F3B),
          ),
        ),
        content: Text(
          'Deactivating ${team.name} will pause routing for its paired service area until reactivated.',
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: Color(0xFF4B5563),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: CompanyUiTokens.error,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<CompanyTeamsCubit>().deactivateTeam(team.id);
  }
}

// =============================================================================
// SCREEN HEADER
// =============================================================================

class _TeamsHeader extends StatelessWidget {
  const _TeamsHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Teams & Areas',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0B1F3B),
                ),
              ),
              SizedBox(height: 5),
              Text(
                '1 Team = 1 Service Area',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  color: Color(0xFF4B5563),
                ),
              ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'My Account',
          child: InkWell(
            onTap: () => context.push('/company/account'),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE3E7EE)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A1A264D),
                    blurRadius: 6,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                color: Color(0xFF0B1F3B),
                size: 23,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CreateTeamButton extends StatelessWidget {
  const _CreateTeamButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.add_rounded, size: 22, color: AppColors.navyDeep),
        label: const Text(
          'Create Team',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.navyDeep,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFF58220),
          foregroundColor: AppColors.navyDeep,
          elevation: 5,
          shadowColor: const Color(0x59F2730D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// TEAM CARD
// =============================================================================

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.team,
    required this.state,
    required this.onEditTeam,
    required this.onEditArea,
    required this.onActivate,
    required this.onDeactivate,
  });

  final CompanyTeam team;
  final CompanyTeamsState state;
  final VoidCallback onEditTeam;
  final VoidCallback onEditArea;
  final VoidCallback onActivate;
  final VoidCallback onDeactivate;

  @override
  Widget build(BuildContext context) {
    final isActive = team.status == CompanyTeamStatus.active;
    final hasArea = team.area != null;

    final isProcessing =
        state.processingTeamId == team.id &&
        (state.isSaving || state.isActivating);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECEFF5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A1A264D),
            blurRadius: 6,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team name + status
          Row(
            children: [
              Expanded(
                child: Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0B1F3B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _TeamStatusBadge(active: isActive),
            ],
          ),

          const SizedBox(height: 10),

          // Operations Manager
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: Color(0xFF0B1F3B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Ops Manager: ${team.operationsManager?.fullName ?? 'Not assigned'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0B1F3B),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Cleaner capacity + progress bar
          Row(
            children: [
              const Icon(
                Icons.layers_outlined,
                size: 16,
                color: Color(0xFF0B1F3B),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 145,
                child: Text(
                  'Cleaners ${team.activeMembersCount} / ${team.maxMembers}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0B1F3B),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: team.maxMembers <= 0
                        ? 0
                        : (team.activeMembersCount / team.maxMembers).clamp(
                            0.0,
                            1.0,
                          ),
                    backgroundColor: const Color(0xFFEEF2F8),
                    color: const Color(0xFF2E9B3E),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),

          const Divider(height: 1, thickness: 1, color: Color(0xFFE3E7EE)),

          const SizedBox(height: 10),

          const Text(
            'PAIRED AREA',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: Color(0xFFF58220),
            ),
          ),

          if (hasArea) ...[
            const SizedBox(height: 5),

            // Area name + zone code
            Row(
              children: [
                Expanded(
                  child: Text(
                    team.area!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0B1F3B),
                    ),
                  ),
                ),
                if ((team.area!.zoneCode ?? '').isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2F8),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      team.area!.zoneCode!,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0B1F3B),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 5),

            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 14,
                  color: Color(0xFF4B5563),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${team.area!.latitude.toStringAsFixed(4)}, '
                    '${team.area!.longitude.toStringAsFixed(4)}'
                    '  ·  r = ${team.area!.radiusKm.toStringAsFixed(1)} km',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 5),

            Text(
              (team.area!.description ?? '').isEmpty
                  ? (team.area!.address ?? '')
                  : team.area!.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                color: Color(0xFF4B5563),
              ),
            ),

            const SizedBox(height: 7),

            _AreaMapPreview(
              height: 82,
              latitude: team.area!.latitude,
              longitude: team.area!.longitude,
              radiusKm: team.area!.radiusKm,
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _TeamCardButton(
                    label: 'Edit Team',
                    onPressed: onEditTeam,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TeamCardButton(
                    label: 'Edit Area',
                    onPressed: onEditArea,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TeamCardButton(
                    label: isProcessing
                        ? '...'
                        : (isActive ? 'Deactivate' : 'Activate'),
                    onPressed: isProcessing
                        ? null
                        : (isActive ? onDeactivate : onActivate),
                    activate: true,
                    active: isActive,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),

            Container(
              height: 64,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2F8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFE3E7EE),
                  width: 1.5,
                  style: BorderStyle.solid,
                ),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'No Area paired yet',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0B1F3B),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '1 Team = 1 Area. Define the service area to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11.5,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _TeamCardButton(
                    label: 'Edit Team',
                    onPressed: onEditTeam,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TeamCardButton(
                    label: 'Define Area',
                    onPressed: onEditArea,
                    highlighted: true,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// TEAM CARD COMPONENTS
// =============================================================================

class _TeamStatusBadge extends StatelessWidget {
  const _TeamStatusBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFE8F5EA) : const Color(0xFFF0F2F5),
        border: Border.all(
          color: active ? const Color(0xFF2E9B3E) : const Color(0xFFA0A7B4),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        active ? 'ACTIVE' : 'INACTIVE (Setup)',
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: active ? const Color(0xFF1E6B2B) : const Color(0xFF4B5563),
        ),
      ),
    );
  }
}

class _TeamCardButton extends StatelessWidget {
  const _TeamCardButton({
    required this.label,
    required this.onPressed,
    this.highlighted = false,
    this.activate = false,
    this.active = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool highlighted;
  final bool activate;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;

    final background = disabled && activate
        ? const Color(0xFFEEF2F8)
        : Colors.white;

    final foreground = disabled && activate
        ? const Color(0xFF8A93A6)
        : highlighted
        ? const Color(0xFFF58220)
        : const Color(0xFF0B1F3B);

    final borderColor = highlighted
        ? const Color(0xFFF58220)
        : const Color(0xFFE3E7EE);

    return SizedBox(
      height: 38,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledForegroundColor: foreground,
          side: BorderSide(
            color: disabled && activate ? const Color(0xFFEEF2F8) : borderColor,
            width: 1.5,
          ),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(19),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// AREA MAP PREVIEW
// =============================================================================

class _AreaMapPreview extends StatelessWidget {
  const _AreaMapPreview({
    required this.height,
    required this.latitude,
    required this.longitude,
    required this.radiusKm,
    this.interactive = false,
  });

  final double height;
  final double latitude;
  final double longitude;
  final double radiusKm;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFE7EDF2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CleanOpsMapPreview(
                key: ValueKey((latitude, longitude, radiusKm)),
                latitude: latitude,
                longitude: longitude,
                radiusKm: radiusKm,
                height: height,
              ),
            ),
          ),
          if (interactive)
            Positioned(
              right: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.open_in_full_rounded,
                      size: 12,
                      color: Color(0xFF0B1F3B),
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Adjust map',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0B1F3B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// CREATE TEAM FORM COMPONENTS
// =============================================================================

class _MembersStepper extends StatelessWidget {
  const _MembersStepper({
    required this.value,
    required this.onChanged,
    this.maxAllowed,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int? maxAllowed;

  @override
  Widget build(BuildContext context) {
    final canIncrement = maxAllowed == null || value < maxAllowed!;
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3E7EE)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Max members',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0B1F3B),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  maxAllowed != null
                      ? 'Up to $maxAllowed allowed by company capacity'
                      : 'Minimum 1 team member',
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    color: Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
          _StepperButton(
            icon: Icons.remove,
            enabled: value > 1,
            onTap: () {
              if (value > 1) onChanged(value - 1);
            },
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0B1F3B),
              ),
            ),
          ),
          _StepperButton(
            icon: Icons.add,
            primary: true,
            enabled: canIncrement,
            onTap: () {
              if (canIncrement) onChanged(value + 1);
            },
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.enabled = true,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: Material(
        color: !enabled
            ? const Color(0xFFF0F2F5)
            : primary
            ? const Color(0xFFF58220)
            : const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Icon(
            icon,
            size: 17,
            color: !enabled
                ? const Color(0xFFA0A7B4)
                : primary
                ? Colors.white
                : const Color(0xFF0B1F3B),
          ),
        ),
      ),
    );
  }
}

class _TeamFormNotice extends StatelessWidget {
  const _TeamFormNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E0),
        border: Border.all(color: const Color(0xFFF5A623), width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: Color(0xFF7A4A00),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: Color(0xFF7A4A00),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoFreeManagerNotice extends StatelessWidget {
  const _NoFreeManagerNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No free Operations Manager',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0B1F3B),
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Only ACTIVE Operations Managers without a team can lead a new team. Approve a pending one in Staff.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              height: 1.4,
              color: Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SHEET / FORM COMMON COMPONENTS
// =============================================================================

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 60,
        height: 5,
        decoration: BoxDecoration(
          color: const Color(0xFFE3E7EE),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0B1F3B),
            ),
          ),
        ),
        InkWell(
          onTap: onClose,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: Color(0xFFEEF2F8),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Color(0xFF0B1F3B),
            ),
          ),
        ),
      ],
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: Color(0xFF4B5563),
      ),
    );
  }
}

class _CoordinateChip extends StatelessWidget {
  const _CoordinateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0B1F3B),
        ),
      ),
    );
  }
}

class _InlineValidationError extends StatelessWidget {
  const _InlineValidationError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        color: Color(0xFFE5484D),
      ),
    );
  }
}

InputDecoration _teamInputDecoration({
  required String hint,
  bool focused = false,
  EdgeInsetsGeometry? contentPadding,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontSize: 14,
      color: Color(0xFF8A93A6),
    ),
    filled: true,
    fillColor: Colors.white,
    contentPadding:
        contentPadding ??
        const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Color(0xFFE3E7EE)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(
        color: focused ? const Color(0xFFF58220) : const Color(0xFFE3E7EE),
        width: focused ? 2 : 1,
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Color(0xFFF58220), width: 2),
    ),
  );
}

class _OutlinedPrimaryButton extends StatelessWidget {
  const _OutlinedPrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0B1F44),
          side: const BorderSide(color: Color(0xFFF58220), width: 2),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(29),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFF58220),
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}

class _OutlinedSecondaryButton extends StatelessWidget {
  const _OutlinedSecondaryButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0B1F3B),
          side: const BorderSide(color: Color(0xFFE3E7EE), width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(27),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// EMPTY / ERROR / CONFLICT / LOADING STATES
// =============================================================================

class _StateConflictBanner extends StatelessWidget {
  const _StateConflictBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        border: Border.all(color: const Color(0xFFE5484D), width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: Color(0xFFE5484D),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cannot activate team yet',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE5484D),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8A1F17),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: onDismiss,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Color(0xFF8A1F17),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTeamsCard extends StatelessWidget {
  const _EmptyTeamsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 230,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECEFF5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A1A264D),
            blurRadius: 6,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF4E8),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.groups_outlined,
              size: 28,
              color: Color(0xFFF58220),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No teams yet',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0B1F3B),
            ),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Create a Team, pair it with a service Area and activate it to start receiving waste reports.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                height: 1.45,
                color: Color(0xFF4B5563),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamsLoadingView extends StatelessWidget {
  const _TeamsLoadingView();

  @override
  Widget build(BuildContext context) {
    Widget skeleton({required double height, double? width}) {
      return Container(
        width: width ?? double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFE9EDF3),
          borderRadius: BorderRadius.circular(16),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        const _TeamsHeader(),
        const SizedBox(height: 24),
        skeleton(height: 48),
        const SizedBox(height: 16),
        skeleton(height: 340),
        const SizedBox(height: 14),
        skeleton(height: 262),
      ],
    );
  }
}

class _TeamsErrorView extends StatelessWidget {
  const _TeamsErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: Color(0xFFE5484D),
              size: 44,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: Color(0xFF4B5563),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF58220),
                foregroundColor: Colors.white,
              ),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
