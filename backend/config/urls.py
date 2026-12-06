from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView

from tracker.views import dashboard_page_view

urlpatterns = [
    path("", dashboard_page_view, name="live-dashboard"),
    path("dashboard/", dashboard_page_view, name="live-dashboard-alt"),
    path("admin/", admin.site.urls),
    path("api/v1/", include("tracker.urls")),
    path("api/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
]
