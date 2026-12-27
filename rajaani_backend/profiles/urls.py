from django.urls import path
from . import views

urlpatterns = [
    path("", views.ProfileView.as_view(), name="profile"),
    path("change-password/", views.ChangePasswordView.as_view(), name="change-password"),
]
