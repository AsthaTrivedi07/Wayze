import 'package:flutter/material.dart';

/// Professional route input section for government UI
class RouteInputSection
    extends
        StatelessWidget {
  final String? sourceLocationText;
  final String? destinationText;
  final bool isLoadingSource;
  final bool isLoadingRoute;
  final bool useGpsSource;
  final VoidCallback onToggleSourceMode;
  final VoidCallback onSelectDestination;
  final VoidCallback? onGenerateRoute;

  const RouteInputSection({
    super.key,
    this.sourceLocationText,
    this.destinationText,
    required this.isLoadingSource,
    required this.isLoadingRoute,
    required this.useGpsSource,
    required this.onToggleSourceMode,
    required this.onSelectDestination,
    this.onGenerateRoute,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ROUTE CONFIGURATION',
              style:
                  Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
            ),
            const SizedBox(
              height: 24,
            ),

            // Source Input
            _buildInputField(
              context,
              'SOURCE LOCATION',
              sourceLocationText ??
                  'Select source location',
              useGpsSource
                  ? Icons.gps_fixed
                  : Icons.location_on,
              isLoadingSource,
              onToggleSourceMode,
            ),

            const SizedBox(
              height: 24,
            ),

            // Destination Input
            _buildInputField(
              context,
              'DESTINATION LOCATION',
              destinationText ??
                  'Select destination location',
              Icons.location_on,
              false,
              onSelectDestination,
            ),

            const SizedBox(
              height: 32,
            ),

            // Generate Route Button
            _buildGenerateButton(
              context,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField(
    BuildContext context,
    String label,
    String text,
    IconData icon,
    bool isLoading,
    VoidCallback onTap,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style:
              Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(
                color: const Color(
                  0xFFB0BEC5,
                ),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
        ),
        const SizedBox(
          height: 8,
        ),
        InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(
              16,
            ),
            decoration: BoxDecoration(
              color: const Color(
                0xFF1A2332,
              ),
              border: Border.all(
                color: const Color(
                  0xFF37474F,
                ),
              ),
              borderRadius: BorderRadius.circular(
                8,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: const Color(
                    0xFF00BCD4,
                  ),
                  size: 20,
                ),
                const SizedBox(
                  width: 12,
                ),
                Expanded(
                  child: Text(
                    isLoading
                        ? 'Acquiring coordinates...'
                        : text,
                    style:
                        Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(
                          color:
                              (text.contains(
                                    'Select',
                                  ) &&
                                  !isLoading)
                              ? const Color(
                                  0xFF78909C,
                                )
                              : const Color(
                                  0xFFE8EAF6,
                                ),
                        ),
                  ),
                ),
                if (isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<
                            Color
                          >(
                            Color(
                              0xFF00BCD4,
                            ),
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGenerateButton(
    BuildContext context,
  ) {
    final isEnabled =
        onGenerateRoute !=
            null &&
        !isLoadingRoute;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: isEnabled
            ? onGenerateRoute
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled
              ? const Color(
                  0xFF00BCD4,
                )
              : const Color(
                  0xFF37474F,
                ),
          disabledBackgroundColor: const Color(
            0xFF37474F,
          ),
        ),
        child: isLoadingRoute
            ? const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<
                            Color
                          >(
                            Colors.white,
                          ),
                    ),
                  ),
                  SizedBox(
                    width: 12,
                  ),
                  Text(
                    'GENERATING ROUTE...',
                  ),
                ],
              )
            : const Text(
                'GENERATE ROUTE',
              ),
      ),
    );
  }
}
