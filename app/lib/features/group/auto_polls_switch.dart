import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// "Her gün otomatik aç": whether the group's polls open by themselves
/// (design boards 116/118). Off, admins open them by hand.
class AutoPollsSwitch extends StatelessWidget {
  const AutoPollsSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.card = true,
  });

  final bool value;

  /// Null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Draws its own card; false inside a card that has one.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GroupSwitchRow(
      label: l10n.autoPollsLabel,
      hint: value ? l10n.autoPollsOnHint : l10n.autoPollsOffHint,
      value: value,
      onChanged: onChanged,
      card: card,
    );
  }
}

/// A group setting that is on or off, with a line saying what that means.
class GroupSwitchRow extends StatelessWidget {
  const GroupSwitchRow({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
    this.card = true,
  });

  final String label, hint;
  final bool value;

  /// Null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Draws its own card; false inside a card that has one.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final change = onChanged;
    final row = Semantics(
      toggled: value,
      enabled: change != null,
      child: InkWell(
        onTap: change == null ? null : () => change(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hint,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ExcludeSemantics(
                  child: Switch(
                    value: value,
                    onChanged: change,
                    activeTrackColor: c.accent,
                    inactiveTrackColor: c.border2,
                    thumbColor: const WidgetStatePropertyAll(Colors.white),
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!card) return row;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(type: MaterialType.transparency, child: row),
    );
  }
}

/// The note under the switch when it's off, in group creation (board 118).
class ManualPollsNote extends StatelessWidget {
  const ManualPollsNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: c.ink2),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppLocalizations.of(context).manualPollsCreateNote,
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
