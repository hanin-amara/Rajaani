from django.core.mail import send_mail
from django.conf import settings
from django.utils import timezone
from rest_framework import status, permissions
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken

from .models import User, PasswordResetOTP, EmailVerificationOTP
from .serializers import (
    RegisterSerializer,
    UserSerializer,
    LoginSerializer,
    ForgotPasswordSerializer,
    VerifyOtpSerializer,
    ResetPasswordSerializer,
    VerifySignupOtpSerializer,
    ResendSignupOtpSerializer,
)


def _tokens_for_user(user):
    """Builds the access/refresh JWT pair Flutter will store after auth."""
    refresh = RefreshToken.for_user(user)
    return {
        "access": str(refresh.access_token),
        "refresh": str(refresh),
    }


# ---------------------------------------------------------------------------
# 1) S'inscrire  ->  POST /api/auth/register/
#    Creates an INACTIVE account and emails a 6-digit code — matches the
#    "Presque fini !" screen. No tokens are returned here; the account only
#    becomes usable once VerifySignupOtpView confirms the code.
# ---------------------------------------------------------------------------
class RegisterView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save()

        otp = EmailVerificationOTP.objects.create(
            user=user, code=EmailVerificationOTP.generate_code()
        )
        send_mail(
            subject="Rajja3ni — Vérifiez votre email",
            message=f"Votre code de vérification est : {otp.code}\n"
                    f"Il expire dans {EmailVerificationOTP.OTP_VALID_MINUTES} minutes.",
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[user.email],
        )

        return Response(
            {"detail": "Code de vérification envoyé par email.", "email": user.email},
            status=status.HTTP_201_CREATED,
        )


# ---------------------------------------------------------------------------
# 1b) Presque fini ! — verify signup code  ->  POST /api/auth/verify-signup-otp/
#     Activates the account and logs the user in (returns tokens), since
#     they've already provided everything on the signup form.
# ---------------------------------------------------------------------------
class VerifySignupOtpView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = VerifySignupOtpSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = serializer.validated_data["code"]

        try:
            user = User.objects.get(email__iexact=email)
            otp = (
                EmailVerificationOTP.objects
                .filter(user=user, code=code, is_used=False)
                .latest("created_at")
            )
        except (User.DoesNotExist, EmailVerificationOTP.DoesNotExist):
            return Response(
                {"detail": "Code invalide."}, status=status.HTTP_400_BAD_REQUEST
            )

        if otp.is_expired:
            return Response(
                {"detail": "Ce code a expiré."}, status=status.HTTP_400_BAD_REQUEST
            )

        otp.is_used = True
        otp.save(update_fields=["is_used"])

        user.is_active = True
        user.save(update_fields=["is_active"])

        return Response(
            {
                "user": UserSerializer(user).data,
                "tokens": _tokens_for_user(user),
            },
            status=status.HTTP_200_OK,
        )


