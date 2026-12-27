from django.contrib import admin
from .models import Item, ItemPhoto


class ItemPhotoInline(admin.TabularInline):
    model = ItemPhoto
    extra = 0


@admin.register(Item)
class ItemAdmin(admin.ModelAdmin):
    list_display = ("title", "status", "category", "owner", "location", "date", "is_resolved")
    list_filter = ("status", "category", "is_resolved")
    search_fields = ("title", "description", "location", "owner__email")
    inlines = [ItemPhotoInline]
