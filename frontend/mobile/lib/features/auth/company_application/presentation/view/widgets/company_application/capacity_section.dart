
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';


class CapacitySection extends StatelessWidget {
  const CapacitySection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyApplicationCubit, CompanyApplicationState>(
      builder: (context, state) {
        final cubit = context.read<CompanyApplicationCubit>();
        final enabled = state.status != CompanyApplicationStatus.submitting;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'CAPACITY (MINIMUM 1 EACH)',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                color: Color(0xFFF58220),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),

            const SizedBox(height: 12),

            _CapacityCounter(
              title: 'Max Operations Managers',
              value: state.maxOperationsManagers,
              enabled: enabled,
              onChanged: cubit.updateMaxOperationsManagers,
            ),

            const SizedBox(height: 10),

            _CapacityCounter(
              title: 'Max Team Members',
              value: state.maxTeamMembers,
              enabled: enabled,
              onChanged: cubit.updateMaxTeamMembers,
            ),
          ],
        );
      },
    );
  }
}

class _CapacityCounter extends StatelessWidget {
  const _CapacityCounter({
    required this.title,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final canDecrease = enabled && value > 1;

    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFECEFF5),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A1A264D),
            blurRadius: 6,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0B1F3B),
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Min 1',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11.5,
                    color: Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),

          _CounterButton(
            label: '−',
            enabled: canDecrease,
            onTap: () => onChanged(value - 1),
          ),

          SizedBox(
            width: 52,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0B1F3B),
              ),
            ),
          ),

          _CounterButton(
            label: '+',
            enabled: enabled,
            onTap: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled
        ? const Color(0xFFF58220)
        : const Color(0xFFC0C7D2);

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: enabled
                ? const Color(0xFFF58220)
                : const Color(0xFFD5DAE3),
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}
