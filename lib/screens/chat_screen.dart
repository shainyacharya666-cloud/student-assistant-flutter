import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../services/ai_service.dart';
import '../services/chat_repository.dart';
import '../services/student_preferences.dart';
import '../widgets/message_bubble.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.userId,
    required this.onSignOut,
    required this.onToggleTheme,
    required this.isDarkTheme,
    this.aiService,
    this.chatRepository,
    this.preferences,
  });

  final String userId;
  final Future<void> Function() onSignOut;
  final VoidCallback onToggleTheme;
  final bool isDarkTheme;
  final AiChatService? aiService;
  final ChatRepository? chatRepository;
  final StudentPreferences? preferences;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

enum _MenuAction { search, clear, favorites, theme, signOut }

class _ChatScreenState extends State<ChatScreen> {
  static const _subjects = [
    'General',
    'Mathematics',
    'Science',
    'Programming',
    'History',
    'Language arts',
  ];
  static const _studyModes = ['Explain', 'Quiz', 'Summarize'];

  final _controller = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final AiChatService _aiService;
  late final ChatRepository _chatRepository;
  late final StudentPreferences _preferences;
  final List<ChatMessage> _messages = [];
  List<ChatConversation> _conversations = [];
  Map<String, String> _favorites = {};
  String? _activeConversationId;
  String _subject = _subjects.first;
  String _studyMode = _studyModes.first;
  String _searchQuery = '';
  double _fontSize = 16;
  int _messageIdCounter = 0;
  bool _isLoading = false;
  bool _isLoadingHistory = true;
  bool _isSearchVisible = false;
  bool _storageFailed = false;

