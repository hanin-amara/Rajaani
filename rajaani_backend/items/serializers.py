from django.utils import timezone
from rest_framework import serializers

from .models import Item, ItemPhoto, CATEGORY_CHOICES, STATUS_CHOICES


class ItemPhotoSerializer(serializers.ModelSerializer):
    class Meta:
        model = ItemPhoto
        fields = ["id", "image"]
        # embedding is deliberately NOT exposed here — it's a 512-float
        # vector used only for server-side similarity search, never
        # something Flutter needs to receive.


class PhotoSearchSerializer(serializers.Serializer):
    """Matches the "Déposer ou chercher par photo" upload on
    search_screen.dart — just the one image being searched with."""
    photo = serializers.ImageField()


class _OwnerSerializer(serializers.Serializer):
    """
    Public info about who posted the item — matches the "author" row on
    home_screen.dart's cards. Deliberately does NOT include email:
    "Contacter" on item_detail_screen.dart uses owner.id with
    POST /api/messaging/conversations/start/ (recipient_id), so there's
    no need to expose emails to everyone browsing the public feed.
    """
    id = serializers.IntegerField()
    full_name = serializers.CharField()


class ItemSerializer(serializers.ModelSerializer):
    """
    Read serializer — matches the item cards on home_screen.dart's "Fil
    des annonces" grid and search_screen.dart's results grid: status
    badge, title, subtitle/description, location, date, author, photos.
    """
    photos = ItemPhotoSerializer(many=True, read_only=True)
    owner = _OwnerSerializer(read_only=True)
    status_display = serializers.CharField(source="get_status_display", read_only=True)

    class Meta:
        model = Item
        fields = [
            "id", "status", "status_display", "title", "description", "category",
            "color", "location", "date", "created_at", "is_resolved", "owner", "photos",
        ]


class ItemCreateSerializer(serializers.ModelSerializer):
    """
    Write serializer — matches every field on the "Déclarer un objet"
    form, plus is_resolved (writable here specifically so "Marquer comme
    résolu" on "Mes publications" can PATCH just that one field, without
    needing to also send title/category/etc — PATCH is called with
    partial=True in the view, which already makes every field optional
    for updates; is_resolved is marked required=False here mainly so
    it's clearly optional even outside partial mode). Photos are handled
    separately in the view (via request.FILES) — see ItemListCreateView.post.
    """
    is_resolved = serializers.BooleanField(required=False)

    class Meta:
        model = Item
        fields = ["status", "title", "description", "category", "color", "location", "date", "is_resolved"]

    def validate_status(self, value):
        valid = {choice[0] for choice in STATUS_CHOICES}
        if value not in valid:
            raise serializers.ValidationError("Statut invalide (attendu: 'perdu' ou 'trouve').")
        return value

    def validate_category(self, value):
        valid = {choice[0] for choice in CATEGORY_CHOICES}
        if value not in valid:
            raise serializers.ValidationError("Catégorie invalide.")
        return value

    def validate_date(self, value):
        if value > timezone.now().date():
            raise serializers.ValidationError("La date ne peut pas être dans le futur.")
        return value
