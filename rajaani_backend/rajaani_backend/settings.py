"""
Django settings for rajaani_backend project.
"""

import os
from datetime import timedelta
from pathlib import Path
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent

# Loads variables from a .env file (in the project root, next to manage.py)
# into os.environ, so every os.environ.get(...) call below picks them up
# automatically — no need to `export` anything in your terminal each time.
# If .env doesn't exist yet, this just does nothing (no error).
load_dotenv(BASE_DIR / ".env")

SECRET_KEY = os.environ.get(
    "DJANGO_SECRET_KEY",
    "django-insecure-3its-zs3lzw*0q$aamo!h3od2z719)!21(yp@$38j_$7#36n6i",
)

# Keep DEBUG=True while developing against the Flutter app on your machine.
# Set DJANGO_DEBUG=False (env var) before deploying anywhere public.
DEBUG = os.environ.get("DJANGO_DEBUG", "True") == "True"

# "*" is fine for local development (talking to the Android/iOS
# simulator or your phone on the same wifi). Lock this down before
# deploying to production.
ALLOWED_HOSTS = ["*"]


INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",

    # 3rd party
    "rest_framework",
    "rest_framework_simplejwt",
    "corsheaders",

    # local
    "accounts",
    "profiles",
    "messaging",
    "items",

]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "corsheaders.middleware.CorsMiddleware",  # must sit above CommonMiddleware
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "rajaani_backend.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

WSGI_APPLICATION = "rajaani_backend.wsgi.application"


# --------------------------------------------------------------------------
# Database — MySQL, matching your Rajja3ni tech stack.
# Values come from environment variables so you never commit real
# credentials; sensible local-dev defaults are provided as fallbacks.
# See .env.example for what to set.
# --------------------------------------------------------------------------
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.mysql',
        'NAME': 'rajaani_db',
        'USER': 'root',
        'PASSWORD': '0000',
        'HOST': '127.0.0.1',
        'PORT': '3308',
    }
}


# Custom user model (email login, full_name, phone_number) — see accounts/models.py
AUTH_USER_MODEL = "accounts.User"
CORS_ALLOWED_ORIGINS = ['http://localhost:5173']


AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.MinimumLengthValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
]


LANGUAGE_CODE = "fr-fr"
TIME_ZONE = "UTC"
USE_I18N = True
USE_TZ = True

STATIC_URL = "static/"
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

# --------------------------------------------------------------------------
# Media files — profile photos (Profile.photo) are saved here. In dev,
# rajaani_backend/urls.py serves these directly; use a real file host
# (S3, etc.) in production instead.
# --------------------------------------------------------------------------
MEDIA_URL = "media/"
MEDIA_ROOT = BASE_DIR / "media"

# --------------------------------------------------------------------------
# Django REST Framework + JWT
# --------------------------------------------------------------------------
REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": (
        "rest_framework_simplejwt.authentication.JWTAuthentication",
    ),
    "DEFAULT_PERMISSION_CLASSES": (
        "rest_framework.permissions.IsAuthenticated",
    ),
}

SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(days=1),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=30),
    "ROTATE_REFRESH_TOKENS": True,
}


# --------------------------------------------------------------------------
# CORS — allows your Flutter app (running on a different origin/port) to
# call this API during development.
# --------------------------------------------------------------------------
CORS_ALLOW_ALL_ORIGINS = True


# --------------------------------------------------------------------------
# Email — used to send OTP codes for "Mot de passe oublié".
# By default this just prints the email to your terminal (console backend),
# which is perfect while developing. Switch to SMTP for production —
# see .env.example for the variables to set.
# --------------------------------------------------------------------------
if os.environ.get("EMAIL_HOST"):
    EMAIL_BACKEND = "django.core.mail.backends.smtp.EmailBackend"
    EMAIL_HOST = os.environ.get("EMAIL_HOST")
    EMAIL_PORT = int(os.environ.get("EMAIL_PORT", "587"))
    EMAIL_USE_TLS = True
    EMAIL_HOST_USER = os.environ.get("EMAIL_HOST_USER")
    EMAIL_HOST_PASSWORD = os.environ.get("EMAIL_HOST_PASSWORD")
else:
    EMAIL_BACKEND = "django.core.mail.backends.console.EmailBackend"

DEFAULT_FROM_EMAIL = os.environ.get("DEFAULT_FROM_EMAIL", "no-reply@rajaani.app")
