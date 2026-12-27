from django.urls import path
from . import views

urlpatterns = [
    path("", views.ItemListCreateView.as_view(), name="item-list-create"),
    path("mine/", views.MyItemsView.as_view(), name="item-mine"),
    path("search-by-photo/", views.SearchByPhotoView.as_view(), name="item-search-by-photo"),
    path("<int:item_id>/", views.ItemDetailView.as_view(), name="item-detail"),
]
