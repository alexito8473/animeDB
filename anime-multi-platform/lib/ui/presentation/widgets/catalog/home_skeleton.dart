import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Esqueleto de carga del inicio con la misma silueta que el contenido real.
class HomeSkeleton extends StatefulWidget {
  const HomeSkeleton({super.key});

  @override
  State<HomeSkeleton> createState() => _HomeSkeletonState();
}

class _HomeSkeletonState extends State<HomeSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final horizontal = wide ? 40.0 : 18.0;
    final heroHeight = width < 600 ? 340.0 : (width < 1100 ? 410.0 : 480.0);
    final cardWidth = wide ? 164.0 : 130.0;
    final cardHeight = cardWidth * 1.5 + 66;

    final base = Color.lerp(palette.surface, palette.surfaceElevated, 0.5)!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final opacity = 0.55 + (_controller.value * 0.35);
        return Opacity(opacity: opacity, child: child);
      },
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: heroHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: base),
                Positioned(
                  left: horizontal,
                  right: horizontal,
                  bottom: 54,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bone(width: 140, height: 22, radius: 999, color: base),
                      const SizedBox(height: 14),
                      _Bone(
                        width: wide ? 460 : 230,
                        height: wide ? 42 : 30,
                        radius: 6,
                        color: base,
                      ),
                      const SizedBox(height: 10),
                      _Bone(
                        width: wide ? 320 : 170,
                        height: wide ? 42 : 30,
                        radius: 6,
                        color: base,
                      ),
                      const SizedBox(height: 18),
                      _Bone(
                        width: wide ? 180 : 140,
                        height: 14,
                        radius: 999,
                        color: base,
                      ),
                      const SizedBox(height: 14),
                      _Bone(
                        width: wide ? 420 : 200,
                        height: 12,
                        radius: 999,
                        color: base,
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          _Bone(width: 130, height: 42, radius: 6, color: base),
                          const SizedBox(width: 10),
                          _Bone(width: 150, height: 42, radius: 6, color: base),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 0),
            child: _Bone(
              width: double.infinity,
              height: 92,
              radius: 14,
              color: base,
            ),
          ),
          for (var row = 0; row < 3; row++) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(horizontal, 32, horizontal, 14),
              child: Row(
                children: [
                  _Bone(width: 4, height: 22, radius: 2, color: base),
                  const SizedBox(width: 10),
                  _Bone(width: 180, height: 22, radius: 4, color: base),
                ],
              ),
            ),
            SizedBox(
              height: cardHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                itemCount: wide ? 7 : 4,
                separatorBuilder: (context, index) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  return SizedBox(
                    width: cardWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bone(
                          width: cardWidth,
                          height: cardWidth * 1.5,
                          radius: 8,
                          color: base,
                        ),
                        const SizedBox(height: 9),
                        _Bone(
                          width: cardWidth * 0.82,
                          height: 12,
                          radius: 4,
                          color: base,
                        ),
                        const SizedBox(height: 6),
                        _Bone(
                          width: cardWidth * 0.5,
                          height: 10,
                          radius: 4,
                          color: base,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({
    required this.width,
    required this.height,
    required this.radius,
    required this.color,
  });

  final double width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
