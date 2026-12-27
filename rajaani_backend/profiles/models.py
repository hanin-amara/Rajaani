from django.conf import settings
from django.db import models

# Tunisia's 24 governorates, matching the "Gouvernorat" dropdown on the
# Flutter Profile screen.
GOVERNORATE_CHOICES = [
    ("Ariana", "Ariana"),
    ("Béja", "Béja"),
    ("Ben Arous", "Ben Arous"),
    ("Bizerte", "Bizerte"),
    ("Gabès", "Gabès"),
    ("Gafsa", "Gafsa"),
    ("Jendouba", "Jendouba"),
    ("Kairouan", "Kairouan"),
    ("Kasserine", "Kasserine"),
    ("Kébili", "Kébili"),
    ("Le Kef", "Le Kef"),
    ("Mahdia", "Mahdia"),
    ("La Manouba", "La Manouba"),
    ("Médenine", "Médenine"),
    ("Monastir", "Monastir"),
    ("Nabeul", "Nabeul"),
    ("Sfax", "Sfax"),
    ("Sidi Bouzid", "Sidi Bouzid"),
    ("Siliana", "Siliana"),
    ("Sousse", "Sousse"),
    ("Tataouine", "Tataouine"),
    ("Tozeur", "Tozeur"),
    ("Tunis", "Tunis"),
    ("Zaghouan", "Zaghouan"),
]


def profile_photo_path(instance, filename):
    # Keeps uploads organized as media/profile_photos/<user_id>.<ext>
    ext = filename.rsplit(".", 1)[-1] if "." in filename else "jpg"
    return f"profile_photos/{instance.user_id}.{ext}"


class Profile(models.Model):
    """
    Extra profile info that lives OUTSIDE the core auth User model
    (accounts.User already has full_name, email, phone_number). This app
    only holds what's specific to the "Profile" screen: photo, address,
    governorate.

    One row per user, created automatically the first time they open
    their profile (see ProfileView.get_object in views.py).
    """
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="profile",
    )
    photo = models.ImageField(upload_to=profile_photo_path, blank=True, null=True)
    address = models.CharField(max_length=255, blank=True)
    governorate = models.CharField(
        max_length=30, choices=GOVERNORATE_CHOICES, blank=True
    )

    def __str__(self):
        return f"Profile of {self.user.email}"
