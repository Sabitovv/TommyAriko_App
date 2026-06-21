import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.radius = 12,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ArikoColors.border),
        boxShadow: [
          BoxShadow(
            color: ArikoColors.deepInk.withValues(alpha: .055),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: -12,
          ),
        ],
      ),
      child: child,
    );
  }
}

class BlueGradientPanel extends StatelessWidget {
  const BlueGradientPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ArikoColors.deepInk, ArikoColors.primaryDark, ArikoColors.primary],
        ),
        border: Border.all(color: ArikoColors.accentDark.withValues(alpha: .18)),
        boxShadow: [
          BoxShadow(
            color: ArikoColors.primaryDark.withValues(alpha: .24),
            blurRadius: 28,
            offset: const Offset(0, 16),
            spreadRadius: -16,
          ),
        ],
      ),
      child: child,
    );
  }
}

class ChipPill extends StatelessWidget {
  const ChipPill({
    super.key,
    required this.label,
    this.selected = false,
    this.icon,
  });

  final String label;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? ArikoColors.primaryDark : ArikoColors.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? ArikoColors.accentDark.withValues(alpha: .35) : ArikoColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: selected ? Colors.white : ArikoColors.primary),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : ArikoColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
      ],
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final WarrantyStatus status;

  @override
  Widget build(BuildContext context) {
    final config = switch (status) {
      WarrantyStatus.submitted => ('Новая', Icons.schedule_rounded, const Color(0xFFFFFBEB), ArikoColors.warning),
      WarrantyStatus.review => ('На проверке', Icons.manage_search_rounded, const Color(0xFFEFF6FF), ArikoColors.info),
      WarrantyStatus.approved => ('Гарантия активна', Icons.verified_rounded, const Color(0xFFF0FDF4), ArikoColors.success),
      WarrantyStatus.rejected => ('Отклонено', Icons.error_rounded, const Color(0xFFFEF2F2), ArikoColors.error),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: config.$3,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: config.$4.withValues(alpha: .18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(config.$2, color: config.$4, size: 15),
          const SizedBox(width: 6),
          Text(config.$1, style: TextStyle(color: config.$4, fontSize: 12, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = ArikoColors.primary,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 10),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class TimelineStep extends StatelessWidget {
  const TimelineStep({
    super.key,
    required this.index,
    required this.title,
    required this.subtitle,
    required this.state,
  });

  final int index;
  final String title;
  final String subtitle;
  final StepVisualState state;

  @override
  Widget build(BuildContext context) {
    final active = state == StepVisualState.active;
    final done = state == StepVisualState.done;
    final color = done ? ArikoColors.success : active ? ArikoColors.primary : ArikoColors.border;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: done || active ? color : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: color),
          ),
          child: Center(
            child: done
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 17)
                : Text(
                    '$index',
                    style: TextStyle(
                      color: active ? Colors.white : ArikoColors.muted,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum StepVisualState { idle, active, done }

class PrimaryActionBar extends StatelessWidget {
  const PrimaryActionBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondaryLabel,
    this.onSecondary,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ArikoColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (secondaryLabel != null) ...[
              Expanded(
                child: OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: isLoading ? null : onPressed,
                child: isLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.3, color: Colors.white))
                    : Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(icon, color: ArikoColors.primary, size: 38),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(text, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class InlineAlert extends StatelessWidget {
  const InlineAlert({
    super.key,
    required this.text,
    this.kind = AlertKind.info,
  });

  final String text;
  final AlertKind kind;

  @override
  Widget build(BuildContext context) {
    final color = switch (kind) {
      AlertKind.info => ArikoColors.info,
      AlertKind.warning => ArikoColors.warning,
      AlertKind.error => ArikoColors.error,
      AlertKind.success => ArikoColors.success,
    };
    final bg = switch (kind) {
      AlertKind.info => const Color(0xFFEFF6FF),
      AlertKind.warning => const Color(0xFFFFFBEB),
      AlertKind.error => const Color(0xFFFEF2F2),
      AlertKind.success => const Color(0xFFF0FDF4),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_rounded, color: color, size: 18),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, height: 1.35))),
        ],
      ),
    );
  }
}

enum AlertKind { info, warning, error, success }