# ---------------------------------------------------------------------------
# 1c) "Aucun code reçu ? Renvoyer"  ->  POST /api/auth/resend-signup-otp/
#     Server-side cooldown backs up the 30s countdown already shown in the UI.
# ---------------------------------------------------------------------------
class ResendSignupOtpView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = ResendSignupOtpSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]

        try:
            user = User.objects.get(email__iexact=email)
        except User.DoesNotExist:
            return Response(
                {"detail": "Aucun compte trouvé avec cet email."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if user.is_active:
            return Response(
                {"detail": "Ce compte est déjà vérifié."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        last_otp = (
            EmailVerificationOTP.objects.filter(user=user).order_by("-created_at").first()
        )
        if last_otp:
            seconds_since = (timezone.now() - last_otp.created_at).total_seconds()
            if seconds_since < EmailVerificationOTP.RESEND_COOLDOWN_SECONDS:
                wait = int(EmailVerificationOTP.RESEND_COOLDOWN_SECONDS - seconds_since)
                return Response(
                    {"detail": f"Veuillez patienter {wait}s avant de renvoyer un code."},
                    status=status.HTTP_429_TOO_MANY_REQUESTS,
                )

        otp = EmailVerificationOTP.objects.create(
            user=user, code=EmailVerificationOTP.generate_code()
        )
        send_mail(
            subject="Rajja3ni — Vérifiez votre email",
            message=f"Votre code de vérification est : {otp.code}\n"
                    f"Il expire dans {EmailVerificationOTP.OTP_VALID_MINUTES} minutes.",
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[user.email],
        )

        return Response({"detail": "Nouveau code envoyé."}, status=status.HTTP_200_OK)


# ---------------------------------------------------------------------------
# 2) Se connecter  ->  POST /api/auth/login/
# ---------------------------------------------------------------------------
class LoginView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = LoginSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.validated_data["user"]
        return Response(
            {
                "user": UserSerializer(user).data,
                "tokens": _tokens_for_user(user),
            },
            status=status.HTTP_200_OK,
        )


# ---------------------------------------------------------------------------
# 3) Mot de passe oublié — step 1  ->  POST /api/auth/forgot-password/
#    Sends a 5-digit code to the user's email.
# ---------------------------------------------------------------------------
class ForgotPasswordView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = ForgotPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        user = User.objects.get(email__iexact=email)

        otp = PasswordResetOTP.objects.create(
            user=user, code=PasswordResetOTP.generate_code()
        )

        # In development this prints to the console (see settings.py
        # EMAIL_BACKEND). Swap in real SMTP settings for production.
        send_mail(
            subject="Rajja3ni — Code de vérification",
            message=f"Votre code de vérification est : {otp.code}\n"
                    f"Il expire dans {PasswordResetOTP.OTP_VALID_MINUTES} minutes.",
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[user.email],
        )

        return Response(
            {"detail": "Code envoyé par email.", "email": user.email},
            status=status.HTTP_200_OK,
        )


# ---------------------------------------------------------------------------
# 4) Enter OTP — step 2  ->  POST /api/auth/verify-otp/
# ---------------------------------------------------------------------------
class VerifyOtpView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = VerifyOtpSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = serializer.validated_data["code"]

        try:
            user = User.objects.get(email__iexact=email)
            otp = (
                PasswordResetOTP.objects
                .filter(user=user, code=code, is_used=False)
                .latest("created_at")
            )
        except (User.DoesNotExist, PasswordResetOTP.DoesNotExist):
            return Response(
                {"detail": "Code invalide."}, status=status.HTTP_400_BAD_REQUEST
            )

        if otp.is_expired:
            return Response(
                {"detail": "Ce code a expiré."}, status=status.HTTP_400_BAD_REQUEST
            )

        otp.is_verified = True
        otp.save(update_fields=["is_verified"])

        return Response({"detail": "Code vérifié."}, status=status.HTTP_200_OK)


# ---------------------------------------------------------------------------
# 5) Réinitialiser le mot de passe — step 3  ->  POST /api/auth/reset-password/
#    Only works if a verified, unused OTP exists for this email.
# ---------------------------------------------------------------------------
class ResetPasswordView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = ResetPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        new_password = serializer.validated_data["new_password"]

        try:
            user = User.objects.get(email__iexact=email)
            otp = (
                PasswordResetOTP.objects
                .filter(user=user, is_verified=True, is_used=False)
                .latest("created_at")
            )
        except (User.DoesNotExist, PasswordResetOTP.DoesNotExist):
            return Response(
                {"detail": "Veuillez d'abord vérifier votre code."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if otp.is_expired:
            return Response(
                {"detail": "Ce code a expiré."}, status=status.HTTP_400_BAD_REQUEST
            )

        user.set_password(new_password)
        user.save(update_fields=["password"])

        otp.is_used = True
        otp.save(update_fields=["is_used"])

        return Response(
            {"detail": "Mot de passe réinitialisé avec succès."},
            status=status.HTTP_200_OK,
        )


# ---------------------------------------------------------------------------
# Bonus: a protected endpoint to confirm JWT auth is working end-to-end.
# Flutter can call this right after login/register to fetch the profile.
# ---------------------------------------------------------------------------
class MeView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        return Response(UserSerializer(request.user).data)