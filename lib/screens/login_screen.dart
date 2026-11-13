import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/auth_service.dart';
import '../theme/consultas_theme.dart';
import 'two_factor_screen.dart';

/// La «G» oficial de Google, embebida: antes se descargaba de gstatic en cada
/// arranque y sin red el botón quedaba roto.
const String _googleLogoSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18">
  <path fill="#4285F4" d="M17.64 9.2045c0-.6381-.0573-1.2518-.1636-1.8409H9v3.4814h4.8436c-.2086 1.125-.8427 2.0782-1.7959 2.7164v2.2581h2.9087c1.7018-1.5668 2.6836-3.874 2.6836-6.615z"/>
  <path fill="#34A853" d="M9 18c2.43 0 4.4673-.806 5.9564-2.1805l-2.9087-2.2581c-.8059.54-1.8368.859-3.0477.859-2.344 0-4.3282-1.5831-5.036-3.7104H.9574v2.3318C2.4382 15.9832 5.4818 18 9 18z"/>
  <path fill="#FBBC05" d="M3.964 10.71c-.18-.54-.2822-1.1168-.2822-1.71s.1023-1.17.2823-1.71V4.9582H.9573A8.9965 8.9965 0 0 0 0 9c0 1.4523.3477 2.8268.9573 4.0418L3.964 10.71z"/>
  <path fill="#EA4335" d="M9 3.5795c1.3214 0 2.5077.4541 3.4405 1.346l2.5813-2.5814C13.4632.8918 11.4259 0 9 0 5.4818 0 2.4382 2.0168.9573 4.9582L3.964 7.29C4.6718 5.1627 6.6559 3.5795 9 3.5795z"/>
