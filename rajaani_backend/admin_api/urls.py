from django.urls import path

from .views import (
    AdminItemDeleteView,
    AdminItemListView,
    AdminStatsView,
    AdminUserDetailView,
    AdminUserListView,
)

urlpatterns = [
    path('stats/', AdminStatsView.as_view()),
    path('users/', AdminUserListView.as_view()),
    path('users/<int:pk>/', AdminUserDetailView.as_view()),
    path('items/', AdminItemListView.as_view()),
    path('items/<int:pk>/', AdminItemDeleteView.as_view()),
]
