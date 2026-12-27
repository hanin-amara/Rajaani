from rest_framework import permissions, status
from rest_framework.parsers import FormParser, MultiPartParser, JSONParser
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Profile
from .serializers import ProfileSerializer, ChangePasswordSerializer


class ProfileView(APIView):
    """
    GET  /api/profile/   -> current user's profile (creates one on first
                             access if it doesn't exist yet)
    PUT  /api/profile/   -> update full_name, email, phone_number, address,
                             governorate, and optionally photo (multipart)
    """
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [JSONParser, FormParser, MultiPartParser]  # MultiPart needed for photo upload

    def get_object(self, request):
        profile, _created = Profile.objects.get_or_create(user=request.user)
        return profile

    def get(self, request):
        profile = self.get_object(request)
        return Response(ProfileSerializer(profile, context={"request": request}).data)

    def put(self, request):
        profile = self.get_object(request)
        serializer = ProfileSerializer(
            profile, data=request.data, partial=True, context={"request": request}
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data, status=status.HTTP_200_OK)


class ChangePasswordView(APIView):
    """POST /api/profile/change-password/ — the "Sécurité & Mot de passe" section."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)

        user = request.user
        user.set_password(serializer.validated_data["new_password"])
        user.save(update_fields=["password"])

        return Response({"detail": "Mot de passe modifié avec succès."})
