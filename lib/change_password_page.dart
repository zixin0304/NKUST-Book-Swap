import 'package:flutter/material.dart';
import 'services/auth_service.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  final FocusNode _newPasswordFocusNode = FocusNode();

  String? _newPasswordError;
  String? _confirmPasswordError;

  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _newPasswordFocusNode.addListener(() {
      if (!_newPasswordFocusNode.hasFocus) {
        _validateNewPassword();
      }
    });
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _newPasswordFocusNode.dispose();
    super.dispose();
  }

  void _validateNewPassword() {
    setState(() {
      if (_newPasswordController.text.length < 6) {
        _newPasswordError = '密碼長度至少需6碼';
      } else {
        _newPasswordError = null;
      }
    });
  }

  Future<void> _handleSave() async {
    setState(() {
      _newPasswordError = null;
      _confirmPasswordError = null;
    });

    String oldPassword = _oldPasswordController.text;
    String newPassword = _newPasswordController.text;
    String confirmPassword = _confirmPasswordController.text;

    if (oldPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('請輸入舊密碼')));
      return;
    }

    if (newPassword.length < 6) {
      setState(() => _newPasswordError = '密碼長度至少需6碼');
      return;
    }

    if (newPassword != confirmPassword) {
      setState(() => _confirmPasswordError = '確認密碼與新密碼不符');
      return;
    }

    setState(() => _isUpdating = true);

    try {
      await authService.changePassword(oldPassword, newPassword);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('密碼修改成功，下次登入請使用新密碼')),
      );

      Navigator.pop(context); 

    } catch (e) {
      if (!mounted) return;
      
      // ⬇️ 修正重點：因為 ApiService 已經修正，這裡會直接拿到 "舊密碼輸入錯誤" 或 "新密碼不能與舊密碼相同"
      String errorMsg = e.toString().replaceAll('Exception:', '').trim();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMsg)),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('更改密碼'),
        centerTitle: true,
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            _buildPasswordField(
              label: '舊密碼',
              controller: _oldPasswordController,
            ),
            const SizedBox(height: 20),
            _buildPasswordField(
              label: '新密碼',
              controller: _newPasswordController,
              errorText: _newPasswordError,
              focusNode: _newPasswordFocusNode,
              onChanged: (value) {
                if (_newPasswordError != null) {
                  setState(() => _newPasswordError = null);
                }
              },
            ),
            const SizedBox(height: 20),
            _buildPasswordField(
              label: '確認新密碼',
              controller: _confirmPasswordController,
              errorText: _confirmPasswordError,
              onChanged: (value) {
                if (_confirmPasswordError != null) {
                  setState(() => _confirmPasswordError = null);
                }
              },
            ),
            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isUpdating ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF364970),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _isUpdating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('確認修改', style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required String label,
    required TextEditingController controller,
    String? errorText,
    FocusNode? focusNode,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          obscureText: true,
          decoration: InputDecoration(
            hintText: '請輸入$label',
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            errorText: errorText,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.grey),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF364970), width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ],
    );
  }
}