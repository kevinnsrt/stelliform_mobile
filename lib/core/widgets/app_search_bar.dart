import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';

/// Soft borderless search input (`radius: 14`, fill `#F1F3F9`) with magnifying
/// glass prefix, clear action, and optional right filter trigger.
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    this.fieldKey,
    this.controller,
    this.hintText = 'Cari data...',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onFilterTap,
    this.filterTooltip = 'Filter data',
    this.trailingAction,
  });

  final Key? fieldKey;
  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final VoidCallback? onFilterTap;
  final String filterTooltip;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final hasText = controller?.text.isNotEmpty ?? false;

    return Row(
      children: [
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: palette.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              filled: true,
              fillColor: palette.searchFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 20,
                color: palette.textSecondary,
              ),
              suffixIcon: trailingAction ??
                  (hasText && onClear != null
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                          onPressed: onClear,
                        )
                      : null),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: palette.primary, width: 1.5),
              ),
            ),
          ),
        ),
        if (onFilterTap != null) ...[
          const SizedBox(width: 10),
          Material(
            color: palette.searchFill,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onFilterTap,
              borderRadius: BorderRadius.circular(14),
              child: Tooltip(
                message: filterTooltip,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: palette.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
