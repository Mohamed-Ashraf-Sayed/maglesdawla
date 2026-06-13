import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/digits.dart';
import '../../../data/providers/providers.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

enum _Step { identify, waiting, password, done }

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  _Step _step = _Step.identify;

  final _fullNameCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _loading = false;
  bool _polling = false;
  String? _error;
  bool _obscure = true;
  Timer? _pollTimer;

  String get _nid => toEnglishDigits(_nationalIdCtrl.text.trim());
  String get _mobile => toEnglishDigits(_mobileCtrl.text.trim());

  // Persisted pending request so the screen can resume after the app is closed.
  static const _prefsKey = 'pending_password_reset';

  @override
  void initState() {
    super.initState();
    _restorePending();
  }

  Future<void> _savePending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'name': _fullNameCtrl.text.trim(),
          'nid': _nid,
          'mobile': _mobile,
        }),
      );
    } catch (_) {}
  }

  Future<void> _clearPending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }

  // On open, if there's a saved pending request, restore the fields and jump
  // straight to the waiting screen (or the password step if already approved).
  Future<void> _restorePending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _fullNameCtrl.text = (data['name'] as String?) ?? '';
      _nationalIdCtrl.text = (data['nid'] as String?) ?? '';
      _mobileCtrl.text = (data['mobile'] as String?) ?? '';
      if (_nid.isEmpty || _mobile.isEmpty) return;
      if (!mounted) return;
      setState(() => _step = _Step.waiting);
      // Immediately check whether it was approved while the app was closed.
      await _checkStatus(silent: true);
      if (mounted && _step == _Step.waiting) _startPolling();
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _fullNameCtrl.dispose();
    _nationalIdCtrl.dispose();
    _mobileCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _setError(String? msg) {
    if (!mounted) return;
    setState(() => _error = msg);
  }

  // Step 1: submit full name + national ID + mobile → create request.
  Future<void> _submitRequest() async {
    final name = _fullNameCtrl.text.trim();
    final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.length < 4) {
      _setError('اكتب اسمك رباعيًا (4 أسماء على الأقل)');
      return;
    }
    if (!RegExp(r'^\d{14}$').hasMatch(_nid)) {
      _setError('الرقم القومي يجب أن يكون 14 رقمًا');
      return;
    }
    if (_mobile.length < 7) {
      _setError('رقم الموبايل غير صحيح');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await ref
          .read(authRepositoryProvider)
          .requestResetByNationalId(_nid, _mobile, name);
      if (!mounted) return;
      // Remember the request so reopening the app resumes here.
      await _savePending();
      if (status == 'APPROVED') {
        setState(() => _step = _Step.password);
      } else {
        setState(() => _step = _Step.waiting);
        _startPolling();
      }
    } catch (e) {
      _setError(_extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _extractError(Object e) {
    // Read the server error code from the response body (DioException.toString
    // does NOT include it), falling back to status / message heuristics.
    String? code;
    if (e is DioException) {
      // No internet / timeout → distinct, friendly message.
      if (e.response == null ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return 'لا يوجد اتصال بالإنترنت. تأكد من الشبكة وحاول مرة أخرى';
      }
      final data = e.response?.data;
      if (data is Map && data['error'] != null) {
        code = data['error'].toString();
      }
      if (e.response?.statusCode == 429) return 'محاولات كثيرة. انتظر قليلًا وحاول مرة أخرى';
    }
    code ??= e.toString();
    if (code.contains('id_mobile_mismatch')) {
      return 'البيانات غير مطابقة. تأكد من الاسم والرقم القومي ورقم الموبايل المسجل';
    }
    if (code.contains('approval_expired') || code.contains('not_approved')) {
      return 'انتهت مدة الموافقة، اطلب الاستعادة من جديد';
    }
    if (code.contains('too_many')) {
      return 'محاولات كثيرة. انتظر قليلًا وحاول مرة أخرى';
    }
    return 'حدث خطأ، حاول لاحقًا';
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      _checkStatus(silent: true);
    });
  }

  // Poll / manual refresh of the request status.
  Future<void> _checkStatus({bool silent = false}) async {
    if (_polling) return;
    if (!mounted) return;
    setState(() => _polling = true);
    try {
      final status =
          await ref.read(authRepositoryProvider).resetRequestStatus(_nid, _mobile);
      if (!mounted) return;
      if (status == 'APPROVED') {
        _pollTimer?.cancel();
        setState(() => _step = _Step.password);
      } else if (status == 'REJECTED') {
        // Admin rejected — tell the member and reset.
        _pollTimer?.cancel();
        await _clearPending();
        if (mounted) {
          setState(() {
            _step = _Step.identify;
            _error = 'تم رفض طلب الاستعادة من الإدارة. تواصل مع إدارة النادي';
          });
        }
      } else if (status == 'NONE' || status == 'EXPIRED') {
        // Request vanished/expired — drop it and let the user start again.
        _pollTimer?.cancel();
        await _clearPending();
        if (mounted) {
          setState(() {
            _step = _Step.identify;
            _error = 'انتهت صلاحية الطلب، ابدأ من جديد';
          });
        }
      }
    } catch (_) {
      // Ignore transient errors during polling.
    } finally {
      if (mounted) setState(() => _polling = false);
    }
  }

  // Step 3: set the new password after approval.
  Future<void> _resetPassword() async {
    final pass = _newPassCtrl.text;
    if (pass.length < 8 ||
        !RegExp(r'[a-zA-Z]').hasMatch(pass) ||
        !RegExp(r'\d').hasMatch(pass)) {
      _setError('كلمة المرور: 8 حروف على الأقل + حرف ورقم');
      return;
    }
    if (pass != _confirmCtrl.text) {
      _setError('كلمات المرور غير متطابقة');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .resetByApproval(_nid, _mobile, pass);
      if (!mounted) return;
      await _clearPending();
      setState(() => _step = _Step.done);
    } catch (e) {
      _setError(_extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('استعادة كلمة المرور')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _buildStep(),
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _Step.identify:
        return _identifyStep();
      case _Step.waiting:
        return _waitingStep();
      case _Step.password:
        return _passwordStep();
      case _Step.done:
        return _doneStep();
    }
  }

  Widget _wrapper({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Column(
      key: ValueKey(_step),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 48, color: iconColor),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.6),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ...children,
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.danger),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  Widget _identifyStep() => _wrapper(
        icon: Icons.badge_outlined,
        iconColor: AppColors.primary,
        title: 'استعادة كلمة المرور',
        subtitle:
            'أدخل اسمك ورقمك القومي ورقم الموبايل المسجل، وسيُرسل طلبك إلى إدارة النادي للموافقة',
        children: [
          TextField(
            controller: _fullNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'الاسم بالكامل (رباعي)',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nationalIdCtrl,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            maxLength: 14,
            decoration: const InputDecoration(
              labelText: 'الرقم القومي',
              prefixIcon: Icon(Icons.badge_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _mobileCtrl,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'رقم الموبايل المسجل',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _submitRequest,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white),
                  )
                : const Text('إرسال الطلب'),
          ),
        ],
      );

  Widget _waitingStep() => _wrapper(
        icon: Icons.hourglass_top_outlined,
        iconColor: AppColors.warning,
        title: 'في انتظار موافقة الإدارة',
        subtitle:
            'تم إرسال طلبك إلى الإدارة. فور الموافقة ستتمكن من تعيين كلمة مرور جديدة.\nيمكنك الانتظار هنا أو العودة لاحقًا.',
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.15),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline,
                    size: 18, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'إذا أردت الاستعجال، تواصل مع إدارة النادي',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _polling ? null : () => _checkStatus(),
            icon: _polling
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: Text(_polling ? 'جاري التحقق...' : 'تحديث الحالة'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text(
              'الرجوع لتسجيل الدخول',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () async {
              _pollTimer?.cancel();
              await _clearPending();
              if (!mounted) return;
              setState(() {
                _step = _Step.identify;
                _error = null;
              });
            },
            child: const Text(
              'إلغاء الطلب وبدء من جديد',
              style: TextStyle(color: AppColors.danger, fontSize: 12.5),
            ),
          ),
        ],
      );

  Widget _passwordStep() => _wrapper(
        icon: Icons.lock_open_outlined,
        iconColor: AppColors.success,
        title: 'تمت الموافقة',
        subtitle: 'عيّن كلمة المرور الجديدة\n(8 حروف على الأقل، تحتوي على حرف ورقم)',
        children: [
          TextField(
            controller: _newPassCtrl,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'كلمة المرور الجديدة',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmCtrl,
            obscureText: _obscure,
            decoration: const InputDecoration(
              labelText: 'تأكيد كلمة المرور',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _resetPassword,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white),
                  )
                : const Text('تحديث كلمة المرور'),
          ),
        ],
      );

  Widget _doneStep() => Column(
        key: const ValueKey('done'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle,
                  size: 56, color: AppColors.success),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'تم تحديث كلمة المرور',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'يمكنك الآن تسجيل الدخول بكلمة المرور الجديدة',
            style: TextStyle(color: AppColors.textSecondary, height: 1.6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          ElevatedButton(
            onPressed: () => context.go('/login'),
            child: const Text('الذهاب لتسجيل الدخول'),
          ),
        ],
      );
}
