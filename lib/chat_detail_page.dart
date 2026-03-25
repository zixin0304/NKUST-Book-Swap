import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert'; // 用於 JWT 解碼
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/chat_service.dart';

enum MessageType { text, image, localImage }

class Message {
  final String content;
  final bool isSentByMe;
  final MessageType type;
  final File? localImageFile;

  Message({
    required this.content,
    required this.isSentByMe,
    this.type = MessageType.text,
    this.localImageFile,
  });
}

class ChatDetailPage extends StatefulWidget {
  final String sellerName;
  final String chatId;    
  final int receiverId;
  final String? targetAvatarUrl; // 🟢 新增：對方頭貼 URL

  const ChatDetailPage({
    super.key,
    required this.sellerName,
    required this.chatId,
    required this.receiverId,
    this.targetAvatarUrl, // 🟢
  });

  @override
  _ChatDetailPageState createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  
  final ChatService _chatService = ChatService();
  late String _currentChatId;

  List<Message> _messages = [];
  bool _isLoading = true;
  String? _currentUserId; 

  @override
  void initState() {
    super.initState();
    _currentChatId = widget.chatId;
    print("🚀 [ChatDetail] 進入 - 對方: ${widget.sellerName}, Avatar: ${widget.targetAvatarUrl}");
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    await _getCurrentUserId();
    if (_currentChatId.isNotEmpty) {
      await _loadMessages();
    } else {
      setState(() => _isLoading = false);
    }
  }

  // 獲取 User ID
  Future<void> _getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    String uid = '';

    uid = prefs.getString('userId') ?? '';
    if (uid.isEmpty) {
      final int? uidInt = prefs.getInt('userId');
      if (uidInt != null) uid = uidInt.toString();
    }
    // 嘗試其他可能的 Key
    if (uid.isEmpty) uid = prefs.getString('id') ?? prefs.getInt('id')?.toString() ?? '';
    
    // JWT 解析 fallback
    if (uid.isEmpty) {
      final String? token = prefs.getString('authToken');
      if (token != null && token.isNotEmpty) {
        uid = _parseUserIdFromJwt(token);
      }
    }

