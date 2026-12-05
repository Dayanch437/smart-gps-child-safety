from django.urls import path

from .consumers import FamilyTrackingConsumer

websocket_urlpatterns = [
    path("ws/family/", FamilyTrackingConsumer.as_asgi()),
]
