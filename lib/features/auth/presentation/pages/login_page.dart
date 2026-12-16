import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/fitness_components.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({
    required this.isAuthenticating,
    required this.message,
    required this.onAuthenticate,
    super.key,
  });

  final bool isAuthenticating;
  final String? message;
  final VoidCallback onAuthenticate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: _LoginBackgroundShape()),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.directions_run_rounded,
                          size: 104,
                          color: AppColors.solar,
                        ),
                        const SizedBox(height: 30),
                        Text(
                          'Fitness Tracker',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 10),
                        Text.rich(
                          TextSpan(
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontSize: 10, letterSpacing: 1),
                            children: const [
                              TextSpan(
                                text: 'ENTRENAMIENTO',
                                style: TextStyle(color: AppColors.primary),
                              ),
                              TextSpan(
                                text: ' · ',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                              TextSpan(
                                text: 'MOVIMIENTO',
                                style: TextStyle(color: AppColors.sky),
                              ),
                              TextSpan(
                                text: ' · ',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                              TextSpan(
                                text: 'RITMO',
                                style: TextStyle(color: AppColors.rose),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (isAuthenticating) ...[
                          const SizedBox(height: 26),
                          const CircularProgressIndicator(color: AppColors.sky),
                        ],
                        if (message != null) ...[
                          const SizedBox(height: 20),
                          Text(
                            message!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.danger),
                          ),
                        ],
                        const SizedBox(height: 34),
                        _BiometricButton(
                          isLoading: isAuthenticating,
                          onPressed: isAuthenticating ? null : onAuthenticate,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BiometricButton extends StatelessWidget {
  const _BiometricButton({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.solar,
          foregroundColor: AppColors.background,
          disabledBackgroundColor: AppColors.solar.withValues(alpha: 0.65),
          disabledForegroundColor: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: isLoading
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.background,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fingerprint_rounded, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    'Iniciar con huella',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: AppColors.background),
                  ),
                ],
              ),
      ),
    );
  }
}

class _LoginBackgroundShape extends StatelessWidget {
  const _LoginBackgroundShape();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -150,
          right: -135,
          child: Transform.rotate(
            angle: -0.42,
            child: Container(
              width: 250,
              height: 430,
              decoration: BoxDecoration(
                color: AppColors.roseSurface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(48),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
