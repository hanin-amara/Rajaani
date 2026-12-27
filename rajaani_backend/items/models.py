from django.conf import settings
from django.db import models

# Matches _categories in declare_item_screen.dart EXACTLY (same strings,
# since Flutter sends these as plain text, not numeric codes).
CATEGORY_CHOICES = [
    ("Électronique", "Électronique"),
    ("Bijoux", "Bijoux"),
    ("Documents", "Documents"),
    ("Vêtements", "Vêtements"),
    ("Sacs", "Sacs"),
    ("Clés", "Clés"),
    ("Autres", "Autres"),
]

STATUS_CHOICES = [
    ("perdu", "Perdu"),
    ("trouve", "Trouvé"),
]


def item_photo_path(instance, filename):
    # media/item_photos/<item_id>/<filename>
    return f"item_photos/{instance.item_id}/{filename}"


class Item(models.Model):
    """
    One lost/found declaration — matches every field on the "Déclarer un
    objet" screen. owner is whoever submitted it (from the JWT, not user
    input) so it can never be spoofed by the client.
    """
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="items")
    status = models.CharField(max_length=10, choices=STATUS_CHOICES)
    title = models.CharField(max_length=150)
    description = models.TextField(blank=True)
    category = models.CharField(max_length=30, choices=CATEGORY_CHOICES)
    color = models.CharField(max_length=50, blank=True)
    location = models.CharField(max_length=150)
    date = models.DateField()  # the "DATE" field — when it was lost/found, not when posted
    created_at = models.DateTimeField(auto_now_add=True)

    # Set to True once a match is confirmed / the item is returned — not
    # exposed on the current screens, but here so the feed can filter
    # resolved items out later without a migration.
    is_resolved = models.BooleanField(default=False)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self):
        return f"[{self.status}] {self.title}"


class ItemPhoto(models.Model):
    """
    One row per photo — a separate model (not a single ImageField on Item)
    because declare_item_screen.dart lets the user attach several photos
    per item.
    """
    item = models.ForeignKey(Item, on_delete=models.CASCADE, related_name="photos")
    image = models.ImageField(upload_to=item_photo_path)
    uploaded_at = models.DateTimeField(auto_now_add=True)

    # CLIP image embedding (512 floats for clip-vit-base-patch32), stored
    # as JSON rather than a vector-database column — matches the
    # small-demo-scope decision already made for this project (MySQL +
    # JSON + numpy cosine similarity, rather than pgvector/FAISS). Null
    # until computed; computation happens right after upload in the view
    # and never blocks item creation if it fails (see items/clip_utils.py).
    embedding = models.JSONField(null=True, blank=True)

    class Meta:
        ordering = ["uploaded_at"]
