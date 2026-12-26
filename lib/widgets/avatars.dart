import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/theme/app_colors.dart';

/// App Avatar (Initials Fallback with elegant color backgrounds)
class AppAvatar extends StatelessWidget {
  final String? photoUrl;
  final String fullName;
  final double radius;

  const AppAvatar({
    super.key,
    required this.photoUrl,
    required this.fullName,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final initials = fullName.isNotEmpty
        ? fullName
              .trim()
              .split(RegExp(r'\s+'))
              .map((e) => e[0].toUpperCase())
              .take(2)
              .join()
        : '?';

    if ((initials == 'PA' ||
            fullName == 'PolyClean Administrator' ||
            fullName == 'PolyClean Admin') &&
        (photoUrl == null || photoUrl!.trim().isEmpty)) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white,
        child: Padding(
          padding: EdgeInsets.all(radius * 0.18),
          child: SvgPicture.asset(
            'assets/logo/polyclean_icon.svg',
            width: radius * 1.64,
            height: radius * 1.64,
          ),
        ),
      );
    }

    final Color avatarBgColor = _getAvatarColor(fullName);

    if (photoUrl != null && photoUrl!.trim().isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(photoUrl!),
        backgroundColor: avatarBgColor.withOpacity(0.1),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: avatarBgColor,
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }

  Color _getAvatarColor(String name) {
    if (name.isEmpty) return AppColors.primary;
    final int hash = name.codeUnits.fold(0, (prev, element) => prev + element);
    final List<Color> colors = [
      AppColors.primary,
      AppColors.primaryLight,
      AppColors.accentPurple,
      const Color(0xFFEC4899), // Pink
      AppColors.warning,
      AppColors.success,
      AppColors.info,
    ];
    return colors[hash % colors.length];
  }
}
