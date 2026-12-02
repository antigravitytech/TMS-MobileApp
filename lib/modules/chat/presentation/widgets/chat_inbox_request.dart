part of '../chat_screens.dart';

extension _InboxRequest on _InboxState {
  Widget _requestCard(ChatRequest request) => DesignCard(
    color: context.background,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        _label(context.tr('chat.chat_request')),
        Row(
          spacing: 12,
          children: [
            DesignAvatar(
              request.row.initials,
              color: chatColor(request.row.color),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${request.row.name} · ${context.tr(request.role)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  DesignLabel(request.detail),
                ],
              ),
            ),
          ],
        ),
        Row(
          spacing: 8,
          children: [
            for (final accept in [true, false])
              Expanded(
                child: DesignButton(
                  context.tr(accept ? 'chat.accept' : 'chat.decline'),
                  secondary: !accept,
                  onPressed: () => respond(request, accept: accept),
                ),
              ),
          ],
        ),
        DesignLabel(context.tr(request.note)),
      ],
    ),
  );
}
