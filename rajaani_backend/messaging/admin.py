from django.contrib import admin
from .models import Conversation, ConversationClearance, Message


class MessageInline(admin.TabularInline):
    model = Message
    extra = 0
    readonly_fields = ("sender", "text", "created_at", "is_read")


@admin.register(Conversation)
class ConversationAdmin(admin.ModelAdmin):
    list_display = ("id", "item_title", "updated_at")
    filter_horizontal = ("participants",)
    inlines = [MessageInline]


@admin.register(Message)
class MessageAdmin(admin.ModelAdmin):
    list_display = ("conversation", "sender", "text", "created_at", "is_read")
    list_filter = ("is_read",)


@admin.register(ConversationClearance)
class ConversationClearanceAdmin(admin.ModelAdmin):
    list_display = ("conversation", "user", "cleared_at")
