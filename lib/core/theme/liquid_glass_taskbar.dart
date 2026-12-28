import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LiquidGlassTaskbarItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const LiquidGlassTaskbarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class LiquidGlassTaskbar extends StatelessWidget {
  final int currentIndex;
  final List<LiquidGlassTaskbarItem> items;
  final ValueChanged<int> onTap;
  final double height;
  final double blur;
  final EdgeInsetsGeometry margin;

  const LiquidGlassTaskbar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
    this.height = 62,
    this.blur = 12,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final safeIndex = currentIndex.clamp(0, items.length - 1);
    final safeBlur = blur.clamp(0.0, 14.0);
    const pillRadius = BorderRadius.all(Radius.circular(999));

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: margin,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: pillRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.09),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: pillRadius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: safeBlur, sigmaY: safeBlur),
                child: Container(
                  height: height,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: pillRadius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDark
                          ? [
                              Colors.white.withValues(alpha: 0.17),
                              Colors.white.withValues(alpha: 0.07),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.84),
                              Colors.white.withValues(alpha: 0.56),
                            ],
                    ),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.22)
                          : Colors.white.withValues(alpha: 0.94),
                      width: 1.0,
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final itemWidth = constraints.maxWidth / items.length;
                      return Stack(
                        children: [
                          // Giọt kính trượt theo tab đang chọn
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            left: safeIndex * itemWidth,
                            top: 0,
                            bottom: 0,
                            width: itemWidth,
                            child: RepaintBoundary(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: pillRadius,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: isDark
                                        ? [
                                            Colors.white
                                                .withValues(alpha: 0.25),
                                            scheme.primary
                                                .withValues(alpha: 0.22),
                                          ]
                                        : [
                                            Colors.white
                                                .withValues(alpha: 0.96),
                                            scheme.primary
                                                .withValues(alpha: 0.14),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.28)
                                        : Colors.white.withValues(alpha: 0.96),
                                    width: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(items.length, (i) {
                              final item = items[i];
                              final selected = i == safeIndex;
                              final color = selected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant;
                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (i != safeIndex) {
                                      HapticFeedback.selectionClick();
                                    }
                                    onTap(i);
                                  },
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedScale(
                                          scale: selected ? 1.06 : 1.0,
                                          duration:
                                              const Duration(milliseconds: 180),
                                          curve: Curves.easeOutCubic,
                                          child: Icon(
                                            selected
                                                ? item.selectedIcon
                                                : item.icon,
                                            size: 21,
                                            color: color,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            height: 1.15,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
