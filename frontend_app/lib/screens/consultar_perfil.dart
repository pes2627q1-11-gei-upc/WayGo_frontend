import 'package:flutter/material.dart';

class ConsultarPerfil extends StatelessWidget {
  const ConsultarPerfil({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 10),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 38,
                        height: 57,
                      ),
                    ),
                    Text(
                      'Way',
                      style: TextStyle(
                        fontSize: 24,
                        fontFamily: 'Lexend',
                        fontWeight: FontWeight.bold,
                        color: primaryGreen,
                      ),
                    ),
                    Text(
                      'Go',
                      style: TextStyle(
                        fontSize: 24,
                        fontFamily: 'Lexend',
                        fontWeight: FontWeight.bold,
                        color: accentGreen,
                      ),
                    ),
                    Spacer(),
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.black12, width: 1.5),
                      ),
                      child: IconButton(
                        onPressed: () {
                          // Abrir notificaciones
                        },
                        icon: const Icon(
                          Icons.notifications_none,
                          color: Color.fromRGBO(23, 76, 58, 1),
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.account_circle, size: 80, color: primaryGreen),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nombre del Usuario',
                          style: TextStyle(
                            fontSize: 20,
                            fontFamily: 'Lexend',
                            fontWeight: FontWeight.bold,
                            color: primaryGreen,
                          ),
                        ),
                        Text(
                          'Correo del Usuario',
                          style: TextStyle(
                            fontSize: 16,
                            fontFamily: 'Inter',
                            color: grayText,
                          ),
                        ),
                        Text(
                          'Nivel: Oro',
                          style: TextStyle(
                            fontSize: 16,
                            fontFamily: 'Inter',
                            color: grayText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                SizedBox(
                  height: 100,
                  child: OutlinedButton(
                    onPressed: () {
                      // Navegar a Datos personales
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      side: const BorderSide(color: Colors.black26),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 40,
                          color: Colors.black,
                        ),

                        const SizedBox(width: 16),

                        const Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Datos personales',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                              Text(
                                'Edita tu información personal',
                                style: TextStyle(fontSize: 14, color: grayText),
                              ),
                            ],
                          ),
                        ),

                        const Icon(Icons.chevron_right, color: primaryGreen),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
