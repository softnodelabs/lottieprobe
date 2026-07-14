import 'package:flutter/material.dart';

final class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.isDragActive});

  final bool isDragActive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Área para abrir uma animação Lottie',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDragActive
                    ? Icons.file_download_done_rounded
                    : Icons.animation_rounded,
                size: 58,
                color: colors.primary,
              ),
              const SizedBox(height: 20),
              Text(
                isDragActive ? 'Solte para abrir' : 'Arraste uma animação aqui',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Arquivos .json e .lottie, até 100 MiB',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
