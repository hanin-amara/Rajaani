from rest_framework import serializers

from accounts.models import User
from .models import Conversation, Message


class _ParticipantSerializer(serializers.ModelSerializer):
    """Minimal public info about the other person in a conversation —
    matches what messages_screen.dart / chat_screen.dart actually display
    (name + avatar photo), without leaking the full profile."""
    photo = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ["id", "full_name", "email", "photo"]

    def get_photo(self, obj):
        # profiles.Profile is a separate app, linked one-to-one — not
        # every user necessarily has a Profile row yet (only created on
        # first visit to the Profile screen), and photo itself is
        # optional even then, so this is defensive on both counts.
        profile = getattr(obj, "profile", None)
        if not profile or not profile.photo:
            return None
        request = self.context.get("request")
        url = profile.photo.url
        return request.build_absolute_uri(url) if request else url


class MessageSerializer(serializers.ModelSerializer):
    sender_is_me = serializers.SerializerMethodField()

    class Meta:
        model = Message
        fields = ["id", "text", "created_at", "is_read", "sender_is_me"]

    def get_sender_is_me(self, obj):
        request = self.context.get("request")
        return bool(request and obj.sender_id == request.user.id)


class SendMessageSerializer(serializers.Serializer):
    """Matches chat_screen.dart's send bar — just the text."""
    text = serializers.CharField(allow_blank=False, trim_whitespace=True)


class ConversationListSerializer(serializers.ModelSerializer):
    """
    Matches messages_screen.dart's list rows: the OTHER participant's
    name, the item title, the last message preview + time, and how many
    unread messages are waiting — computed fresh on every request rather
    than stored, since correctness matters more than raw speed here.
    """
    contact = serializers.SerializerMethodField()
    last_message = serializers.SerializerMethodField()
    unread_count = serializers.SerializerMethodField()

    class Meta:
        model = Conversation
        fields = ["id", "contact", "item_title", "last_message", "unread_count", "updated_at"]

    def get_contact(self, obj):
        request = self.context["request"]
        other = obj.other_participant(request.user)
        return _ParticipantSerializer(other, context=self.context).data if other else None

    def get_last_message(self, obj):
        last = obj.messages.order_by("-created_at").first()
        if not last:
            return None
        return {"text": last.text, "created_at": last.created_at}

    def get_unread_count(self, obj):
        request = self.context["request"]
        return obj.messages.filter(is_read=False).exclude(sender=request.user).count()


class StartConversationSerializer(serializers.Serializer):
    """
    Matches the "Contacter" button on the item detail screen — pass
    EITHER the other user's id OR their email (id is preferred: it's
    what item_detail_screen.dart actually has via Item.owner.id, since
    the public items feed never exposes emails). item_title is optional
    context about which item this is about.

    get_or_create semantics live in the view: calling this twice for the
    same pair of users returns the SAME conversation rather than creating
    duplicates.
    """
    recipient_id = serializers.IntegerField(required=False)
    recipient_email = serializers.EmailField(required=False)
    item_title = serializers.CharField(max_length=150, required=False, allow_blank=True)

    def validate(self, attrs):
        if not attrs.get("recipient_id") and not attrs.get("recipient_email"):
            raise serializers.ValidationError("recipient_id ou recipient_email est requis.")

        request = self.context["request"]
        if attrs.get("recipient_id"):
            try:
                recipient = User.objects.get(id=attrs["recipient_id"])
            except User.DoesNotExist:
                raise serializers.ValidationError({"recipient_id": "Aucun utilisateur trouvé avec cet id."})
        else:
            try:
                recipient = User.objects.get(email__iexact=attrs["recipient_email"])
            except User.DoesNotExist:
                raise serializers.ValidationError({"recipient_email": "Aucun utilisateur trouvé avec cet email."})

        if recipient.id == request.user.id:
            raise serializers.ValidationError("Vous ne pouvez pas démarrer une conversation avec vous-même.")

        attrs["recipient"] = recipient
        return attrs
