import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/widgets/app_ui.dart';
import '../providers/auth_provider.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signIn = true;
  bool _showPassword = false;
  bool _rememberMe = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    final success = _signIn
        ? await auth.login(
            phone: _phone.text,
            password: _password.text,
            rememberMe: _rememberMe,
          )
        : await auth.register(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            password: _password.text,
          );
    if (!success && mounted) setState(() => _error = auth.errorMessage);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final locale = context.watch<LocaleProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    String label(String ar, String en) => locale.isArabic ? ar : en;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: (bounds.maxHeight - 40).clamp(0, double.infinity)),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const CandelaBrand(),
                          TextButton.icon(
                            onPressed: locale.toggleLocale,
                            icon: const Icon(Icons.language, size: 18),
                            label:
                                Text(locale.isArabic ? 'English' : 'العربية'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Card(
                        child: Padding(
                          padding:
                              EdgeInsets.all(bounds.maxWidth < 390 ? 16 : 26),
                          child: Form(
                            key: _form,
                            child: AutofillGroup(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    _signIn
                                        ? label('تسجيل الدخول', 'Sign in')
                                        : label(
                                            'إنشاء حساب', 'Create an account'),
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 18),
                                  SegmentedButton<bool>(
                                    showSelectedIcon: false,
                                    segments: [
                                      ButtonSegment(
                                          value: true,
                                          label:
                                              Text(label('دخول', 'Sign in'))),
                                      ButtonSegment(
                                          value: false,
                                          label: Text(
                                              label('حساب جديد', 'Register'))),
                                    ],
                                    selected: {_signIn},
                                    onSelectionChanged: auth.isLoading
                                        ? null
                                        : (value) => setState(() {
                                              _signIn = value.single;
                                              _error = null;
                                              _form.currentState?.reset();
                                            }),
                                  ),
                                  const SizedBox(height: 20),
                                  if (!_signIn) ...[
                                    TextFormField(
                                      controller: _name,
                                      autofillHints: const [AutofillHints.name],
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                        labelText:
                                            label('الاسم الكامل', 'Full name'),
                                        prefixIcon:
                                            const Icon(Icons.person_outline),
                                      ),
                                      validator: (value) =>
                                          value == null || value.trim().isEmpty
                                              ? label('أدخل اسمك الكامل.',
                                                  'Enter your full name.')
                                              : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _email,
                                      autofillHints: const [
                                        AutofillHints.email
                                      ],
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                        labelText: label('البريد الإلكتروني',
                                            'Email address'),
                                        prefixIcon:
                                            const Icon(Icons.mail_outline),
                                      ),
                                      validator: (value) => value == null ||
                                              !value.trim().contains('@')
                                          ? label(
                                              'أدخل بريداً إلكترونياً صحيحاً.',
                                              'Enter a valid email address.')
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  TextFormField(
                                    controller: _phone,
                                    autofillHints: _signIn
                                        ? const [AutofillHints.username]
                                        : const [AutofillHints.telephoneNumber],
                                    keyboardType: _signIn
                                        ? TextInputType.emailAddress
                                        : TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      labelText: _signIn
                                          ? label('الهاتف أو البريد الإلكتروني',
                                              'Phone or email')
                                          : label('الهاتف (اختياري)',
                                              'Phone (optional)'),
                                      prefixIcon: Icon(_signIn
                                          ? Icons.person_outline
                                          : Icons.phone_outlined),
                                    ),
                                    validator: (value) => _signIn &&
                                            (value == null ||
                                                value.trim().isEmpty)
                                        ? label(
                                            'أدخل رقم الهاتف أو البريد الإلكتروني.',
                                            'Enter your phone number or email.')
                                        : null,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _password,
                                    obscureText: !_showPassword,
                                    autofillHints: [
                                      _signIn
                                          ? AutofillHints.password
                                          : AutofillHints.newPassword
                                    ],
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      labelText:
                                          label('كلمة المرور', 'Password'),
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _showPassword
                                            ? label('إخفاء كلمة المرور',
                                                'Hide password')
                                            : label('إظهار كلمة المرور',
                                                'Show password'),
                                        onPressed: () => setState(() =>
                                            _showPassword = !_showPassword),
                                        icon: Icon(_showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return label('أدخل كلمة المرور.',
                                            'Enter your password.');
                                      }
                                      if (!_signIn && value.length < 8) {
                                        return label('استخدم 8 أحرف على الأقل.',
                                            'Use at least 8 characters.');
                                      }
                                      return null;
                                    },
                                  ),
                                  if (_signIn)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      value: _rememberMe,
                                      onChanged: (value) => setState(
                                          () => _rememberMe = value ?? true),
                                      title:
                                          Text(label('تذكّرني', 'Remember me')),
                                    )
                                  else
                                    const SizedBox(height: 18),
                                  if (_error != null) ...[
                                    Semantics(
                                      liveRegion: true,
                                      child: Text(_error!,
                                          style:
                                              TextStyle(color: colors.error)),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  FilledButton(
                                    onPressed: auth.isLoading ? null : _submit,
                                    child: auth.isLoading
                                        ? const SizedBox.square(
                                            dimension: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : Text(_signIn
                                            ? label('تسجيل الدخول', 'Sign in')
                                            : label('إنشاء حساب',
                                                'Create account')),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
