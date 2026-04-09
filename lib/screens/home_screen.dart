import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../models/chat_models.dart';
import '../ui/theme.dart';
import '../services/api_service.dart';
import '../services/chat_firestore_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Message> _messages = [];
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocus = FocusNode();

  bool _isGenerating = false;
  Timer? _streamTimer;

  bool _stickToBottom = true;
  static const double _stickThreshold = 80;

  /// Chats vindos do Firestore (metadados; mensagens carregam ao abrir).
  List<ChatSession> _remoteChats = [];
  StreamSubscription<List<ChatSession>>? _chatsSub;

  String? _currentChatId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      ChatFirestoreService.syncUserProfile(u);
      _chatsSub = ChatFirestoreService.chatSummariesStream(u.uid).listen(
        (list) {
          if (mounted) setState(() => _remoteChats = list);
        },
        onError: (Object e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Erro ao carregar histórico: $e')),
            );
          }
        },
      );
    });
  }

  @override
  void dispose() {
    _chatsSub?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    _streamTimer?.cancel();
    super.dispose();
  }

  /// Histórico na lateral: remoto + conversa atual ainda não salva no servidor.
  List<ChatSession> _sidebarChats() {
    final list = List<ChatSession>.from(_remoteChats);
    if (_currentChatId != null && _messages.isNotEmpty) {
      final inRemote = list.any((c) => c.id == _currentChatId);
      if (!inRemote) {
        final firstUser = _messages.firstWhere(
          (m) => m.sender == Sender.user,
          orElse: () => Message(id: '', sender: Sender.user, text: 'Nova conversa'),
        );
        var title = firstUser.text;
        if (title.length > 40) title = '${title.substring(0, 40)}...';
        final createdAt =
            _messages.map((m) => m.time).reduce((a, b) => a.isBefore(b) ? a : b);
        list.insert(
          0,
          ChatSession(
            id: _currentChatId!,
            title: title,
            createdAt: createdAt,
            messages: List<Message>.from(_messages),
          ),
        );
      }
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            chatHistory: _sidebarChats(),
            currentChatId: _currentChatId,
            onNewChat: _newChat,
            onSelectChat: _loadChat,
            onDeleteChat: _deleteChat,
          ),
          Expanded(
            child: Column(
              children: [
                PreferredSize(
                  preferredSize: const Size.fromHeight(56),
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: AppTheme.border)),
                    ),
                    child: AppBar(
                      titleSpacing: 12,
                      title: Row(
                        children: [
                          const _BrandAvatar(),
                          const SizedBox(width: 10),
                          const Text('SmartConta'),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: cs.primary.withOpacity(.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: cs.primary.withOpacity(.35)),
                            ),
                            child: Text('beta', style: TextStyle(color: cs.primary, fontSize: 12)),
                          ),
                        ],
                      ),
                      actions: [
                        if (user != null)
                          Row(
                            children: [
                              Text(user.email ?? '',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.textDim)),
                              const SizedBox(width: 8),
                              const CircleAvatar(
                                radius: 14,
                                backgroundColor: AppTheme.surface2,
                                child: Icon(Icons.person_outline, size: 16, color: Colors.white),
                              ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Sair',
                                child: IconButton(
                                  onPressed: () async => FirebaseAuth.instance.signOut(),
                                  icon: const Icon(Icons.logout),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Column(
                        children: [
                          Expanded(child: _buildMessagesArea()),
                          const _Hairline(),
                          _Composer(
                            controller: _controller,
                            focusNode: _inputFocus,
                            isGenerating: _isGenerating,
                            onStop: _stopStreaming,
                            onSend: () => _send(_controller.text),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesArea() {
    final showSuggestions = _messages.isEmpty && !_isGenerating;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis != Axis.vertical) return false;
            final distanceFromBottom = n.metrics.maxScrollExtent - n.metrics.pixels;
            final shouldStick = distanceFromBottom <= _stickThreshold;
            if (shouldStick != _stickToBottom) _stickToBottom = shouldStick;
            return false;
          },
          child: ListView.builder(
            controller: _scrollController,
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 130),
            itemCount: _messages.length + (_isGenerating ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isGenerating && index == _messages.length) return const _TypingIndicator();
              final m = _messages[index];
              final streamingAssistant = _isGenerating &&
                  index == _messages.length - 1 &&
                  m.sender == Sender.assistant;
              return MessageBubble(
                message: m,
                isStreamingPlainText: streamingAssistant,
                onCopy: () => _copy(m.text),
              );
            },
          ),
        ),
        if (showSuggestions) _SuggestionsPanel(onTap: _send),
      ],
    );
  }

  Future<void> _newChat() async {
    await _saveCurrentChat();

    if (!mounted) return;
    setState(() {
      _currentChatId = DateTime.now().millisecondsSinceEpoch.toString();
      _messages.clear();
    });
    _controller.clear();
    _stickToBottom = true;
    _scrollBottom(force: true);
    _inputFocus.requestFocus();
  }

  Future<void> _saveCurrentChat() async {
    if (_messages.isEmpty || _currentChatId == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final firstUserMessage = _messages.firstWhere(
      (m) => m.sender == Sender.user,
      orElse: () => Message(id: '', sender: Sender.user, text: 'Nova conversa'),
    );

    var title = firstUserMessage.text;
    if (title.length > 40) title = '${title.substring(0, 40)}...';

    final createdAt =
        _messages.map((m) => m.time).reduce((a, b) => a.isBefore(b) ? a : b);

    final session = ChatSession(
      id: _currentChatId!,
      title: title,
      createdAt: createdAt,
      messages: List<Message>.from(_messages),
    );

    try {
      await ChatFirestoreService.persistFullChat(user.uid, session);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível salvar o histórico: $e')),
        );
      }
    }
  }

  Future<void> _loadChat(ChatSession session) async {
    if (_currentChatId != null && _messages.isNotEmpty) {
      await _saveCurrentChat();
    }

    if (!mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    var msgs = session.messages;
    if (msgs.isEmpty && user != null) {
      try {
        msgs = await ChatFirestoreService.loadMessages(user.uid, session.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
        return;
      }
    }

    if (!mounted) return;
    setState(() {
      _currentChatId = session.id;
      _messages
        ..clear()
        ..addAll(msgs);
    });
    _stickToBottom = true;
    _scrollBottom(force: true);
  }

  Future<void> _deleteChat(ChatSession chat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.border),
        ),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0x33F59E0B),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x55F59E0B)),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFBBF24), size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Apagar conversa?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Esta conversa será removida do seu histórico. Essa ação não pode ser desfeita.',
          style: TextStyle(
            color: Color(0xFFB8C5D4),
            fontSize: 14.5,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF9FB0C2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: const Text('Cancelar', style: TextStyle(fontWeight: FontWeight.w500)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF7F1D1D),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Apagar', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    final inRemote = _remoteChats.any((c) => c.id == chat.id);

    if (inRemote && user != null) {
      try {
        await ChatFirestoreService.deleteChat(user.uid, chat.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao apagar: $e')),
          );
        }
        return;
      }
    }

    if (!mounted) return;

    if (_currentChatId == chat.id) {
      _streamTimer?.cancel();
      _streamTimer = null;
      setState(() {
        _isGenerating = false;
        _messages.clear();
        _currentChatId = DateTime.now().millisecondsSinceEpoch.toString();
      });
      _controller.clear();
      _scrollBottom(force: true);
    }
  }

  void _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _isGenerating) return;

    if (_currentChatId == null) {
      _currentChatId = DateTime.now().millisecondsSinceEpoch.toString();
    }

    setState(() {
      _messages.add(Message(id: UniqueKey().toString(), sender: Sender.user, text: text));
      _controller.clear();
      _isGenerating = true;
    });
    _stickToBottom = true;
    _scrollBottom(force: true);

    try {
      final response = await ApiService.sendQuery(text);
      _startStreaming(response.answer);
    } catch (e) {
      _startStreaming('Desculpe, ocorreu um erro ao processar sua pergunta: $e\n\nTente novamente em alguns instantes.');
    }
  }

  void _stopStreaming() {
    _streamTimer?.cancel();
    _streamTimer = null;
    setState(() => _isGenerating = false);
    _scrollBottom(force: true);
    unawaited(_saveCurrentChat());
  }

  void _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copiado')));
  }

  void _startStreaming(String full) {
    final id = UniqueKey().toString();
    setState(() {
      _messages.add(Message(id: id, sender: Sender.assistant, text: ''));
    });
    _scrollBottom(force: true);

    final runes = full.runes.toList();
    var i = 0;

    _streamTimer?.cancel();
    _streamTimer = Timer.periodic(const Duration(milliseconds: 14), (timer) {
      if (!_isGenerating) { timer.cancel(); return; }
      if (i >= runes.length) {
        timer.cancel();
        setState(() => _isGenerating = false);
        _scrollBottom(force: true);
        unawaited(_saveCurrentChat());
        return;
      }
      final visible = String.fromCharCodes(runes.sublist(0, i + 1));
      setState(() {
        final last = _messages.lastIndexWhere((m) => m.id == id);
        if (last != -1) _messages[last] = _messages[last].copyWith(text: visible);
      });
      i++;
      _scrollBottom();
    });
  }

  void _scrollBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      if (!force && !_stickToBottom) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }
}