  @override
  void initState() {
    super.initState();
    _aiService = widget.aiService ?? AiService();
    _chatRepository = widget.chatRepository ?? FirestoreChatRepository();
    _preferences = widget.preferences ?? StudentPreferences();
    _loadStudentData();
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadStudentData() async {
    try {
      final results = await Future.wait<Object?>([
        _preferences.loadFavorites(widget.userId),
        _preferences.loadFontSize(widget.userId),
        _preferences.loadActiveConversation(widget.userId),
        _chatRepository.listConversations(widget.userId),
      ]);
      final favorites = results[0] as Map<String, String>;
      final fontSize = results[1] as double;
      final activeId = results[2] as String?;
      final conversations = results[3] as List<ChatConversation>;
      final activeConversation = conversations
          .where((conversation) => conversation.id == activeId)
          .firstOrNull;
      final messages = activeConversation == null
          ? <ChatMessage>[]
          : await _chatRepository.loadMessages(
              widget.userId,
              activeConversation.id,
            );

      if (!mounted) return;
      setState(() {
        _favorites = favorites;
        _fontSize = fontSize.clamp(14, 26);
        _conversations = conversations;
        _activeConversationId = activeConversation?.id;
        _messages
          ..clear()
          ..addAll(
            messages.map(
              (message) =>
                  !message.isUser &&
                      message.text.isEmpty &&
                      message.errorMessage == null
                  ? message.copyWith(
                      errorMessage: 'This response was interrupted. Retry it.',
                    )
                  : message,
            ),
          );
        _storageFailed = false;
      });
      if (activeConversation == null && activeId != null) {
        await _preferences.saveActiveConversation(widget.userId, null);
      }
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showStorageError('load');
    } finally {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _refreshConversations() async {
    try {
      final conversations = await _chatRepository.listConversations(
        widget.userId,
      );
      if (mounted) setState(() => _conversations = conversations);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showStorageError('load');
    }
  }

  Future<void> _saveMessage(ChatMessage message) async {
    if (_storageFailed) return;
    try {
      var conversationId = _activeConversationId;
      if (conversationId == null) {
        final title = _messages
            .firstWhere((item) => item.isUser)
            .text
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        conversationId = await _chatRepository.createConversation(
          widget.userId,
          title.length > 60 ? '${title.substring(0, 57)}...' : title,
        );
        _activeConversationId = conversationId;
        await _preferences.saveActiveConversation(
          widget.userId,
          conversationId,
        );
      }
      await _chatRepository.saveMessage(widget.userId, conversationId, message);
      await _refreshConversations();
    } catch (error, stackTrace) {
      _storageFailed = true;
      _reportError(error, stackTrace);
      if (mounted) _showStorageError('save');
    }
  }

  Future<void> _selectConversation(ChatConversation conversation) async {
    if (_isLoading || _isLoadingHistory) return;
    setState(() {
      _isLoadingHistory = true;
      _storageFailed = false;
    });
    try {
      final messages = await _chatRepository.loadMessages(
        widget.userId,
        conversation.id,
      );
      await _preferences.saveActiveConversation(widget.userId, conversation.id);
      if (!mounted) return;
      setState(() {
        _activeConversationId = conversation.id;
        _messages
          ..clear()
          ..addAll(
            messages.map(
              (message) =>
                  !message.isUser &&
                      message.text.isEmpty &&
                      message.errorMessage == null
                  ? message.copyWith(
                      errorMessage: 'This response was interrupted. Retry it.',
                    )
                  : message,
            ),
          );
      });
      if (MediaQuery.sizeOf(context).width <= 850) {
        Navigator.of(context).pop();
      }
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showStorageError('load');
    } finally {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _startNewConversation() async {
    if (_isLoading) return;
    setState(() {
      _activeConversationId = null;
      _storageFailed = false;
      _messages.clear();
      _searchQuery = '';
      _searchController.clear();
      _isSearchVisible = false;
    });
    try {
      await _preferences.saveActiveConversation(widget.userId, null);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showNotice('Could not save the active conversation.');
    }
    if (!mounted) return;
    if (MediaQuery.sizeOf(context).width <= 850 &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _clearConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear conversation?'),
        content: const Text(
          'This removes all messages in this conversation and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    if (_activeConversationId != null) {
      try {
        await _chatRepository.clearMessages(
          widget.userId,
          _activeConversationId!,
        );
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
        if (mounted) _showStorageError('clear');
        return;
      }
    }
    setState(() {
      _messages.clear();
      _searchQuery = '';
      _searchController.clear();
    });
    _showNotice('Conversation cleared.');
  }

  Future<void> _sendMessage({
    String? question,
    String? existingUserId,
    String? existingResponseId,
  }) async {
    final text = (question ?? _controller.text).trim();
    if (text.isEmpty || _isLoading || _isLoadingHistory) return;

    final now = DateTime.now();
    final userIndex = existingUserId == null
        ? _messages.length
        : _messages.indexWhere((message) => message.id == existingUserId);
    if (userIndex < 0) return;

    final userMessage = existingUserId == null
        ? ChatMessage(
            id: _newMessageId(),
            text: text,
            isUser: true,
            timestamp: now,
          )
        : _messages[userIndex].copyWith(text: text);
    final responseIndex = existingResponseId == null
        ? -1
        : _messages.indexWhere((message) => message.id == existingResponseId);
    final responseMessage = responseIndex < 0
        ? ChatMessage(
            id: _newMessageId(),
            text: '',
            isUser: false,
            timestamp: now,
            isStreaming: true,
            replyToId: userMessage.id,
          )
        : _messages[responseIndex].copyWith(
            text: '',
            isStreaming: true,
            clearError: true,
          );

    setState(() {
      if (existingUserId == null) {
        _messages.add(userMessage);
      } else {
        _messages[userIndex] = userMessage;
      }
      if (responseIndex < 0) {
        _messages.add(responseMessage);
      } else {
        _messages[responseIndex] = responseMessage;
      }
      _isLoading = true;
      _storageFailed = false;
    });
    if (question == null) _controller.clear();
    _scrollToBottom();

    final contextMessages = _messages
        .take(userIndex)
        .where((message) => message.errorMessage == null)
        .map(
          (message) => {
            'role': message.isUser ? 'user' : 'assistant',
            'content': message.text,
          },
        )
        .toList();

    await _saveMessage(userMessage);
    await _saveMessage(responseMessage);

    var responseText = '';
    try {
      await for (final chunk in _aiService.streamResponse(
        question: text,
        subject: _subject,
        studyMode: _studyMode,
        context: contextMessages,
      )) {
        responseText += chunk;
        if (!mounted) return;
        setState(() {
          final index = _messages.indexWhere(
            (message) => message.id == responseMessage.id,
          );
          if (index != -1) {
            _messages[index] = responseMessage.copyWith(
              text: responseText,
              isStreaming: true,
            );
          }
        });
        _scrollToBottom();
      }
      if (responseText.trim().isEmpty) {
        throw const AiException('The AI service returned an empty response.');
      }
      final completed = responseMessage.copyWith(
        text: responseText,
        isStreaming: false,
      );
      _replaceMessage(completed);
      await _saveMessage(completed);
    } on AiException catch (error) {
      await _finishWithError(responseMessage, responseText, error.message);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      await _finishWithError(
        responseMessage,
        responseText,
        'Could not reach the AI. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  Future<void> _finishWithError(
    ChatMessage responseMessage,
    String responseText,
    String error,
  ) async {
    final failed = responseMessage.copyWith(
      text: responseText,
      isStreaming: false,
      errorMessage: error,
    );
    _replaceMessage(failed);
    await _saveMessage(failed);
  }

  void _replaceMessage(ChatMessage message) {
    if (!mounted) return;
    setState(() {
      final index = _messages.indexWhere((item) => item.id == message.id);
      if (index != -1) _messages[index] = message;
    });
  }

  Future<void> _editFailedQuestion(ChatMessage response) async {
    final question = _messages
        .where((message) => message.id == response.replyToId)
        .firstOrNull;
    if (question == null) return;
    var editedText = question.text;
    final updatedQuestion = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit your question'),
        content: TextFormField(
          autofocus: true,
          initialValue: question.text,
          minLines: 1,
          maxLines: 5,
          onChanged: (value) => editedText = value,
          decoration: const InputDecoration(labelText: 'Question'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, editedText.trim()),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (updatedQuestion == null || updatedQuestion.isEmpty || !mounted) return;
    await _sendMessage(
      question: updatedQuestion,
      existingUserId: question.id,
      existingResponseId: response.id,
    );
  }

  Future<void> _retry(ChatMessage response) async {
    final question = _messages
        .where((message) => message.id == response.replyToId)
        .firstOrNull;
    if (question == null) return;
    await _sendMessage(
      question: question.text,
      existingUserId: question.id,
      existingResponseId: response.id,
    );
  }

  Future<void> _copyResponse(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) _showNotice('Response copied.');
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showNotice('Could not copy the response.');
    }
  }

  Future<void> _toggleFavorite(ChatMessage message) async {
    if (message.text.isEmpty) return;
    final favorites = Map<String, String>.from(_favorites);
    if (favorites.containsKey(message.id)) {
      favorites.remove(message.id);
    } else {
      favorites[message.id] = message.text;
    }
    setState(() => _favorites = favorites);
    try {
      await _preferences.saveFavorites(widget.userId, favorites);
      _showNotice(
        favorites.containsKey(message.id)
            ? 'Response saved to favorites.'
            : 'Response removed from favorites.',
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showNotice('Could not update favorites on this device.');
    }
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Favorite responses'),
          content: SizedBox(
            width: 480,
            child: _favorites.isEmpty
                ? const Text('Saved responses will appear here.')
                : ListView(
                    shrinkWrap: true,
                    children: _favorites.entries
                        .map(
                          (entry) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              entry.value,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove favorite',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final favorites = Map<String, String>.from(
                                  _favorites,
                                )..remove(entry.key);
                                setState(() => _favorites = favorites);
                                setDialogState(() {});
                                try {
                                  await _preferences.saveFavorites(
                                    widget.userId,
                                    favorites,
                                  );
                                } catch (error, stackTrace) {
                                  _reportError(error, stackTrace);
                                  if (mounted) {
                                    _showNotice(
                                      'Could not update favorites on this device.',
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeFontSize(double change) async {
    final size = (_fontSize + change).clamp(14, 26).toDouble();
    setState(() => _fontSize = size);
    try {
      await _preferences.saveFontSize(widget.userId, size);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      if (mounted) _showNotice('Could not save the text size setting.');
    }
  }

  void _toggleSearch() {
    setState(() {
      _isSearchVisible = !_isSearchVisible;
      if (!_isSearchVisible) {
        _searchQuery = '';
        _searchController.clear();
      }
    });
  }

  List<ChatMessage> get _visibleMessages {
    if (_searchQuery.trim().isEmpty) return _messages;
    final query = _searchQuery.toLowerCase();
    return _messages
        .where((message) => message.text.toLowerCase().contains(query))
        .toList();
  }

  String _newMessageId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_messageIdCounter++}';

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showStorageError(String operation) {
    final message = switch (operation) {
      'load' => 'Could not load chat history. Check your connection and retry.',
      'clear' => 'Could not clear this conversation. Please try again.',
      _ => 'Could not save this conversation. Check your connection and retry.',
    };
    _showNotice(message);
  }

  void _showNotice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _reportError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
  }

  void _handleMenuAction(_MenuAction action) {
    switch (action) {
      case _MenuAction.search:
        _toggleSearch();
      case _MenuAction.clear:
        _clearConversation();
      case _MenuAction.favorites:
        _showFavorites();
      case _MenuAction.theme:
        widget.onToggleTheme();
      case _MenuAction.signOut:
        widget.onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width > 850;
    return Scaffold(
      drawer: isWide
          ? null
          : Drawer(child: SafeArea(child: _buildHistoryPanel())),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isWide
            ? null
            : Builder(
                builder: (context) => IconButton(
                  tooltip: 'Chat history',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                ),
              ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.school_rounded),
            SizedBox(width: 8),
            Text('AI Student Assistant'),
          ],
        ),
        centerTitle: !isWide,
        actions: [
          IconButton(
            tooltip: 'New conversation',
            onPressed: _isLoading ? null : _startNewConversation,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          PopupMenuButton<_MenuAction>(
            tooltip: 'More options',
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _MenuAction.search,
                child: ListTile(
                  leading: const Icon(Icons.search),
                  title: Text(
                    _isSearchVisible ? 'Close search' : 'Search chat',
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: _MenuAction.clear,
                child: ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text('Clear conversation'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: _MenuAction.favorites,
                child: ListTile(
                  leading: Icon(Icons.star_outline),
                  title: Text('Favorite responses'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: _MenuAction.theme,
                child: ListTile(
                  leading: Icon(
                    widget.isDarkTheme
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                  title: Text(
                    widget.isDarkTheme ? 'Light theme' : 'Dark theme',
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: _MenuAction.signOut,
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Sign out'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                SizedBox(width: 280, child: _buildHistoryPanel()),
                const VerticalDivider(width: 1),
                Expanded(child: _buildConversationPane()),
              ],
            )
          : _buildConversationPane(),
    );
  }

  Widget _buildHistoryPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: FilledButton.icon(
            onPressed: _isLoading ? null : _startNewConversation,
            icon: const Icon(Icons.add),
            label: const Text('New conversation'),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 16, 8),
          child: Text(
            'RECENT CHATS',
            style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 1),
          ),
        ),
        Expanded(
          child: _isLoadingHistory && _conversations.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _conversations.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Your conversations will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _conversations.length,
                  itemBuilder: (context, index) {
                    final conversation = _conversations[index];
                    return ListTile(
                      selected: conversation.id == _activeConversationId,
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(
                        conversation.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _selectConversation(conversation),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildConversationPane() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          children: [
            _buildStudyToolbar(),
            Expanded(child: _buildMessages()),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          SizedBox(
            width: 170,
            child: DropdownButton<String>(
              value: _subject,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              icon: const Icon(Icons.expand_more),
              items: _subjects
                  .map(
                    (subject) => DropdownMenuItem(
                      value: subject,
                      child: Text(subject, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: _isLoading
                  ? null
                  : (subject) {
                      if (subject != null) setState(() => _subject = subject);
                    },
            ),
          ),
          SizedBox(
            width: 150,
            child: DropdownButton<String>(
              value: _studyMode,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              icon: const Icon(Icons.expand_more),
              items: _studyModes
                  .map(
                    (mode) => DropdownMenuItem(value: mode, child: Text(mode)),
                  )
                  .toList(),
              onChanged: _isLoading
                  ? null
                  : (mode) {
                      if (mode != null) setState(() => _studyMode = mode);
                    },
            ),
          ),
          IconButton(
            tooltip: 'Decrease message text size',
            onPressed: _fontSize <= 14 ? null : () => _changeFontSize(-1),
            icon: const Icon(Icons.text_decrease),
          ),
          Text('${_fontSize.toInt()}'),
          IconButton(
            tooltip: 'Increase message text size',
            onPressed: _fontSize >= 26 ? null : () => _changeFontSize(1),
            icon: const Icon(Icons.text_increase),
          ),
          if (_isSearchVisible)
            SizedBox(
              width: 240,
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search this conversation',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
                  isDense: true,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessages() {
    if (_isLoadingHistory && _messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_messages.isEmpty && _searchQuery.isEmpty) return _emptyState();
    final visibleMessages = _visibleMessages;
    if (visibleMessages.isEmpty) {
      return const Center(child: Text('No messages match your search.'));
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      itemCount: visibleMessages.length,
      itemBuilder: (context, index) {
        final message = visibleMessages[index];
        return MessageBubble(
          message: message,
          fontSize: _fontSize,
          isFavorite: _favorites.containsKey(message.id),
          onCopy: () => _copyResponse(message.text),
          onFavorite: () => _toggleFavorite(message),
          onRetry: () => _retry(message),
          onEdit: () => _editFailedQuestion(message),
        );
      },
    );
  }

  Widget _emptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'How can I help you learn today?',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose a question to get started, or write your own.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                        'Explain photosynthesis in simple terms',
                        'Give me a practice algebra problem',
                        'Summarize the causes of World War I',
                      ]
                      .map(
                        (question) => ActionChip(
                          label: Text(question),
                          onPressed: _isLoadingHistory
                              ? null
                              : () => setState(() {
                                  _controller.text = question;
                                  _controller.selection =
                                      TextSelection.collapsed(
                                        offset: question.length,
                                      );
                                }),
                        ),
                      )
                      .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                enabled: !_isLoading && !_isLoadingHistory,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: _isLoading
                      ? 'Assistant is thinking...'
                      : 'Ask a study question...',
                  prefixIcon: const Icon(Icons.edit_outlined),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              width: 52,
              child: FilledButton(
                onPressed: _isLoading || _isLoadingHistory
                    ? null
                    : _sendMessage,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
