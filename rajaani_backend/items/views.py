import logging

from django.db.models import Q
from rest_framework import permissions, status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Item, ItemPhoto
from .serializers import ItemSerializer, ItemCreateSerializer, PhotoSearchSerializer
from . import clip_utils

logger = logging.getLogger(__name__)

MAX_PHOTOS = 5  # matches _maxPhotos in declare_item_screen.dart


def _create_photo_with_embedding(item, uploaded_file):
    """
    Shared by create (POST) and edit (PATCH): saves the photo, then tries
    to compute its CLIP embedding. CLIP failing (model not installed,
    OOM, corrupted image, anything) must NEVER block publishing an item —
    it's an enhancement on top of the core feature, not a dependency of
    it — so this only logs and leaves embedding=None on failure.
    """
    photo = ItemPhoto.objects.create(item=item, image=uploaded_file)
    try:
        from PIL import Image
        photo.image.open()
        pil_image = Image.open(photo.image)
        embedding = clip_utils.compute_image_embedding(pil_image)
        photo.embedding = embedding
        photo.save(update_fields=["embedding"])
    except Exception:
        logger.exception("CLIP embedding failed for ItemPhoto id=%s — item still saved fine.", photo.id)
    return photo


class ItemListCreateView(APIView):
    """
    GET  /api/items/  — the "Fil des annonces" feed (home_screen.dart) and
         search results (search_screen.dart). Supports:
           ?status=perdu|trouve   (the Perdus/Trouvés filter chips)
           ?category=Électronique (the category tabs)
           ?q=iphone               (searches title + description + location)
         Public — no login required to browse, matching a typical
         lost-and-found feed.

    POST /api/items/  — "Publier l'annonce" on declare_item_screen.dart.
         multipart/form-data: status, title, description, category, color,
         location, date, and 0+ files under the key "photos" (repeat the
         key for each file — that's how Flutter's http.MultipartRequest
         sends a list). Requires login — the item's owner is the logged-in
         user, never taken from the request body.
    """

    def get_permissions(self):
        if self.request.method == "POST":
            return [permissions.IsAuthenticated()]
        return [permissions.AllowAny()]

    parser_classes = [JSONParser, FormParser, MultiPartParser]

    def get(self, request):
        items = Item.objects.filter(is_resolved=False).select_related("owner").prefetch_related("photos")

        status_param = request.query_params.get("status")
        if status_param in ("perdu", "trouve"):
            items = items.filter(status=status_param)

        category = request.query_params.get("category")
        if category and category != "tous":
            items = items.filter(category=category)

        query = request.query_params.get("q")
        if query:
            items = items.filter(
                Q(title__icontains=query) | Q(description__icontains=query) | Q(location__icontains=query)
            )

        return Response(ItemSerializer(items, many=True, context={"request": request}).data)

    def post(self, request):
        serializer = ItemCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        photos = request.FILES.getlist("photos")
        if len(photos) > MAX_PHOTOS:
            return Response(
                {"detail": f"Maximum {MAX_PHOTOS} photos par annonce."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        item = serializer.save(owner=request.user)
        for photo in photos:
            _create_photo_with_embedding(item, photo)

        return Response(
            ItemSerializer(item, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


class MyItemsView(APIView):
    """GET /api/items/mine/ — matches the future "Mes publications" tab."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        items = Item.objects.filter(owner=request.user).prefetch_related("photos")
        return Response(ItemSerializer(items, many=True, context={"request": request}).data)


class ItemDetailView(APIView):
    """
    GET    /api/items/<id>/  — a single item's full detail. Public.

    PATCH  /api/items/<id>/  — matches editing an item from "Mes
           publications". Owner-only. Accepts the same fields as create
           (all optional here — partial update), plus:
             - photos: 0+ new files to ADD (same "repeat the key" convention
               as create; existing photos are kept unless removed below)
             - remove_photo_ids: comma-separated ids of existing photos to
               delete, e.g. "3,7"

    DELETE /api/items/<id>/  — matches "Supprimer" from "Mes publications".
           Owner-only. Also deletes the photo files from disk, not just
           the database rows, so nothing orphaned is left in media/.
    """

    def get_permissions(self):
        if self.request.method == "GET":
            return [permissions.AllowAny()]
        return [permissions.IsAuthenticated()]

    parser_classes = [JSONParser, FormParser, MultiPartParser]

    def _get_owned_item(self, request, item_id):
        """Shared lookup for PATCH/DELETE — 404 (not 403) if the item
        doesn't exist OR belongs to someone else, so a stranger can't even
        tell whether an id exists that isn't theirs."""
        try:
            item = Item.objects.prefetch_related("photos").get(id=item_id)
        except Item.DoesNotExist:
            return None
        if item.owner_id != request.user.id:
            return None
        return item

    def get(self, request, item_id):
        try:
            item = Item.objects.select_related("owner").prefetch_related("photos").get(id=item_id)
        except Item.DoesNotExist:
            return Response({"detail": "Objet introuvable."}, status=status.HTTP_404_NOT_FOUND)
        return Response(ItemSerializer(item, context={"request": request}).data)

    def patch(self, request, item_id):
        item = self._get_owned_item(request, item_id)
        if item is None:
            return Response({"detail": "Objet introuvable."}, status=status.HTTP_404_NOT_FOUND)

        serializer = ItemCreateSerializer(item, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)

        # Remove selected existing photos first, so the "how many can we
        # still add" count below is accurate.
        remove_ids_raw = request.data.get("remove_photo_ids", "")
        if remove_ids_raw:
            remove_ids = [int(x) for x in remove_ids_raw.split(",") if x.strip().isdigit()]
            for photo in item.photos.filter(id__in=remove_ids):
                photo.image.delete(save=False)  # delete the file, not just the row
                photo.delete()

        new_photos = request.FILES.getlist("photos")
        total_after = item.photos.count() + len(new_photos)
        if total_after > MAX_PHOTOS:
            return Response(
                {"detail": f"Maximum {MAX_PHOTOS} photos par annonce."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        serializer.save()
        for photo in new_photos:
            _create_photo_with_embedding(item, photo)

        # Re-fetch fresh: `item` still carries the prefetch_related cache
        # from _get_owned_item(), taken BEFORE the photo add/remove above —
        # serializing `item` directly would silently show the old photo
        # list instead of the current one.
        item = Item.objects.select_related("owner").prefetch_related("photos").get(id=item.id)
        return Response(ItemSerializer(item, context={"request": request}).data)

    def delete(self, request, item_id):
        item = self._get_owned_item(request, item_id)
        if item is None:
            return Response({"detail": "Objet introuvable."}, status=status.HTTP_404_NOT_FOUND)

        for photo in item.photos.all():
            photo.image.delete(save=False)
        item.delete()

        return Response(status=status.HTTP_204_NO_CONTENT)


class SearchByPhotoView(APIView):
    """
    POST /api/items/search-by-photo/ — matches "Déposer ou chercher par
    photo" on search_screen.dart's "Analyse visuelle par IA" card.

    multipart/form-data: a single file under the key "photo". Computes
    its CLIP embedding, compares it (cosine similarity) against every
    ItemPhoto embedding already stored, and returns the matching Items
    ranked by their best-matching photo's score, most similar first.

    Public — matches the rest of the browsing feed (no login required to
    search visually, same as GET /api/items/).

    NOTE: this does a full table scan over every ItemPhoto's embedding in
    Python (via numpy), which is fine at small/demo scale (matches the
    "MySQL + JSON + numpy" decision already made for this project) but
    won't scale to a large catalog — a real vector index (pgvector,
    FAISS, etc.) would be the next step if this ever needs to handle
    thousands of photos.
    """
    permission_classes = [permissions.AllowAny]
    parser_classes = [MultiPartParser]

    MIN_SIMILARITY = 0.75  # tune this against your own test photos
    MAX_RESULTS = 20

    def post(self, request):
        serializer = PhotoSearchSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        uploaded_photo = serializer.validated_data["photo"]

        try:
            from PIL import Image
            pil_image = Image.open(uploaded_photo)
            query_embedding = clip_utils.compute_image_embedding(pil_image)
        except Exception:
            logger.exception("CLIP query embedding failed for search-by-photo.")
            return Response(
                {"detail": "L'analyse visuelle a échoué. Réessayez ou utilisez la recherche par texte."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        # Best similarity score per item, across all of that item's photos.
        best_score_per_item = {}
        photos_with_embedding = (
            ItemPhoto.objects
            .filter(embedding__isnull=False, item__is_resolved=False)
            .select_related("item")
        )
        for photo in photos_with_embedding:
            score = clip_utils.cosine_similarity(query_embedding, photo.embedding)
            if score < self.MIN_SIMILARITY:
                continue
            if score > best_score_per_item.get(photo.item_id, -1):
                best_score_per_item[photo.item_id] = score

        ranked_ids = sorted(best_score_per_item, key=lambda item_id: best_score_per_item[item_id], reverse=True)
        ranked_ids = ranked_ids[: self.MAX_RESULTS]

        items = (
            Item.objects.filter(id__in=ranked_ids)
            .select_related("owner")
            .prefetch_related("photos")
        )
        items_by_id = {item.id: item for item in items}
        ordered_items = [items_by_id[i] for i in ranked_ids if i in items_by_id]

        data = ItemSerializer(ordered_items, many=True, context={"request": request}).data
        for item_data, item_id in zip(data, ranked_ids):
            item_data["similarity"] = round(best_score_per_item[item_id], 4)

        return Response(data)
