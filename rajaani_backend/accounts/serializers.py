from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers

from .models import User, EmailVerificationOTP


class RegisterSerializer(serializers.ModelSerializer):
    """
    Validates the data coming from the Flutter "Créer un compte" screen:
    full_name, email, phone_number, password.
    """
    password = serializers.CharField(write_only=True, validators=[validate_password])

    class Meta:
        model = User
        fields = ["id", "full_name", "email", "phone_number", "password"]

    def validate_email(self, value):
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError("Un compte existe déjà avec cet email.")
        return value

    def create(self, validated_data):
        # Django requires a `username` internally even though we log in
        # with email — we just reuse the email as the username value.
        # is_active=False until the "Presque fini !" OTP screen confirms
        # the email address — see EmailVerificationOTP / VerifySignupOtpView.
        user = User.objects.create_user(
            username=validated_data["email"],
            email=validated_data["email"],
            full_name=validated_data.get("full_name", ""),
            phone_number=validated_data.get("phone_number", ""),
            password=validated_data["password"],
            is_active=False,
        )
        return user


class UserSerializer(serializers.ModelSerializer):
    """Read-only representation of a user, returned after login/register."""
    class Meta:
        model = User
        fields = ["id", "full_name", "email", "phone_number"]


class LoginSerializer(serializers.Serializer):
    """Validates the Flutter "Se connecter" screen: email + password."""
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        # NOTE: we deliberately do NOT use Django's authenticate() here.
        # authenticate() silently treats an inactive account as "wrong
        # password" (it filters out is_active=False before ever checking
        # the password), which would give unverified users a confusing
        # "Email ou mot de passe incorrect" instead of telling them to
        # verify their email first. So we check the password ourselves.
        try:
            user = User.objects.get(email__iexact=attrs["email"])
        except User.DoesNotExist:
            raise serializers.ValidationError("Email ou mot de passe incorrect.")

        if not user.check_password(attrs["password"]):
            raise serializers.ValidationError("Email ou mot de passe incorrect.")

        if not user.is_active:
            raise serializers.ValidationError(
                "Veuillez vérifier votre email avant de vous connecter."
            )

        attrs["user"] = user
        return attrs


class ForgotPasswordSerializer(serializers.Serializer):
    """Step 1 of the Flutter forgot-password flow: just the email."""
    email = serializers.EmailField()

    def validate_email(self, value):
        if not User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError("Aucun compte trouvé avec cet email.")
        return value


class VerifySignupOtpSerializer(serializers.Serializer):
    """The 6-digit code entered on the "Presque fini !" screen."""
    email = serializers.EmailField()
    code = serializers.CharField(min_length=6, max_length=6)


class ResendSignupOtpSerializer(serializers.Serializer):
    """Triggered by "Aucun code reçu ? Renvoyer" on the "Presque fini !" screen."""
    email = serializers.EmailField()


class VerifyOtpSerializer(serializers.Serializer):
    """Step 2: the 5-digit code entered on the "Enter OTP" screen."""
    email = serializers.EmailField()
    code = serializers.CharField(min_length=5, max_length=5)


class ResetPasswordSerializer(serializers.Serializer):
    """Step 3: the new password entered on "Réinitialiser votre mot de passe"."""
    email = serializers.EmailField()
    new_password = serializers.CharField(write_only=True, validators=[validate_password])