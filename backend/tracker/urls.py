from django.urls import path
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView

from .views import (
    AlertListView,
    AlertMarkAllReadView,
    AlertMarkReadView,
    ChildCheckInView,
    ChildDetailView,
    ChildListCreateView,
    ChildLocationHistoryView,
    ChildLocationSubmitView,
    ChildPairView,
    ChildRegenerateCodeView,
    ChildSOSView,
    DashboardDataView,
    DashboardSimulateView,
    DemoSimulateStepView,
    HealthCheckView,
    ParentProfileView,
    ParentRegisterView,
    SafeZoneDetailView,
    SafeZoneListCreateView,
)

urlpatterns = [
    path("health/", HealthCheckView.as_view(), name="health"),
    # Parent Auth
    path("auth/register/", ParentRegisterView.as_view(), name="auth-register"),
    path("auth/login/", TokenObtainPairView.as_view(), name="auth-login"),
    path("auth/refresh/", TokenRefreshView.as_view(), name="auth-refresh"),
    path("auth/profile/", ParentProfileView.as_view(), name="auth-profile"),
    # Children & Pairing
    path("children/", ChildListCreateView.as_view(), name="child-list-create"),
    path("children/<int:pk>/", ChildDetailView.as_view(), name="child-detail"),
    path(
        "children/<int:pk>/regenerate-code/",
        ChildRegenerateCodeView.as_view(),
        name="child-regenerate-code",
    ),
    path(
        "children/<int:pk>/history/",
        ChildLocationHistoryView.as_view(),
        name="child-history",
    ),
    path(
        "children/<int:child_id>/safe-zones/",
        SafeZoneListCreateView.as_view(),
        name="safe-zone-list-create",
    ),
    path("safe-zones/<int:pk>/", SafeZoneDetailView.as_view(), name="safe-zone-detail"),
    # Child Device Endpoints (X-Device-Token)
    path("device/pair/", ChildPairView.as_view(), name="device-pair"),
    path("device/location/", ChildLocationSubmitView.as_view(), name="device-location"),
    path("device/sos/", ChildSOSView.as_view(), name="device-sos"),
    path("device/check-in/", ChildCheckInView.as_view(), name="device-check-in"),
    # Alerts
    path("alerts/", AlertListView.as_view(), name="alert-list"),
    path("alerts/<int:pk>/read/", AlertMarkReadView.as_view(), name="alert-mark-read"),
    path("alerts/read-all/", AlertMarkAllReadView.as_view(), name="alert-mark-all-read"),
    # Demo Simulator & Web Dashboard Data
    path("demo/simulate/<int:pk>/", DemoSimulateStepView.as_view(), name="demo-simulate"),
    path("dashboard/data/", DashboardDataView.as_view(), name="dashboard-data"),
    path("dashboard/simulate/<int:pk>/", DashboardSimulateView.as_view(), name="dashboard-simulate"),
]