</svg>
''';

/// Google y TikTok primero; el correo queda detrás de «Otro método».
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isTikTokLoading = false;
  bool _showEmailForm = false;
  bool _showPassword = false;

  bool get _busy => _isLoading || _isGoogleLoading || _isTikTokLoading;

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  String _readableError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_readableError(error)),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  // Sin volver atrás al mapa de invitado ni al login.
  void _goHome() =>
      Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      await _authService.login(
        _emailController.text.trim(),
        _passController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Bienvenido a Demeter!'),
          backgroundColor: Colors.green,
        ),
      );
      _goHome();
    } on TwoFactorRequired catch (challenge) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TwoFactorScreen(desafio: challenge.desafio),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _isGoogleLoading = true);

    try {
      await _authService.loginWithGoogle();
      if (!mounted) return;
      _goHome();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _handleTikTokLogin() async {
    setState(() => _isTikTokLoading = true);

    try {
      await _authService.loginWithTikTok();
      if (!mounted) return;
      _goHome();
    } on LoginCancelled {
      // Cerró el navegador: nada que avisar.
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isTikTokLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CnsColores.fondoA,
      body: Stack(
        children: [
          const Positioned.fill(child: _Fondo()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 48, 28, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Cabecera(),
                      const SizedBox(height: 40),
                      _SocialButton(
                        label: 'Continuar con Google',
                        background: Colors.white,
                        foreground: const Color(0xFF1F1F1F),
                        leading: SvgPicture.string(
                          _googleLogoSvg,
                          height: 20,
                          width: 20,
                        ),
                        loading: _isGoogleLoading,
                        onPressed: _busy ? null : _handleGoogleLogin,
                      ),
                      const SizedBox(height: 12),
                      _SocialButton(
                        label: 'Continuar con TikTok',
                        background: Colors.black,
                        foreground: Colors.white,
                        border: Colors.white.withValues(alpha: 0.16),
                        loading: _isTikTokLoading,
                        onPressed: _busy ? null : _handleTikTokLogin,
                      ),
                      const SizedBox(height: 28),
                      _OtroMetodo(
                        open: _showEmailForm,
                        onPressed: _busy
                            ? null
                            : () => setState(
                                  () => _showEmailForm = !_showEmailForm,
                                ),
                      ),
                      AnimatedSize(
                        duration: CnsDuraciones.panel,
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _showEmailForm
                            ? Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: _buildEmailForm(),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Desde el mapa de invitado: volver a él.
          if (Navigator.canPop(context))
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  tooltip: 'Volver al mapa',
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: CnsColores.slate400,
                  ),
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmailForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CnsRadios.tarjeta + 2),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [CnsColores.tarjetaA, CnsColores.tarjetaB],
            ),
            border: Border.all(color: CnsColores.panelBorde),
          ),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Campo(
                  controller: _emailController,
                  label: 'Correo',
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                _Campo(
                  controller: _passController,
                  label: 'Contraseña',
                  icon: Icons.lock_outline_rounded,
                  obscureText: !_showPassword,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _busy ? null : _handleLogin(),
                  suffix: IconButton(
                    tooltip: _showPassword
                        ? 'Ocultar contraseña'
                        : 'Mostrar contraseña',
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: CnsColores.slate400,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
                const SizedBox(height: 20),
                _BotonEntrar(
                  loading: _isLoading,
                  onPressed: _busy ? null : _handleLogin,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        // Wrap: con letra grande pasa a dos líneas en vez de desbordar.
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              '¿No tienes cuenta?',
              style: TextStyle(color: CnsColores.slate400, fontSize: 14),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.pushNamed(context, '/register'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text(
                'Crear cuenta',
                style: TextStyle(
                  color: CnsColores.cian,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Fondo de cielo: degradado oscuro con dos halos, como la web.
class _Fondo extends StatelessWidget {
  const _Fondo();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [CnsColores.fondoB, CnsColores.fondoA, CnsColores.fondoC],
        ),
      ),
      child: Stack(
        children: [
          _Halo(alignment: Alignment(-0.9, -0.75), color: CnsColores.haloCian),
          _Halo(alignment: Alignment(0.95, 0.55), color: CnsColores.haloVioleta),
        ],
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({required this.alignment, required this.color});

  final Alignment alignment;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 360,
        height: 360,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: CnsColores.violeta.withValues(alpha: 0.35),
                blurRadius: 36,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset('assets/icon/icon.png', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'VENTANA AL CIELO',
          style: CnsTipos.cejilla(size: 11, color: CnsColores.chipTexto),
        ),
        const SizedBox(height: 10),
        Text(
          'WindowsDemeter',
          textAlign: TextAlign.center,
          style: CnsTipos.serifStyle(size: 32, height: 1.1),
        ),
        const SizedBox(height: 12),
        const Text(
          'Entra para guardar tus lugares, mirar tu cielo y consultar al oráculo.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: CnsColores.slate400,
            fontSize: 14.5,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

/// Botón de proveedor: mismo alto y forma para Google y TikTok.
class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.loading,
    required this.onPressed,
    this.leading,
    this.border,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final Widget? leading;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null && !loading;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: disabled ? 0.5 : 1,
      child: SizedBox(
        height: 52,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            elevation: 0,
            backgroundColor: background,
            foregroundColor: foreground,
            disabledBackgroundColor: background,
            disabledForegroundColor: foreground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CnsRadios.casilla),
              side: border != null ? BorderSide(color: border!) : BorderSide.none,
            ),
          ),
          child: loading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: foreground,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ],
                    // Flexible: con letra grande el texto se corta, no desborda.
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Separador «o» con el botón que despliega el acceso con correo.
class _OtroMetodo extends StatelessWidget {
  const _OtroMetodo({required this.open, required this.onPressed});

  final bool open;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final linea = Expanded(
      child: Container(height: 1, color: CnsColores.slate(0.18)),
    );

    return Row(
      children: [
        linea,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              foregroundColor: CnsColores.slate300,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CnsRadios.pildora),
                side: BorderSide(color: CnsColores.slate(0.22)),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Otro método',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: CnsDuraciones.giro,
                  child: const Icon(Icons.expand_more_rounded, size: 18),
                ),
              ],
            ),
          ),
        ),
        linea,
      ],
    );
  }
}

class _Campo extends StatelessWidget {
  const _Campo({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder borde(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(CnsRadios.casilla - 2),
          borderSide: BorderSide(color: color),
        );

    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      autocorrect: false,
      enableSuggestions: !obscureText,
      cursorColor: CnsColores.cian,
      style: const TextStyle(color: CnsColores.texto, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: CnsColores.slate400),
        floatingLabelStyle: const TextStyle(color: CnsColores.cian),
        prefixIcon: Icon(icon, size: 20, color: CnsColores.slate400),
        suffixIcon: suffix,
        filled: true,
        fillColor: CnsColores.pozoHondo,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: borde(CnsColores.slate(0.2)),
        focusedBorder: borde(CnsColores.cian.withValues(alpha: 0.7)),
      ),
    );
  }
}

class _BotonEntrar extends StatelessWidget {
  const _BotonEntrar({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: onPressed == null && !loading ? 0.5 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CnsRadios.casilla),
          gradient: const LinearGradient(
            colors: [CnsColores.cian, CnsColores.violeta],
          ),
        ),
        child: SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CnsRadios.casilla),
              ),
            ),
            child: loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: CnsColores.fondoA,
                    ),
                  )
                : const Text(
                    'Entrar',
                    style: TextStyle(
                      color: CnsColores.fondoA,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
