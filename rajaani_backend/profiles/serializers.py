from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers

from accounts.models import User
from .models import Profile, GOVERNORATE_CHOICES


class ProfileSerializer(serializers.ModelSerializer):
    """
    Matches the Flutter "Profile" screen in one shot: the top fields
    (nom d'utilisateur / email / téléphone) live on accounts.User, while
    address/gouvernorat/photo live on profiles.Profile. This serializer
    reads and writes both sides together so the app only needs one
    GET and one PUT/PATCH call.

    NOTE: full_name is called "nom d'utilisateur" in the UI — same field.
    """
    full_name = serializers.CharField(source="user.full_name", max_length=150)
    email = serializers.EmailField(source="user.email")
    phone_number = serializers.CharField(
        source="user.phone_number", max_length=20, allow_blank=True, required=False
    )

    class Meta:
        model = Profile
        fields = ["full_name", "email", "phone_number", "address", "governorate", "photo"]

    def validate_email(self, value):
        # Exclude the current user when checking uniqueness — otherwise
        # saving your OWN unchanged email would incorrectly fail.
        user = self.instance.user if self.instance else None
        qs = User.objects.filter(email__iexact=value)
        if user:
            qs = qs.exclude(pk=user.pk)
        if qs.exists():
            raise serializers.ValidationError("Un compte existe déjà avec cet email.")
        return value

    def validate_governorate(self, value):
        valid_values = {choice[0] for choice in GOVERNORATE_CHOICES}
        if value and value not in valid_values:
            raise serializers.ValidationError("Gouvernorat invalide.")
        return value

    def update(self, instance, validated_data):
        user_data = validated_data.pop("user", {})
        user = instance.user
        for field, value in user_data.items():
            setattr(user, field, value)
        user.save()

        return super().update(instance, validated_data)


class ChangePasswordSerializer(serializers.Serializer):
    """The "Sécurité & Mot de passe" section: 3 password fields."""
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, validators=[validate_password])
    confirm_password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        if attrs["new_password"] != attrs["confirm_password"]:
            raise serializers.ValidationError(
                {"confirm_password": "Les mots de passe ne correspondent pas."}
            )
        user = self.context["request"].user
        if not user.check_password(attrs["old_password"]):
            raise serializers.ValidationError(
                {"old_password": "Ancien mot de passe incorrect."}
            )
        return attrs
