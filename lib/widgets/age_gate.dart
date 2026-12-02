import 'package:flutter/material.dart';
import '../services/age_rating.dart';
import '../services/firebase_service.dart';
import '../theme/miteru_theme.dart';

/// Pantalla previa a un anime clasificado por edad. Pide la fecha de nacimiento una sola vez por cuenta
/// (también de invitado) y llama a [onAllowed] si la edad alcanza [minAge]. Con [minAge] null el anime no se muestra.
// shortcut: es una autodeclaración; para contenido sexual explícito la ley exige verificación con documento, por eso ese contenido no se muestra nunca.
class AgeGate extends StatefulWidget {
  final int? minAge;
  final VoidCallback onAllowed;
  const AgeGate({super.key, required this.minAge, required this.onAllowed});

  @override
  State<AgeGate> createState() => _AgeGateState();
}

class _AgeGateState extends State<AgeGate> {
  late final Future<DateTime?> _saved = FirebaseService.getBirthDate();
  DateTime? _birth;
  bool _saving = false;
  bool _declared = false;
  String? _error;

  bool _allowed(DateTime birth) => widget.minAge != null && ageOn(birth, DateTime.now()) >= widget.minAge!;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (picked != null) setState(() => _birth = picked);
  }

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FirebaseService.setBirthDate(_birth!);
      if (!mounted) return;
      if (_allowed(_birth!)) {
        widget.onAllowed();
      } else {
        setState(() => _declared = true);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: FutureBuilder<DateTime?>(
                  future: _saved,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: MiteruColors.brand));
                    }
                    final saved = snap.data;
                    if (widget.minAge == null) {
                      return _message('Contenido no disponible', 'Miteru no muestra anime con contenido sexual explícito.');
                    }
                    if (saved != null) {
                      if (_allowed(saved)) {
                        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onAllowed());
                        return const SizedBox.shrink();
                      }
                      return _message('No disponible para tu edad', 'Este anime está clasificado para mayores de ${widget.minAge} años.');
                    }
                    if (_declared) {
                      return _message('No disponible para tu edad', 'Este anime está clasificado para mayores de ${widget.minAge} años.');
                    }
                    return _form();
                  },
                ),
              ),
            ),
          ),
          const Positioned(top: 8, left: 8, child: BackButton(color: MiteruColors.ink)),
        ],
      ),
    );
  }

  Widget _message(String title, String body) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, size: 56, color: MiteruColors.inkFaint),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: miteruDisplay(fontSize: 24)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 15, height: 1.4)),
        ],
      );

  Widget _form() {
    final b = _birth;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.eighteen_up_rating_outlined, size: 56, color: MiteruColors.brandText),
        const SizedBox(height: 16),
        Text('Contenido +${widget.minAge}', textAlign: TextAlign.center, style: miteruDisplay(fontSize: 24)),
        const SizedBox(height: 8),
        Text(
          'Este anime está clasificado para mayores de ${widget.minAge} años. Indica tu fecha de nacimiento para continuar.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: MiteruColors.inkMuted, fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickDate,
          icon: const Icon(Icons.cake_outlined),
          label: Text(b == null ? 'Elegir fecha de nacimiento' : '${b.day}/${b.month}/${b.year}'),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: b == null || _saving ? null : _confirm,
          child: _saving
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: MiteruColors.onBrand))
              : const Text('Confirmar', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: MiteruColors.danger)),
        ],
        const SizedBox(height: 16),
        const Text(
          'Se pide una sola vez y no se puede cambiar. Se guarda en tu cuenta y solo se usa para esto.',
          textAlign: TextAlign.center,
          style: TextStyle(color: MiteruColors.inkFaint, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
