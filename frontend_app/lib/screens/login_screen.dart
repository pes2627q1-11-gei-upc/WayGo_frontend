import 'package:flutter/material.dart';

import 'map_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _showPassword = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);
    const inputBg = Color(0xFFECEAEF);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 8.0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),

                  // Title
                  const Text(
                    'Iniciar Sesión',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontFamily: 'Lexend',
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Subtitle
                  const Text(
                    'Utiliza tu cuenta de WayGo',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontFamily: 'Inter',
                      color: grayText,
                    ),
                  ),

                  const SizedBox(height: 36),

                  // Correo electrónico label
                  const Text(
                    'Correo electrónico',
                    style: TextStyle(
                      fontSize: 16,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Correo field
                  Container(
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                      border: const Border(
                        bottom: BorderSide(color: accentGreen, width: 2),
                      ),
                    ),
                    child: TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        color: Colors.black,
                      ),
                      decoration: InputDecoration(
                        hintText: 'alex.martin@email.com',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          color: Colors.grey.shade400,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Helper text
                  const Text(
                    'Usa un correo al que tengas acceso.',
                    style: TextStyle(
                      fontSize: 13,
                      fontFamily: 'Inter',
                      color: grayText,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Contraseña label
                  const Text(
                    'Contraseña',
                    style: TextStyle(
                      fontSize: 16,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Contraseña field
                  Container(
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                      border: const Border(
                        bottom: BorderSide(color: accentGreen, width: 2),
                      ),
                    ),
                    child: TextField(
                      controller: _passwordController,
                      obscureText: !_showPassword,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        color: Colors.black,
                      ),
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          color: Colors.grey.shade400,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Checkbox Mostrar contraseña
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _showPassword,
                          activeColor: primaryGreen,
                          side: const BorderSide(color: grayText, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (value) {
                            setState(() {
                              _showPassword = value ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _showPassword = !_showPassword;
                          });
                        },
                        child: const Text(
                          'Mostrar contraseña',
                          style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'Inter',
                            color: grayText,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // Continuar button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () {
                        // Acceso provisional mientras no existe autenticación.
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MapScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Continuar',
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),
                  const Text(
                    'Acceso de demostración: aún no se comprueban las credenciales.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: grayText),
                  ),

                  const SizedBox(height: 24),

                  // Divider "o"
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 1,
                          color: Colors.grey.shade300,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12.0),
                        child: Text(
                          'o',
                          style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'Inter',
                            color: grayText,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Continuar con Google button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () {
                        // Acción de Google Sign-In
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEEEEEE),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const GoogleLogoIcon(size: 20),
                          const SizedBox(width: 10),
                          const Text(
                            'Continuar con Google',
                            style: TextStyle(
                              fontSize: 16,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Register prompt link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '¿No tienes cuenta? ',
                        style: TextStyle(
                          fontSize: 14,
                          fontFamily: 'Inter',
                          color: grayText,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const RegisterScreen(),
                            ),
                          );
                        },
                        child: const Text(
                          'Crear cuenta',
                          style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dynamic Google "G" logo painted cleanly without requiring asset images or extra packages.
class GoogleLogoIcon extends StatelessWidget {
  final double size;

  const GoogleLogoIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(size, size), painter: _GoogleLogoPainter());
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset center = Offset(w / 2, h / 2);
    final double outerRadius = w / 2;
    final double innerRadius = w * 0.28;

    final Paint paint = Paint()..style = PaintingStyle.fill;

    // 1. Blue arc (right arm & bar)
    paint.color = const Color(0xFF4285F4);
    final Path bluePath = Path();
    bluePath.moveTo(center.dx, center.dy);
    bluePath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      -0.52,
      1.25,
      false,
    );
    bluePath.close();
    canvas.drawPath(bluePath, paint);

    // Blue horizontal bar
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - (outerRadius - innerRadius) / 2,
        w,
        center.dy + (outerRadius - innerRadius) / 2,
      ),
      paint,
    );

    // 2. Green arc (bottom)
    paint.color = const Color(0xFF34A853);
    final Path greenPath = Path();
    greenPath.moveTo(center.dx, center.dy);
    greenPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      0.73,
      1.35,
      false,
    );
    greenPath.close();
    canvas.drawPath(greenPath, paint);

    // 3. Yellow arc (left/bottom-left)
    paint.color = const Color(0xFFFBBC05);
    final Path yellowPath = Path();
    yellowPath.moveTo(center.dx, center.dy);
    yellowPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      2.08,
      1.15,
      false,
    );
    yellowPath.close();
    canvas.drawPath(yellowPath, paint);

    // 4. Red arc (top)
    paint.color = const Color(0xFFEA4335);
    final Path redPath = Path();
    redPath.moveTo(center.dx, center.dy);
    redPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      3.23,
      1.25,
      false,
    );
    redPath.close();
    canvas.drawPath(redPath, paint);

    // Inner white circle to create G donut hole
    paint.color = Colors.white;
    canvas.drawCircle(center, innerRadius, paint);

    // White cutout box for Google G right arm notch
    final Rect cutout = Rect.fromLTRB(
      center.dx,
      center.dy - (outerRadius - innerRadius) / 2,
      center.dx + innerRadius + 1,
      center.dy - (outerRadius) / 2,
    );
    canvas.drawRect(cutout, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
