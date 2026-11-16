import 'package:material_ui/material_ui.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/editar_perfil_bloc.dart';

class EditarPerfil extends StatefulWidget {
  const EditarPerfil({
    super.key,
    required this.profile,
    required this.updateUserProfile,
    this.accessToken,
  });

  final UserProfile profile;
  final UpdateUserProfile updateUserProfile;
  final String? accessToken;

  @override
  State<EditarPerfil> createState() {
    return EditarPerfilState();
  }
}

class EditarPerfilState extends State<EditarPerfil> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController usernameController;
  late final EditarPerfilBloc editarPerfilBloc;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.profile.name);
    usernameController = TextEditingController(text: widget.profile.username);
    editarPerfilBloc = EditarPerfilBloc(
      widget.updateUserProfile,
      widget.profile,
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    editarPerfilBloc.dispose();
    super.dispose();
  }

  Future<void> saveChanges() async {
    if (!formKey.currentState!.validate()) return;

    final saved = await editarPerfilBloc.saveProfile(
      widget.accessToken,
      nameController.text,
      usernameController.text,
    );

    if (!mounted) return;

    if (saved) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Datos personales'),
        backgroundColor: Colors.white,
        foregroundColor: primaryGreen,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Edita la información de tu cuenta',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: nameController,
                      maxLength: 50,
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Escribe tu nombre.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: usernameController,
                      maxLength: 50,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de usuario',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Escribe tu nombre de usuario.';
                        }
                        if (value.trim().contains(' ')) {
                          return 'El usuario no puede contener espacios.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: editarPerfilBloc,
                      builder: (context, child) {
                        if (editarPerfilBloc.errorMessage == null) {
                          return const SizedBox.shrink();
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            editarPerfilBloc.errorMessage!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        );
                      },
                    ),
                    ListenableBuilder(
                      listenable: editarPerfilBloc,
                      builder: (context, child) {
                        return ElevatedButton(
                          onPressed: editarPerfilBloc.isLoading
                              ? null
                              : saveChanges,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryGreen,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(52),
                          ),
                          child: editarPerfilBloc.isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Guardar cambios'),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
