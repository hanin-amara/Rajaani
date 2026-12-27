from django.contrib.auth import get_user_model
from django.db.models import Count, Q
from django.db.models.functions import TruncMonth
from rest_framework.exceptions import PermissionDenied
from rest_framework.generics import DestroyAPIView, ListAPIView, RetrieveUpdateDestroyAPIView
from rest_framework.permissions import IsAdminUser
from rest_framework.response import Response
from rest_framework.views import APIView

from items.models import Item
from items.serializers import ItemSerializer

from .serializers import AdminUserSerializer

User = get_user_model()


# ------------------------------------------------------------------ stats
class AdminStatsView(APIView):
    permission_classes = [IsAdminUser]  # 403 si l'utilisateur n'est pas is_staff

    def get(self, request):
        items = Item.objects.all()

        by_month = (
            items.annotate(m=TruncMonth('created_at'))
            .values('m')
            .annotate(
                lost=Count('id', filter=Q(status='perdu')),
                found=Count('id', filter=Q(status='trouve')),
            )
            .order_by('m')
        )[:12]

        recent = items.select_related('owner').order_by('-created_at')[:5]

        return Response({
            'users_total': User.objects.count(),
            'users_active': User.objects.filter(is_active=True).count(),
            'items_total': items.count(),
            'items_lost': items.filter(status='perdu').count(),
            'items_found': items.filter(status='trouve').count(),
            'items_resolved': items.filter(is_resolved=True).count(),
            'by_category': list(
                items.values('category').annotate(count=Count('id')).order_by('-count')
            ),
            'by_month': [
                {'month': r['m'].strftime('%Y-%m'), 'lost': r['lost'], 'found': r['found']}
                for r in by_month
            ],
            'recent_items': ItemSerializer(
                recent, many=True, context={'request': request}
            ).data,
        })


# ------------------------------------------------------------------ users
class AdminUserListView(ListAPIView):
    permission_classes = [IsAdminUser]
    serializer_class = AdminUserSerializer

    def get_queryset(self):
        # 'items' = related_name de Item.owner (change-le s'il est différent)
        qs = User.objects.annotate(items_count=Count('items')).order_by('-date_joined')
        q = self.request.query_params.get('q')
        if q:
            qs = qs.filter(Q(full_name__icontains=q) | Q(email__icontains=q))
        return qs


class AdminUserDetailView(RetrieveUpdateDestroyAPIView):
    """PATCH {is_active: bool} pour (dés)activer, DELETE pour supprimer."""
    permission_classes = [IsAdminUser]
    serializer_class = AdminUserSerializer
    queryset = User.objects.annotate(items_count=Count('items'))
    http_method_names = ['get', 'patch', 'delete']

    def perform_destroy(self, instance):
        if instance.is_staff:
            raise PermissionDenied("Impossible de supprimer un administrateur.")
        instance.delete()


# ------------------------------------------------------------------ items
class AdminItemListView(ListAPIView):
    permission_classes = [IsAdminUser]
    serializer_class = ItemSerializer

    def get_queryset(self):
        p = self.request.query_params
        qs = (
            Item.objects.select_related('owner')
            .prefetch_related('photos')
            .order_by('-created_at')
        )
        if p.get('q'):
            q = p['q']
            qs = qs.filter(
                Q(title__icontains=q) | Q(description__icontains=q)
                | Q(location__icontains=q) | Q(owner__full_name__icontains=q)
            )
        if p.get('status'):
            qs = qs.filter(status=p['status'])
        if p.get('category'):
            qs = qs.filter(category=p['category'])
        if p.get('resolved') in ('true', 'false'):
            qs = qs.filter(is_resolved=(p['resolved'] == 'true'))
        return qs


class AdminItemDeleteView(DestroyAPIView):
    permission_classes = [IsAdminUser]
    queryset = Item.objects.all()
