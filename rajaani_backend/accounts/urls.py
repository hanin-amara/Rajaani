from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from . import views

urlpatterns = [
    path("register/", views.RegisterView.as_view(), name="register"),
    path("verify-signup-otp/", views.VerifySignupOtpView.as_view(), name="verify-signup-otp"),
    path("resend-signup-otp/", views.ResendSignupOtpView.as_view(), name="resend-signup-otp"),
    path("login/", views.LoginView.as_view(), name="login"),
    path("forgot-password/", views.ForgotPasswordView.as_view(), name="forgot-password"),
    path("verify-otp/", views.VerifyOtpView.as_view(), name="verify-otp"),
    path("reset-password/", views.ResetPasswordView.as_view(), name="reset-password"),
    path("token/refresh/", TokenRefreshView.as_view(), name="token-refresh"),
    path("me/", views.MeView.as_view(), name="me"),
]