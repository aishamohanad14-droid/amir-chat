import 'package:flutter/material.dart';

abstract final class AmirColors {
  static const background = Color(0xFF0F0F12);
  static const surface = Color(0xFF1A1A20);
  static const elevated = Color(0xFF24242B);
  static const gold = Color(0xFFF5A623);
  static const goldLight = Color(0xFFFFD27A);
  static const goldSoft = Color(0xFFD48806);
  static const amberDark = goldSoft;
  static const orange = Color(0xFFD48806);
  static const purple = Color(0xFF9B5DE5);
  static const rose = Color(0xFFE879A9);
  static const blue = Color(0xFF5B9DFF);
  static const vipGreen = Color(0xFF45C89A);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFFA1A1AA);
  static const textMuted = Color(0xFF71717A);
  static const line = Color(0x33F59E0B);
  static const goldBorder = line;
  static const goldGlowShadow = Color(0x4DF59E0B);
  static const orangeGlowShadow = Color(0x4DEA580C);
  static const green = Color(0xFF60C69A);
  static const red = Color(0xFFE47779);

  static const roomGradient = LinearGradient(
    colors: [Color(0xFF32200E), Color(0xFF1B1815), surface],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const goldGradient = LinearGradient(
    colors: [Color(0xFFF5A623), Color(0xFFD48806)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const orangeGradient = LinearGradient(
    colors: [Color(0xFFFFC35A), Color(0xFFD48806)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const vipCardGradient = LinearGradient(
    colors: [Color(0xFF3A203C), surface],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
}

abstract final class AmirSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;
  static const section = 30.0;
}

abstract final class AmirRadius {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const pill = 100.0;
}

abstract final class AmirMotion {
  static const short = Duration(milliseconds: 180);
  static const standard = Duration(milliseconds: 280);
}

abstract final class AmirIconSize {
  static const sm = 16.0;
  static const md = 20.0;
  static const lg = 26.0;
  static const hero = 32.0;
}

abstract final class AmirControlSize {
  static const buttonHeight = 48.0;
  static const navigationHeight = 68.0;
  static const avatar = 46.0;
}

abstract final class AmirElevation {
  static const card = BoxShadow(
    color: Color(0x33000000),
    blurRadius: 18,
    offset: Offset(0, 8),
  );
  static const glow = BoxShadow(
    color: AmirColors.goldGlowShadow,
    blurRadius: 18,
    spreadRadius: 2,
  );
  static const orangeGlow = BoxShadow(
    color: AmirColors.orangeGlowShadow,
    blurRadius: 16,
    offset: Offset(0, 4),
  );
}
