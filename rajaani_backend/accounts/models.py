import random
from datetime import timedelta

from django.contrib.auth.models import AbstractUser
from django.db import models
from django.utils import timezone


class User(AbstractUser):
    """
    Custom user model. We extend Django's built-in AbstractUser so we keep
    all the normal auth machinery (password hashing, permissions, etc.)
    and just add the extra fields your signup screen collects.

    We log in with EMAIL instead of username, since that's what the
    Flutter "Se connecter" screen sends.
    """
    email = models.EmailField(unique=True)
    full_name = models.CharField(max_length=150, blank=True)
    phone_number = models.CharField(max_length=20, blank=True)

    USERNAME_FIELD = "email"          # what Django treats as the "login name"
    REQUIRED_FIELDS = ["username"]    # still required by AbstractUser internals

    def __str__(self):
        return self.email


class EmailVerificationOTP(models.Model):
    """
    One row per verification code sent right after signup, matching the
    "Presque fini !" Flutter screen. Separate from PasswordResetOTP so the
    two flows (verify a new account vs. reset a password) never interfere
    with each other.
    """
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name="email_otp_codes")
    code = models.CharField(max_length=6)
    created_at = models.DateTimeField(auto_now_add=True)
    is_used = models.BooleanField(default=False)

    OTP_VALID_MINUTES = 10
    RESEND_COOLDOWN_SECONDS = 30  # matches "Demande possible dans 00:30s" in the UI

    @staticmethod
    def generate_code():
        # 6 digits, matches the 6 boxes on the "Presque fini !" screen.
        return "".join(random.choices("0123456789", k=6))

    @property
    def is_expired(self):
        return timezone.now() > self.created_at + timedelta(minutes=self.OTP_VALID_MINUTES)

    def __str__(self):
        return f"Email verification OTP for {self.user.email} ({self.code})"


class PasswordResetOTP(models.Model):
    """
    One row per OTP code we send out. Matches the 3-step Flutter flow:
    1. Mot de passe oublié (email)   -> we create a row here
    2. Enter OTP                    -> we check code + expiry here
    3. Réinitialiser le mot de passe -> we require step 2 to have passed
       (is_verified=True) before allowing the password change
    """
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name="otp_codes")
    code = models.CharField(max_length=5)
    created_at = models.DateTimeField(auto_now_add=True)
    is_verified = models.BooleanField(default=False)
    is_used = models.BooleanField(default=False)

    OTP_VALID_MINUTES = 10

    @staticmethod
    def generate_code():
        # 5-digit code, matches "un code à 5 chiffres" in the UI text.
        return "".join(random.choices("0123456789", k=5))

    @property
    def is_expired(self):
        return timezone.now() > self.created_at + timedelta(minutes=self.OTP_VALID_MINUTES)

    def __str__(self):
        return f"OTP for {self.user.email} ({self.code})"