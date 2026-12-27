from django.conf import settings
from django.db import models


class Conversation(models.Model):
    """
    A conversation between exactly 2 users, matching the 1-1 chat screens
    in Flutter (messages_screen.dart / chat_screen.dart). Uses a
    ManyToManyField (rather than two separate FKs) so the same logic can
    extend to group chats later without a schema change.

    item_title is a plain text field for now (matches the "Iphone 14 pro
    noir" subtitle under the contact name in chat_screen.dart) — once a
    real Items app exists, this can become a ForeignKey to that model
    instead. Kept optional/blank since not every conversation needs to
    reference an item.
    """
    participants = models.ManyToManyField(settings.AUTH_USER_MODEL, related_name="conversations")
    item_title = models.CharField(max_length=150, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)  # bumped on every new message — used for sort order

    class Meta:
        ordering = ["-updated_at"]

    def other_participant(self, user):
        """The person on the other side of the conversation from `user`."""
        return self.participants.exclude(pk=user.pk).first()

    def __str__(self):
        names = ", ".join(u.email for u in self.participants.all())
        return f"Conversation({names})"


class ConversationClearance(models.Model):
    """
    Records the moment a given user "deleted" a conversation on
    messages_screen.dart. Deleting is per-user and NOT destructive for
    the other participant — but it must also hide the message history up
    to that point, not just the conversation row, otherwise reopening a
    revived conversation would incorrectly show old messages as if they
    were never deleted.

    - Conversation LIST (ConversationListView): a conversation is hidden
      for this user as long as conversation.updated_at <= cleared_at —
      i.e. nothing new has happened since they cleared it. A new message
      naturally bumps updated_at past cleared_at, which is what makes a
      cleared conversation reappear on its own, with no extra bookkeeping.
    - MESSAGES (ConversationMessagesView): only messages with
      created_at > cleared_at are shown to this user — old ones stay
      hidden even after the conversation itself reappears.

    Deleting again just bumps cleared_at further (auto_now=True), which
    is why this is update_or_create'd rather than only created once.
    """
    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name="clearances")
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    cleared_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ("conversation", "user")


class Message(models.Model):
    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name="messages")
    sender = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="sent_messages")
    text = models.TextField()
    created_at = models.DateTimeField(auto_now_add=True)
    is_read = models.BooleanField(default=False)

    class Meta:
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.sender.email}: {self.text[:30]}"
