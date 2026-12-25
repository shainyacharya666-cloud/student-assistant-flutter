import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.fontSize,
    this.isFavorite = false,
    this.onCopy,
    this.onFavorite,
    this.onRetry,
    this.onEdit,
  });

  final ChatMessage message;
  final double fontSize;
  final bool isFavorite;
  final VoidCallback? onCopy;
  final VoidCallback? onFavorite;
  final VoidCallback? onRetry;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final alignment = message.isUser
        ? Alignment.centerRight
        : Alignment.centerLeft;
    final bubbleColor = message.isUser
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final width = MediaQuery.of(context).size.width;

    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width < 700 ? width * .88 : 760),
        child: Column(
          crossAxisAlignment: message.isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(message.isUser ? 18 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.text.isNotEmpty)
                    Text(
                      message.text,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: fontSize,
                        color: message.isUser
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  if (message.isStreaming) ...[
                    if (message.text.isNotEmpty) const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          message.text.isEmpty
                              ? 'Assistant is thinking...'
                              : 'Assistant is responding...',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ],
                  if (message.errorMessage case final error?) ...[
                    if (message.text.isNotEmpty) const SizedBox(height: 8),
                    Text(
                      error,
                      style: TextStyle(color: colors.error, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    MaterialLocalizations.of(context).formatTimeOfDay(
                      TimeOfDay.fromDateTime(message.timestamp),
                    ),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: message.isUser
                          ? colors.onPrimaryContainer.withValues(alpha: .7)
                          : colors.onSurfaceVariant.withValues(alpha: .7),
                    ),
                  ),
                ],
              ),
            ),
            if (!message.isUser && !message.isStreaming)
              Wrap(
                spacing: 2,
                children: [
                  if (message.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Copy response',
                      visualDensity: VisualDensity.compact,
                      onPressed: onCopy,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  IconButton(
                    tooltip: isFavorite
                        ? 'Remove from favorites'
                        : 'Save to favorites',
                    visualDensity: VisualDensity.compact,
                    onPressed: onFavorite,
                    icon: Icon(
                      isFavorite ? Icons.star : Icons.star_border_rounded,
                      size: 19,
                    ),
                  ),
                  if (message.errorMessage != null) ...[
                    TextButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                    ),
                    TextButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit question'),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
