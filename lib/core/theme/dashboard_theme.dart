import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class DashboardTheme {
  static const background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF070D28), Color(0xFF172451)],
    stops: [0, 0.75],
  );
  static const green = Color(0xFF00CD71);
  static const greenLight = Color(0xFF22EA80);
  static const location = Color(0xFF28E7B5);
  static const muted = Color(0xFF8E9CB8);
  static const halo = Color(0xFF1E7A58);
  static const glow = Color(0x8800E07A);

  // Tombol absen: check-in hijau, check-out merah, selesai abu-abu.
  static const red = Color(0xFFE5484D);
  static const redLight = Color(0xFFFF6B6E);
  static const redHalo = Color(0xFF7A1E26);
  static const redGlow = Color(0x88E5484D);
  static const grey = Color(0xFF8A94A6);
  static const greyLight = Color(0xFFA9B1C1);
  static const greyHalo = Color(0xFF3A4152);
  static const greyGlow = Color(0x448A94A6);
  static const white = AppColors.onPrimary;
  static const ink = Color(0xFF0B1435);
  static const divider = Color(0xFF2C3A62);
  static const clock = TextStyle(
    fontSize: 64,
    height: 1,
    fontWeight: FontWeight.w700,
    letterSpacing: -2,
  );
  static const date = TextStyle(
    fontSize: AppFontSize.body,
    height: 1.3,
    color: muted,
  );
  static const shift = TextStyle(
    fontSize: AppFontSize.caption,
    height: 1,
    color: ink,
  );
  static const checkIn = TextStyle(
    fontSize: AppFontSize.body,
    fontWeight: FontWeight.w700,
    color: white,
  );
  static const hint = TextStyle(fontSize: AppFontSize.caption, color: muted);
  static const locationLabel = TextStyle(
    fontSize: AppFontSize.caption,
    color: location,
  );
  static const value = TextStyle(
    fontSize: AppFontSize.heading,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );
  static const metricLabel = TextStyle(
    fontSize: AppFontSize.caption,
    color: muted,
  );
  static const greeting = TextStyle(
    fontSize: AppFontSize.body,
    fontWeight: FontWeight.w600,
  );
  static const company = TextStyle(
    fontSize: AppFontSize.micro,
    height: 1.2,
    color: muted,
  );
  static const initials = TextStyle(
    fontSize: AppFontSize.caption,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const buttonRadius = BorderRadius.all(Radius.circular(22));
  static const frameRadius = BorderRadius.all(Radius.circular(30));
  static const logoRadius = BorderRadius.all(Radius.circular(8));

  // Sheet "Semua Layanan"
  static const servicesSheet = [Color(0xFF26346A), Color(0xFF1A2552)];
  static const servicesHandle = Color(0x80FFFFFF);
  static const servicesBorder = Color(0x26FFFFFF);
  static const servicesSearchFill = Color(0x14FFFFFF);
  static const servicesGridFill = Color(0x0FFFFFFF);
  static const servicesIconFill = Color(0x1FFFFFFF);
  static const servicesRadius = BorderRadius.all(Radius.circular(14));
  static const servicesLabel = TextStyle(
    fontSize: AppFontSize.micro + 1,
    height: 1.2,
    fontWeight: FontWeight.w400,
  );
  static const servicesTitle = TextStyle(
    fontSize: AppFontSize.heading,
    fontWeight: FontWeight.w700,
  );
}
