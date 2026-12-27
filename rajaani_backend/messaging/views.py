from django.shortcuts import get_object_or_404
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.models import User
from .models import Conversation, ConversationClearance, Message
from .serializers import (
    ConversationListSerializer,
    MessageSerializer,
    SendMessageSerializer,
    StartConversationSerializer,
)


class ConversationListView(APIView):
    """GET /api/messaging/conversations/ — matches messages_screen.dart."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        conversations = Conversation.objects.filter(participants=request.user)

        # A conversation is hidden from this user's list as long as
        # nothing has happened since they cleared it (deleted it) —
        # once a new message bumps updated_at past their cleared_at,
        # it naturally reappears with no extra bookkeeping needed.
        clearances = {
            c.conversation_id: c.cleared_at
            for c in ConversationClearance.objects.filter(
                conversation__in=conversations, user=request.user
            )
        }
        visible_ids = [
            c.id for c in conversations
            if c.id not in clearances or c.updated_at > clearances[c.id]
        ]
        conversations = conversations.filter(id__in=visible_ids)

        serializer = ConversationListSerializer(conversations, many=True, context={"request": request})
        return Response(serializer.data)


class StartConversationView(APIView):
    """
    POST /api/messaging/conversations/start/ — finds an existing 1-1
    conversation between the two users if one exists, otherwise creates
    it. Returns the conversation id so Flutter can navigate straight to
    ChatScreen with it.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = StartConversationSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        recipient = serializer.validated_data["recipient"]
        item_title = serializer.validated_data.get("item_title", "")

        # Look for an existing conversation with EXACTLY these 2 participants.
        existing = (
            Conversation.objects
            .filter(participants=request.user)
            .filter(participants=recipient)
            .first()
        )
        if existing:
            # Deliberately does NOT clear this user's ConversationClearance:
            # restarting a chat with someone shouldn't resurrect messages
            # they already deleted. If the conversation is still hidden
            # from their list (nothing new since they cleared it), it'll
            # simply appear empty from their side until a new message is
            # sent — which is the correct "deleted means deleted" behavior.
            return Response({"conversation_id": existing.id}, status=status.HTTP_200_OK)

        conversation = Conversation.objects.create(item_title=item_title)
        conversation.participants.set([request.user, recipient])
        return Response({"conversation_id": conversation.id}, status=status.HTTP_201_CREATED)


class ConversationMessagesView(APIView):
    """
    GET  /api/messaging/conversations/<id>/messages/  -> list messages
         (only those sent AFTER this user's last clearance, if any — see
         ConversationClearance), and mark the other person's messages as
         read (matches opening a chat in chat_screen.dart implicitly
         marking it read).
    POST /api/messaging/conversations/<id>/messages/  -> send a message.
    Only participants of the conversation can do either.
    """
    permission_classes = [permissions.IsAuthenticated]

    def _get_conversation(self, request, conversation_id):
        conversation = get_object_or_404(Conversation, id=conversation_id)
        if not conversation.participants.filter(pk=request.user.pk).exists():
            # Deliberately 404, not 403 — don't reveal that a conversation
            # with this id exists to someone who isn't part of it.
            from django.http import Http404
            raise Http404
        return conversation

    def get(self, request, conversation_id):
        conversation = self._get_conversation(request, conversation_id)

        # Mark incoming messages as read now that the user opened the chat.
        conversation.messages.filter(is_read=False).exclude(sender=request.user).update(is_read=True)

        messages = conversation.messages.all()
        clearance = ConversationClearance.objects.filter(conversation=conversation, user=request.user).first()
        if clearance:
            # Hides everything up to the point this user last deleted
            # the conversation — this is the actual fix: deleting used to
            # only hide the conversation row, not its old messages, so
            # they'd reappear in full once the conversation was revived.
            messages = messages.filter(created_at__gt=clearance.cleared_at)

        serializer = MessageSerializer(messages, many=True, context={"request": request})
        return Response(serializer.data)

    def post(self, request, conversation_id):
        conversation = self._get_conversation(request, conversation_id)

        serializer = SendMessageSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        message = Message.objects.create(
            conversation=conversation,
            sender=request.user,
            text=serializer.validated_data["text"],
        )
        # Bumps conversation.updated_at so it sorts to the top of the list
        # (and so it naturally reappears in a list for anyone who'd
        # cleared it before — see ConversationListView).
        conversation.save(update_fields=["updated_at"])

        return Response(
            MessageSerializer(message, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


class ConversationDetailView(APIView):
    """
    GET    /api/messaging/conversations/<id>/  — the conversation's own
           metadata (contact name + photo, item_title). chat_screen.dart
           calls this on open to get authoritative, up-to-date contact
           info — including their photo — rather than only trusting
           whatever was passed in navigation from messages_screen.dart
           (which isn't available at all when arriving via "Contacter"
           from item_detail_screen.dart).

    DELETE /api/messaging/conversations/<id>/  — matches "Supprimer" on
           messages_screen.dart. Records a ConversationClearance for the
           requesting user only: hides both the conversation row AND
           every message up to now, from their side only — the OTHER
           participant keeps their full view untouched, same as most
           chat apps. If every participant has now cleared everything
           (no message exists that anyone can still see), the
           conversation and its messages are actually deleted, so
           fully-cleared conversations don't pile up forever in the DB.
    """
    permission_classes = [permissions.IsAuthenticated]

    def _get_conversation(self, request, conversation_id):
        conversation = get_object_or_404(Conversation, id=conversation_id)
        if not conversation.participants.filter(pk=request.user.pk).exists():
            from django.http import Http404
            raise Http404
        return conversation

    def get(self, request, conversation_id):
        conversation = self._get_conversation(request, conversation_id)
        return Response(ConversationListSerializer(conversation, context={"request": request}).data)

    def delete(self, request, conversation_id):
        conversation = self._get_conversation(request, conversation_id)

        clearance, _created = ConversationClearance.objects.get_or_create(
            conversation=conversation, user=request.user
        )
        clearance.save()  # bumps cleared_at (auto_now=True) even if it already existed

        # If EVERY participant now has a clearance that covers all
        # existing messages, there's nothing left for anyone to see —
        # purge the conversation entirely instead of keeping a dead row.
        all_cleared = True
        for participant in conversation.participants.all():
            pc = ConversationClearance.objects.filter(conversation=conversation, user=participant).first()
            if not pc or conversation.messages.filter(created_at__gt=pc.cleared_at).exists():
                all_cleared = False
                break
        if all_cleared:
            conversation.delete()

        return Response(status=status.HTTP_204_NO_CONTENT)
