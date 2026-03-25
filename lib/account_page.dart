import 'package:flutter/material.dart';
import 'models/book_model.dart';
import 'models/user_model.dart'; 
import 'services/user_service.dart'; 
import 'services/book_service.dart'; 
import 'book_detail_page.dart';
import 'edit_profile_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key}); 

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  User? _currentUser;
  bool _isLoadingUser = true;

  List<Book> _myBooks = [];
  bool _isLoadingBooks = true;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    await _fetchUserProfile();
    if (_currentUser != null) {
      // 這裡傳入 userId，Service 會幫我們過濾
      await _fetchMyBooks(_currentUser!.id);
    } else {
      if (mounted) {
        setState(() {
          _isLoadingBooks = false;
        });
      }
    }
  }

  Future<void> _fetchUserProfile() async {
    try {
      final user = await userService.getUserProfile();
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoadingUser = false;
        });
      }
    } catch (e) {
      print("抓取個人資料失敗: $e");
      if (mounted) {
        setState(() => _isLoadingUser = false);
      }
    }
  }

  Future<void> _fetchMyBooks(int userId) async {
    try {
      // 呼叫我們剛剛寫好的過濾邏輯
      final books = await bookService.getMyBooks(userId);
      if (mounted) {
        setState(() {
          _myBooks = books;
          _isLoadingBooks = false;
        });
      }
    } catch (e) {
      print("抓取我的書籍失敗: $e");
      if (mounted) {
        setState(() => _isLoadingBooks = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的帳戶'),
        centerTitle: true,
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        children: [
          _buildUserInfoCard(context),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
            child: Text(
              '我發布的書籍',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),

          _isLoadingBooks
              ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
              : _myBooks.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Text(
                          '您尚未發布任何商品',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ),
                    )
                  : _buildMyBooksList(),
        ],
      ),
    );
  }

  Widget _buildUserInfoCard(BuildContext context) {
    final String displayName = _currentUser?.name ?? (_isLoadingUser ? '載入中...' : '未知用戶');
    final String displayEmail = _currentUser?.email ?? '';
    final String avatarUrl = _currentUser?.avatarUrl ?? '';

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(20.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: const Color(0xFF364970),
            backgroundImage: (avatarUrl.isNotEmpty) 
                ? NetworkImage(avatarUrl) 
                : null,
            child: (avatarUrl.isEmpty) 
                ? const Icon(Icons.person, size: 30, color: Colors.white) 
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  displayEmail,
                  style: const TextStyle(fontSize: 15, color: Colors.grey),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: Color(0xFF364970)),
            tooltip: '修改個人資料',
            onPressed: () async {
              if (_currentUser == null) return; 

              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EditProfilePage(
                    currentName: displayName,
                    currentEmail: displayEmail,
                    currentAvatarUrl: avatarUrl, 
                  ),
                ),
              );

              if (result != null) {
                _initData();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMyBooksList() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: _myBooks.length,
      separatorBuilder: (context, index) => const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final book = _myBooks[index];
        return ListTile(
          // ⬇️ 修正點：使用 coverImageUrl
          leading: book.coverImageUrl.isNotEmpty
              ? Image.network(
                  book.coverImageUrl,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 50,
                    height: 50,
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                )
              : Container(
                  width: 50,
                  height: 50,
                  color: Colors.grey[200],
                  child: Icon(Icons.book, color: Colors.grey[400]),
                ),
          title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            'NT\$ ${book.price}',
            style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold),
          ),
          trailing: Text(
            book.status,
            style: TextStyle(
              color: book.status == '上架' ? Colors.green[700] : Colors.grey,
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BookDetailPage(
                  book: book,
                  isSeller: true, 
                ),
              ),
            );

            // 如果從詳情頁回來有操作刪除，則更新列表
            if (result == 'delete') {
               _fetchMyBooks(_currentUser!.id);
               if (!mounted) return;
               ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('書籍已刪除')),
               );
            } else {
               // 否則也重新抓一次，以防資料有更新
               _fetchMyBooks(_currentUser!.id);
            }
          },
        );
      },
    );
  }
}