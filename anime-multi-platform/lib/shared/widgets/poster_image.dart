import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

class PosterImage extends StatelessWidget {
  const PosterImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final Uri? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final placeholder = _PosterPlaceholder(width: width, height: height);

    final imageUrl = url;
    if (imageUrl == null) {
      return ClipRRect(borderRadius: borderRadius, child: placeholder);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: CachedNetworkImage(
        imageUrl: imageUrl.toString(),
        fit: fit,
        width: width,
        height: height,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (context, url) => placeholder,
        errorWidget: (context, url, error) => _PosterPlaceholder(
          width: width,
          height: height,
          icon: Icons.broken_image_outlined,
        ),
      ),
    );
  }
}

class _PosterPlaceholder extends StatelessWidget {
  const _PosterPlaceholder({
    this.width,
    this.height,
    this.icon = Icons.movie_outlined,
  });

  final double? width;
  final double? height;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: context.palette.surfaceElevated,
      alignment: Alignment.center,
      child: Icon(icon, color: context.palette.textSecondary, size: 34),
    );
  }
}
