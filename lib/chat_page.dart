import 'package:flutter/material.dart';
import 'chat_detail_page.dart';
import 'services/chat_service.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  _ChatPageState createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatService _chatService = ChatService();
  bool _isLoading = true;
  List<dynamic> _chatList = [];

  @override
  void initState() {
    super.initState();
    _fetchChatRooms();
  }

  Future<void> _fetchChatRooms() async {
    try {
      final data = await _chatService.getChatRooms();
      if (mounted) {
        setState(() {
          _chatList = data;
          _isLoading = false;
        });
        
        if (data.isNotEmpty) {
          print("🔍 [ChatPage] 第一筆資料確認: ${data[0]}"); 
        }
      }
    } catch (e) {
      print("❌ [ChatPage] 載入失敗: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.home_outlined, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '聊天室',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chatList.isEmpty
              ? const Center(child: Text('目前沒有聊天記錄'))
              : ListView.separated(
                  itemCount: _chatList.length,
                  separatorBuilder: (context, index) => const Divider(height: 1, indent: 80),
                  itemBuilder: (context, index) {
                    final chat = _chatList[index];

                    // 1. Key 修正
                    final dynamic rawChatId = chat['ChatRoomsID'];
                    final String chatId = rawChatId?.toString() ?? '';

                    final dynamic rawReceiverId = chat['OtherUserID'];
                    int? receiverId;
                    if (rawReceiverId != null) {
                       receiverId = int.tryParse(rawReceiverId.toString());
                    }

                    final String sellerName = chat['OtherUserName'] ?? '未知使用者';
                    final String? avatarUrl = chat['OtherUserAvatar'];
                    final String lastMessage = chat['LastMessage'] ?? '';
                    final int unreadCount = int.tryParse(chat['UnreadCount']?.toString() ?? '0') ?? 0;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      leading: Stack(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: Colors.grey[300],
                            backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) 
                                ? NetworkImage(avatarUrl) 
                                : null,
                            child: (avatarUrl == null || avatarUrl.isEmpty)
                                ? const Icon(Icons.person, color: Colors.grey, size: 35)
                                : null,
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: 0,
                              top: 0,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                child: Text(
                                  '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Text(
                        sellerName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                      subtitle: Text(
                        lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: unreadCount > 0 ? Colors.black87 : Colors.grey, 
                          fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal
                        ),
                      ),
                      onTap: () {
                        if (receiverId == null) {
                          return;
                        }

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatDetailPage(
                              sellerName: sellerName,
                              chatId: chatId, 
                              receiverId: receiverId!,
                              targetAvatarUrl: avatarUrl, // 🟢 傳遞頭貼 URL
                            ),
                          ),
                        ).then((_) {
                          _fetchChatRooms();
                        });
                      },
                    );
                  },
                ),
    );
  }
}