/* ---------- Componentes UI ---------- */

class _BrandAvatar extends StatelessWidget {
  const _BrandAvatar({this.radius = 16});
  final double radius;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.brand,
        border: Border.all(color: Colors.black.withOpacity(.25), width: 0.5),
      ),
      padding: const EdgeInsets.all(3),
      child: ClipOval(
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: Colors.transparent,
            child: Center(
              child: Icon(Icons.calculate_outlined, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();
  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 1,
      child: DecoratedBox(decoration: BoxDecoration(color: AppTheme.border)));
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.isGenerating,
    required this.onStop,
    required this.onSend,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isGenerating;
  final VoidCallback onStop;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: focusNode,
      builder: (context, _) {
        final focused = focusNode.hasFocus;
        return SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: focused ? AppTheme.brand : AppTheme.border,
                      width: focused ? 1.4 : 1,
                    ),
                    boxShadow: focused
                        ? [BoxShadow(
                            blurRadius: 20, offset: const Offset(0, 6),
                            color: AppTheme.brand.withOpacity(.20))]
                        : null,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48, maxHeight: 180),
                    child: Theme(
                      // Evita hint duplicado/sobreposto na web (tema global usa filled: true).
                      data: Theme.of(context).copyWith(
                        inputDecorationTheme: InputDecorationTheme(
                          filled: false,
                          fillColor: Colors.transparent,
                          hintStyle: TextStyle(
                            color: AppTheme.textDim.withValues(alpha: 0.9),
                            fontSize: 15.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        minLines: 1,
                        maxLines: null,
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.35,
                          color: Colors.white,
                        ),
                        cursorColor: AppTheme.brand,
                        keyboardAppearance: Brightness.dark,
                        decoration: const InputDecoration(
                          hintText:
                              'Descreva sua dúvida contábil. Ex.: resumo do DAS de agosto',
                          isCollapsed: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintMaxLines: 2,
                        ),
                        onSubmitted: (_) => onSend(),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (isGenerating)
                FilledButton.tonalIcon(
                  onPressed: onStop,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Parar'),
                )
              else
                FilledButton.icon(
                  onPressed: onSend,
                  icon: const Icon(Icons.send),
                  label: const Text('Enviar'),
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.all(cs.primary),
                    foregroundColor: WidgetStateProperty.all(Colors.white),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SuggestionsPanel extends StatelessWidget {
  const _SuggestionsPanel({required this.onTap});
  final void Function(String) onTap;
  static const List<String> items = [
    'Quais são as top 5 naturezas jurídicas?',
    'Gerar resumo do DAS deste mês',
    'Checklist para fechamento contábil',
    'Como emitir guia de FGTS?',
    'Interpretar um extrato bancário (CSV)',
    'Quais documentos para a ECD/ECF-2025?',
    'Passo a passo para NFS-e',
  ];
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
          boxShadow: [BoxShadow(blurRadius: 16, offset: const Offset(0,6),
              color: Colors.black.withOpacity(.25))],
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Wrap(
            spacing: 10, runSpacing: 10,
            children: items.map((label) => _SuggestionChip(
              label: label, onTap: () => onTap(label))).toList(),
          ),
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});
  final String label; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.forward_outlined, size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white)),
        ]),
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.onCopy,
    this.isStreamingPlainText = false,
  });

  final Message message;
  final VoidCallback onCopy;
  /// Na web, [SelectableText] + updates rápidos duplicam texto; durante o stream usamos [Text].
  final bool isStreamingPlainText;

  bool get isUser => message.sender == Sender.user;

  static MarkdownStyleSheet _markdownStyle() {
    const base = TextStyle(
      color: Colors.white,
      fontSize: 15.5,
      height: 1.45,
    );
    return MarkdownStyleSheet(
      p: base,
      strong: base.copyWith(fontWeight: FontWeight.w700),
      code: TextStyle(
        color: const Color(0xFFE6EDF3),
        fontSize: 13,
        height: 1.4,
        fontFamily: 'monospace',
        backgroundColor: Colors.black.withValues(alpha: 0.35),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFF0D1117),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      blockSpacing: 10,
      listBullet: base.copyWith(color: AppTheme.brand),
    );
  }

  Widget _messageContent() {
    const plainStyle = TextStyle(height: 1.45, fontSize: 15.5, color: Colors.white);

    if (isUser) {
      return SelectionArea(
        child: Text(message.text, style: plainStyle),
      );
    }

    if (isStreamingPlainText || message.text.trim().isEmpty) {
      return Text(message.text, style: plainStyle);
    }

    return MarkdownBody(
      data: message.text,
      selectable: true,
      shrinkWrap: true,
      styleSheet: _markdownStyle(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final align = isUser ? MainAxisAlignment.end : MainAxisAlignment.start;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: align,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[const _AvatarBot(), const SizedBox(width: 8)],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? null : AppTheme.surface2,
                gradient: isUser
                    ? const LinearGradient(
                        colors: [Color(0xFF1BA6E8), Color(0xFF0C7BB6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                border: Border.all(color: isUser ? Colors.transparent : AppTheme.border),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isUser ? 14 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 14),
                ),
                boxShadow: isUser
                    ? [
                        BoxShadow(
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                          color: Colors.black.withValues(alpha: 0.25),
                        ),
                      ]
                    : null,
              ),
              child: _messageContent(),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
          if (isUser) const CircleAvatar(radius: 14, child: Icon(Icons.person_outline, size: 16)),
          if (!isUser) const SizedBox(width: 6),
          if (!isUser)
            IconButton(
              tooltip: 'Copiar',
              icon: const Icon(Icons.copy_all_outlined, size: 18),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}

class _AvatarBot extends StatelessWidget {
  const _AvatarBot();
  @override
  Widget build(BuildContext context) {
    return const CircleAvatar(
      radius: 14, backgroundColor: AppTheme.surface2,
      child: Icon(Icons.smart_toy_outlined, size: 16, color: Colors.white),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// Onda 0..1 com pico deslocado por bolinha (efeito “cascata”).
  double _wave(int index, double t) {
    final phase = t * 2 * math.pi + index * (2 * math.pi / 3);
    return ((math.sin(phase) + 1) / 2).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _AvatarBot(),
          const SizedBox(width: 8),
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final t = _pulse.value;
              final glow = 0.22 + 0.18 * ((math.sin(t * 2 * math.pi) + 1) / 2);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Color.lerp(AppTheme.border, AppTheme.brand, glow)!,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                      color: AppTheme.brand.withValues(alpha: 0.08 + 0.1 * glow),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      _animatedDot(i, t),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _animatedDot(int index, double t) {
    final w = _wave(index, t);
    final opacity = 0.38 + 0.62 * w;
    final scale = 0.72 + 0.28 * w;
    return Transform.scale(
      scale: scale,
      alignment: Alignment.center,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppTheme.brand,
            shape: BoxShape.circle,
            boxShadow: w > 0.55
                ? [
                    BoxShadow(
                      blurRadius: 8,
                      spreadRadius: 0.2,
                      color: AppTheme.brand.withValues(alpha: 0.35 * w),
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.chatHistory,
    required this.currentChatId,
    required this.onNewChat,
    required this.onSelectChat,
    required this.onDeleteChat,
  });

  final List<ChatSession> chatHistory;
  final String? currentChatId;
  final VoidCallback onNewChat;
  final void Function(ChatSession) onSelectChat;
  final Future<void> Function(ChatSession) onDeleteChat;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: AppTheme.bg,
        border: Border(right: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onNewChat,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo Chat'),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.all(AppTheme.surface),
                  foregroundColor: WidgetStateProperty.all(Colors.white),
                  padding: WidgetStateProperty.all(
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Histórico',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDim,
                ),
              ),
            ),
          ),
          Expanded(
            child: chatHistory.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Nenhuma conversa ainda',
                        style: TextStyle(color: AppTheme.textDim, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: chatHistory.length,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    itemBuilder: (context, index) {
                      final chat = chatHistory[index];
                      final isSelected = chat.id == currentChatId;
                      return _ChatHistoryItem(
                        chat: chat,
                        isSelected: isSelected,
                        onTap: () => onSelectChat(chat),
                        onDelete: () => onDeleteChat(chat),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChatHistoryItem extends StatelessWidget {
  const _ChatHistoryItem({
    required this.chat,
    required this.isSelected,
    required this.onTap,
    required this.onDelete,
  });

  final ChatSession chat;
  final bool isSelected;
  final VoidCallback onTap;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 16,
                          color: isSelected ? AppTheme.brand : AppTheme.textDim,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            chat.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: isSelected ? Colors.white : AppTheme.textDim,
                              fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Tooltip(
                message: 'Apagar conversa',
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  icon: Icon(
                    Icons.delete_outline,
                    color: isSelected ? AppTheme.textDim : AppTheme.textDim.withValues(alpha: 0.7),
                  ),
                  onPressed: () => onDelete(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
