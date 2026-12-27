from django.contrib.auth import get_user_model
from rest_framework import serializers

User = get_user_model()


class AdminUserSerializer(serializers.ModelSerializer):
    # rempli par .annotate(items_count=Count('items')) dans views.py
    items_count = serializers.IntegerField(read_only=True)

    class Meta:
        model = User
        fields = [
            'id', 'full_name', 'email', 'phone_number', 'governorate',
            'is_active', 'is_staff', 'date_joined', 'items_count',
        ]
        # seul is_active peut être modifié depuis le tableau de bord
        read_only_fields = [f for f in fields if f != 'is_active']
