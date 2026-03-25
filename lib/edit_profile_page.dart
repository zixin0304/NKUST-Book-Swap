import 'dart:io'; // 處理檔案
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'; 
import 'services/user_service.dart';
import 'change_password_page.dart'; // ⬇️ 確保匯入

class EditProfilePage extends StatefulWidget {
  final String currentName;
  final String currentEmail;
  final String currentAvatarUrl;

  const EditProfilePage({
    super.key, 
    required this.currentName, 
    required this.currentEmail,
    required this.currentAvatarUrl,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  
  // 用來暫存新選取的圖片檔案
  File? _newAvatarFile;
  final ImagePicker _picker = ImagePicker();
  
  bool _isUpdating = false; // Loading 狀態

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _emailController = TextEditingController(text: widget.currentEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  // 選取圖片功能
  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800, 
        maxHeight: 800,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _newAvatarFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      print('選取圖片錯誤: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('無法選取圖片，請檢查權限')),
      );
    }
  }

  // 儲存邏輯
  Future<void> _handleSave() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('姓名不能為空')),
      );
      return;
    }

    setState(() {
      _isUpdating = true;
    });

    try {
      String finalAvatarUrl = widget.currentAvatarUrl;

      if (_newAvatarFile != null) {
        finalAvatarUrl = await userService.uploadAvatar(_newAvatarFile!);
      }

      await userService.updateUserProfile(
        name: _nameController.text,
        avatarUrl: finalAvatarUrl, 
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('個人資料更新成功！')),
      );

      Navigator.pop(context, true); 

    } catch (e) {
      if (!mounted) return;
      String errorMsg = e.toString().replaceAll('Exception:', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('更新失敗: $errorMsg')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('修改個人資料'),
        centerTitle: true,
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              
              // 大頭貼更換區塊
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Stack(
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.grey.shade300, width: 2),
                          color: Colors.grey[200],
                          image: _newAvatarFile != null
                              ? DecorationImage(
                                  image: FileImage(_newAvatarFile!), 
                                  fit: BoxFit.cover,
                                )
                              : (widget.currentAvatarUrl.isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(widget.currentAvatarUrl),
                                      fit: BoxFit.cover,
                                    )
                                  : null),
                        ),
                        child: (_newAvatarFile == null && widget.currentAvatarUrl.isEmpty)
                            ? const Icon(Icons.person, size: 60, color: Colors.grey)
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF364970),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  '點擊更換大頭貼',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
              
              const SizedBox(height: 30),

              const Text('姓名', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                  hintText: '請輸入您的姓名',
                ),
              ),
              const SizedBox(height: 20),

              const Text('Email (不可修改)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                readOnly: true,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.email),
                  fillColor: Colors.grey[200],
                  filled: true,
                ),
              ),
              
              const SizedBox(height: 30),

              // 更改密碼按鈕
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  // ⬇️ 這裡取消了註解，現在可以正確跳轉了
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const ChangePasswordPage()));
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF364970),
                    side: const BorderSide(color: Color(0xFF364970)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('更改密碼', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),

              const SizedBox(height: 30),

              // 儲存按鈕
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
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                      )
                    : const Text('儲存修改', style: TextStyle(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}