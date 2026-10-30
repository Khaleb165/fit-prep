import 'package:flutter/material.dart';

class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.isBusy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final enabled = !isBusy && onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      liveRegion: isBusy,
      label: isBusy ? '$label, in progress' : label,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(minimumSize: const Size(48, 48)),
        child: ExcludeSemantics(
          child: isBusy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