    if (mounted) {
      setState(() {
        _currentUserId = uid; 
      });
    }
  }

  String _parseUserIdFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return '';
      final payload = parts[1];
      String normalized = base64Url.normalize(payload);
      String decoded = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> payloadMap = json.decode(decoded);
      
      return payloadMap['id']?.toString() ?? 
             payloadMap['user_id']?.toString() ?? 
             payloadMap['userId']?.toString() ?? 
             payloadMap['sub']?.toString() ?? '';
    } catch (e) {
      return '';
    }
  }

  Future<void> _loadMessages() async {
    if (_currentChatId.isEmpty) return;
    
    try {
      final data = await _chatService.getMessages(_currentChatId);
      
      if (mounted) {
        setState(() {
          _messages = data.map((json) {
            final String content = json['Content'] ?? json['content'] ?? ''; 
            
            final dynamic rawSenderId = json['SenderID'] ?? json['sender_id'] ?? json['senderId'];
            final String senderIdStr = rawSenderId?.toString() ?? '';
            
            final String typeStr = json['MessageType'] ?? json['message_type'] ?? 'TEXT';

            // 比對是否為自己發送
            final bool isMe = (_currentUserId != null && _currentUserId!.isNotEmpty) 
                ? (senderIdStr == _currentUserId) 
                : false;

            return Message(
              content: content,
              isSentByMe: isMe,
              type: typeStr == 'IMAGE' ? MessageType.image : MessageType.text,
            );
          }).toList();
          
          _isLoading = false;
        });
        
        if (_messages.isNotEmpty) _scrollToBottom();
      }
    } catch (e) {
      print('❌ [ChatDetail] 載入訊息錯誤: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshChatId() async {
    try {
      final chatList = await _chatService.getChatRooms();
      final match = chatList.firstWhere((chat) {
        var rId = chat['OtherUserID'] ?? chat['other_user_id'] ?? chat['receiver_id'];
        return rId.toString() == widget.receiverId.toString();
      }, orElse: () => null);

      if (match != null) {
        var newId = match['ChatRoomsID'] ?? match['chat_id'];
        if (newId != null) {
          setState(() {
            _currentChatId = newId.toString();
          });
        }
      }
    } catch (e) {
      print('❌ [ChatDetail] 刷新 ID 失敗: $e');
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _handleSendPressed() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();

    final tempMessage = Message(
      content: text,
      isSentByMe: true, 
      type: MessageType.text,
    );
    
    setState(() {
      _messages.add(tempMessage);
    });
    _scrollToBottom();

    final success = await _chatService.sendMessage(
      receiverId: widget.receiverId, 
      content: text,
      messageType: 'TEXT',
    );
      
    if (!success) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('訊息傳送失敗'), backgroundColor: Colors.red),
        );
      }
    } else {
      if (_currentChatId.isEmpty) {
        await _refreshChatId();
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800, 
        maxHeight: 800,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        final File imageFile = File(pickedFile.path);
        
        final localMessage = Message(
          content: '',
          isSentByMe: true,
          type: MessageType.localImage,
          localImageFile: imageFile,
        );

        setState(() {
          _messages.add(localMessage);
        });
        _scrollToBottom();
        
        final String? uploadedUrl = await _chatService.uploadImage(imageFile);

        if (uploadedUrl != null) {
          final success = await _chatService.sendMessage(
            receiverId: widget.receiverId,
            content: uploadedUrl, 
            messageType: 'IMAGE', 
          );

          if (!success && mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('發送失敗'), backgroundColor: Colors.red),
            );
          } else {
            if (_currentChatId.isEmpty) await _refreshChatId();
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('圖片上傳失敗'), backgroundColor: Colors.red),
            );
          }
        }
      }
    } catch (e) {
      print("❌ [ChatDetail] 選取圖片錯誤: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            // 🟢 AppBar 也顯示小頭貼
            if (widget.targetAvatarUrl != null && widget.targetAvatarUrl!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: CircleAvatar(
                  radius: 16,
                  backgroundImage: NetworkImage(widget.targetAvatarUrl!),
                  onBackgroundImageError: (_,__) {}, 
                ),
              ),
            Text(widget.sellerName),
          ],
        ),
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator()) 
              : (_messages.isEmpty)
                  ? Center(
                      child: Text(
                        _currentChatId.isEmpty ? "開始一個新的對話吧！" : "沒有訊息記錄", 
                        style: const TextStyle(color: Colors.grey, fontSize: 16)
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16.0),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        return _buildMessageBubble(_messages[index]);
                      },
                    ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
      color: Colors.white,
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: Colors.grey),
              onPressed: _pickImage,
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                decoration: InputDecoration(
                  hintText: '輸入訊息...',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                  filled: true,
                  fillColor: Colors.grey[200],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24.0),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: const Color(0xFF364970),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white, size: 20),
                onPressed: _handleSendPressed,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Message message) {
    final isMe = message.isSentByMe;
    final align = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final bgColor = isMe ? const Color(0xFF364970) : Colors.grey[300];
    final textColor = isMe ? Colors.white : Colors.black;

    return Column(
      crossAxisAlignment: align,
      children: [
        Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe) ...[
              // 🟢 修正：顯示對方頭貼
              CircleAvatar(
                radius: 16,
                backgroundColor: Colors.grey,
                backgroundImage: (widget.targetAvatarUrl != null && widget.targetAvatarUrl!.isNotEmpty)
                    ? NetworkImage(widget.targetAvatarUrl!)
                    : null,
                child: (widget.targetAvatarUrl == null || widget.targetAvatarUrl!.isEmpty)
                    ? const Icon(Icons.person, color: Colors.white, size: 20)
                    : null,
              ),
              const SizedBox(width: 8),
            ],
            
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.7,
              ),
              margin: const EdgeInsets.only(bottom: 8.0),
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(0),
                  bottomRight: isMe ? const Radius.circular(0) : const Radius.circular(16),
                ),
              ),
              child: _buildMessageContent(message, textColor),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessageContent(Message message, Color textColor) {
    if (message.type == MessageType.localImage && message.localImageFile != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8.0),
        child: Image.file(message.localImageFile!, fit: BoxFit.cover),
      );
    }
    if (message.type == MessageType.image) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8.0),
        child: Image.network(
          message.content,
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => const Icon(Icons.broken_image, size: 50, color: Colors.white),
        ),
      );
    }
    return Text(
      message.content,
      style: TextStyle(color: textColor, fontSize: 16),
    );
  }
}