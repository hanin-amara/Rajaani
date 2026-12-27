import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/messaging_service.dart';
import '../services/profile_service.dart';
import '../services/auth_service.dart' show ApiException;

const _coral = AppColors.primary;
const _pageBg = AppColors.background;
const _avatarBg = AppColors.primarySoft;
const _textDark = AppColors.ink;
const _textGrey = AppColors.muted;

class ChatScreen extends StatefulWidget {
  final int conversationId;
  final String contactName;
  final String itemTitle;
  final String? contactPhotoUrl;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.contactName,
    required this.itemTitle,
    this.contactPhotoUrl,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  List<ChatMessage> _messages = [];

  bool _isLoading = true;
  bool _isSending = false;

  String? _errorMessage;

  late String _contactName;
  String? _contactPhotoUrl;
  String? _myPhotoUrl;

  @override
  void initState() {
    super.initState();

    _contactName = widget.contactName;
    _contactPhotoUrl = widget.contactPhotoUrl;

    _loadEverything();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  // ===========================================================================
  // LOAD CHAT
  // ===========================================================================

  Future<void> _loadEverything() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        MessagingService.getMessages(widget.conversationId),
        MessagingService.getConversationDetail(widget.conversationId),
        ProfileService.getProfile(),
      ]);

      if (!mounted) return;

      final messages = results[0] as List<ChatMessage>;

      final conversation = results[1] as Conversation;

      final profile = results[2] as ProfileResult;

      setState(() {
        _messages = messages;

        if (conversation.contact != null) {
          _contactName = conversation.contact!.fullName;

          _contactPhotoUrl = conversation.contact!.photoUrl;
        }

        _myPhotoUrl = profile.photoUrl;
      });

      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Une erreur est survenue lors du chargement de la conversation.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ===========================================================================
  // SCROLL TO BOTTOM
  // ===========================================================================

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // ===========================================================================
  // SEND MESSAGE
  // ===========================================================================

  Future<void> _handleSend() async {
    final text = _messageController.text.trim();

    if (text.isEmpty || _isSending) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    _messageController.clear();

    try {
      final sent = await MessagingService.sendMessage(
        widget.conversationId,
        text,
      );

      if (!mounted) return;

      setState(() {
        _messages.add(sent);
      });

      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) return;

      // Restore user's text if sending failed
      _messageController.text = text;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: _coral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      _messageController.text = text;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Impossible d’envoyer le message.'),
          backgroundColor: _coral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,

      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),

            Expanded(child: _buildBody()),

            _buildInputArea(),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // HEADER
  // ===========================================================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 16, 12),

      decoration: const BoxDecoration(
        color: Colors.white,

        boxShadow: [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),

      child: Row(
        children: [
          // -------------------------------------------------------------------
          // BACK BUTTON
          // -------------------------------------------------------------------
          Material(
            color: AppColors.field,
            shape: const CircleBorder(),

            child: InkWell(
              customBorder: const CircleBorder(),

              onTap: () {
                Navigator.of(context).pop();
              },

              child: const SizedBox(
                width: 42,
                height: 42,

                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _textDark,
                  size: 18,
                ),
              ),
            ),
          ),

          const SizedBox(width: 11),

          // -------------------------------------------------------------------
          // CONTACT AVATAR
          // -------------------------------------------------------------------
          _buildAvatar(
            photoUrl: _contactPhotoUrl,
            name: _contactName,
            isMine: false,
            radius: 22,
          ),

          const SizedBox(width: 11),

          // -------------------------------------------------------------------
          // CONTACT NAME + ITEM
          // -------------------------------------------------------------------
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  _contactName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: _textDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                if (widget.itemTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),

                  Row(
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        color: _coral,
                        size: 13,
                      ),

                      const SizedBox(width: 5),

                      Expanded(
                        child: Text(
                          widget.itemTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,

                          style: const TextStyle(
                            color: _coral,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // BODY
  // ===========================================================================

  Widget _buildBody() {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_messages.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: _coral,
      backgroundColor: Colors.white,

      onRefresh: _loadEverything,

      child: ListView.builder(
        controller: _scrollController,

        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),

        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),

        itemCount: _messages.length,

        itemBuilder: (context, index) {
          return _buildBubble(_messages[index]);
        },
      ),
    );
  }

  // ===========================================================================
  // LOADING STATE
  // ===========================================================================

  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),

      itemCount: 6,

      itemBuilder: (context, index) {
        final isMine = index % 3 == 0;

        return Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,

          child: Container(
            width: 150 + (index % 2) * 45,
            height: 45,

            margin: const EdgeInsets.only(bottom: 12),

            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // ERROR STATE
  // ===========================================================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 78,
              height: 78,

              decoration: BoxDecoration(
                color: _avatarBg,
                borderRadius: BorderRadius.circular(26),
              ),

              child: const Icon(
                Icons.cloud_off_rounded,
                color: _coral,
                size: 36,
              ),
            ),

            const SizedBox(height: 18),

            const Text(
              'Impossible de charger la conversation',
              textAlign: TextAlign.center,

              style: TextStyle(
                color: _textDark,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _errorMessage!,
              textAlign: TextAlign.center,

              style: const TextStyle(
                color: _textGrey,
                fontSize: 13,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 18),

            ElevatedButton.icon(
              onPressed: _loadEverything,

              icon: const Icon(Icons.refresh_rounded, size: 18),

              label: const Text('Réessayer'),

              style: ElevatedButton.styleFrom(
                backgroundColor: _coral,
                foregroundColor: Colors.white,
                elevation: 0,

                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // EMPTY CHAT
  // ===========================================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 88,
              height: 88,

              decoration: BoxDecoration(
                color: _avatarBg,
                borderRadius: BorderRadius.circular(30),
              ),

              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: _coral,
                size: 42,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Commencez la conversation',
              textAlign: TextAlign.center,

              style: TextStyle(
                color: _textDark,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Envoyez un message à $_contactName '
              'pour échanger au sujet de cet objet.',

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: _textGrey,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // AVATAR
  // ===========================================================================

  Widget _buildAvatar({
    required String? photoUrl,
    required String name,
    required bool isMine,
    double radius = 16,
  }) {
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return CircleAvatar(
      radius: radius,

      backgroundColor: isMine ? AppColors.field : _avatarBg,

      backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,

      child: !hasPhoto
          ? Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',

              style: TextStyle(
                color: isMine ? _textGrey : _coral,

                fontSize: radius * 0.72,

                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }

  // ===========================================================================
  // MESSAGE BUBBLE
  // ===========================================================================

  Widget _buildBubble(ChatMessage message) {
    final isMine = message.senderIsMe;

    final avatar = _buildAvatar(
      photoUrl: isMine ? _myPhotoUrl : _contactPhotoUrl,

      name: isMine ? 'Moi' : _contactName,

      isMine: isMine,

      radius: 16,
    );

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.73,
      ),

      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),

      decoration: BoxDecoration(
        color: isMine ? _coral : Colors.white,

        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),

          topRight: const Radius.circular(18),

          bottomLeft: Radius.circular(isMine ? 18 : 5),

          bottomRight: Radius.circular(isMine ? 5 : 18),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),

            blurRadius: 8,

            offset: const Offset(0, 3),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            message.text,

            style: TextStyle(
              color: isMine ? Colors.white : _textDark,

              fontSize: 13.5,

              height: 1.4,

              fontWeight: FontWeight.w400,
            ),
          ),

          const SizedBox(height: 5),

          Row(
            mainAxisSize: MainAxisSize.min,

            mainAxisAlignment: MainAxisAlignment.end,

            children: [
              Text(
                _formatTime(message.createdAt),

                style: TextStyle(
                  color: isMine ? Colors.white70 : AppColors.subtle,

                  fontSize: 9.5,

                  fontWeight: FontWeight.w500,
                ),
              ),

              if (isMine) ...[
                const SizedBox(width: 4),

                const Icon(
                  Icons.done_all_rounded,
                  color: Colors.white70,
                  size: 13,
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,

        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,

        children: isMine
            ? [Flexible(child: bubble), const SizedBox(width: 7), avatar]
            : [avatar, const SizedBox(width: 7), Flexible(child: bubble)],
      ),
    );
  }

  // ===========================================================================
  // TIME
  // ===========================================================================

  String _formatTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');

    final minute = dt.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  // ===========================================================================
  // MESSAGE INPUT
  // ===========================================================================

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),

      decoration: const BoxDecoration(
        color: Colors.white,

        boxShadow: [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,

        children: [
          // -------------------------------------------------------------------
          // TEXT FIELD
          // -------------------------------------------------------------------
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 46, maxHeight: 120),

              decoration: BoxDecoration(
                color: AppColors.field,

                borderRadius: BorderRadius.circular(23),
              ),

              child: TextField(
                controller: _messageController,

                enabled: !_isSending,

                keyboardType: TextInputType.multiline,

                textInputAction: TextInputAction.newline,

                minLines: 1,
                maxLines: 5,

                style: const TextStyle(color: _textDark, fontSize: 13.5),

                decoration: const InputDecoration(
                  hintText: 'Écrivez votre message...',

                  hintStyle: TextStyle(color: AppColors.subtle, fontSize: 13),

                  prefixIcon: Icon(
                    Icons.chat_outlined,
                    color: AppColors.subtle,

                    size: 20,
                  ),

                  border: InputBorder.none,

                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 13,
                  ),
                ),

                onSubmitted: (value) {
                  if (value.trim().isNotEmpty) {
                    _handleSend();
                  }
                },
              ),
            ),
          ),

          const SizedBox(width: 8),

          // -------------------------------------------------------------------
          // SEND BUTTON
          // -------------------------------------------------------------------
          SizedBox(
            width: 46,
            height: 46,

            child: Material(
              color: _coral,
              shape: const CircleBorder(),

              child: InkWell(
                customBorder: const CircleBorder(),

                onTap: _isSending ? null : _handleSend,

                child: Center(
                  child: _isSending
                      ? const SizedBox(
                          width: 19,
                          height: 19,

                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
