from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as DjangoUserAdmin

from .models import User, PasswordResetOTP, EmailVerificationOTP


@admin.register(User)
class UserAdmin(DjangoUserAdmin):
    # Lets you see and manage users from /admin/, useful while testing
    # signup from Flutter without building an admin UI yourself.
    list_display = ("email", "full_name", "phone_number", "is_active", "is_staff")
    search_fields = ("email", "full_name", "phone_number")
    fieldsets = DjangoUserAdmin.fieldsets + (
        ("Infos Rajja3ni", {"fields": ("full_name", "phone_number")}),
    )


@admin.register(PasswordResetOTP)
class PasswordResetOTPAdmin(admin.ModelAdmin):
    list_display = ("user", "code", "created_at", "is_verified", "is_used")
    list_filter = ("is_verified", "is_used")


@admin.register(EmailVerificationOTP)
class EmailVerificationOTPAdmin(admin.ModelAdmin):
    list_display = ("user", "code", "created_at", "is_used")
    list_filter = ("is_used",)