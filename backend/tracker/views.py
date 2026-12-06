from datetime import datetime, time

from django.shortcuts import get_object_or_404, render
from django.utils import timezone
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken

from .authentication import ChildDeviceAuthentication
from .models import Alert, ChildProfile, LocationLog, SafeZone
from .serializers import (
    AlertSerializer,
    ChildProfileSerializer,
    LocationLogSerializer,
    LocationSubmitSerializer,
    PairChildSerializer,
    ParentProfileSerializer,
    ParentRegisterSerializer,
    SafeZoneSerializer,
    SOSOrCheckInSerializer,
)
from .services import process_location_update, trigger_check_in, trigger_sos_alert


class HealthCheckView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request):
        return Response(
            {
                "status": "ok",
                "service": "Smart GPS Child Safety & Location Tracker API",
                "title_tk": "Akylly GPS Çaga Howpsuzlyk we Ýerleşýän Ýerini Yzarlaýyş Ulgamy",
            }
        )


class ParentRegisterView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = ParentRegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save()
        refresh = RefreshToken.for_user(user)
        return Response(
            {
                "user": ParentProfileSerializer(user).data,
                "access": str(refresh.access_token),
                "refresh": str(refresh),
            },
            status=status.HTTP_201_CREATED,
        )


class ParentProfileView(generics.RetrieveUpdateAPIView):
    serializer_class = ParentProfileSerializer

    def get_object(self):
        return self.request.user


class ChildListCreateView(generics.ListCreateAPIView):
    serializer_class = ChildProfileSerializer

    def get_queryset(self):
        return ChildProfile.objects.filter(parent=self.request.user)

    def perform_create(self, serializer):
        serializer.save(parent=self.request.user)


class ChildDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = ChildProfileSerializer

    def get_queryset(self):
        return ChildProfile.objects.filter(parent=self.request.user)


class ChildRegenerateCodeView(APIView):
    def post(self, request, pk):
        child = get_object_or_404(ChildProfile, pk=pk, parent=request.user)
        code = child.regenerate_pairing_code()
        return Response({"id": child.id, "pairing_code": code})


class ChildPairView(APIView):
    """Child app submits 6-digit pairing code to link device and obtain X-Device-Token."""

    permission_classes = [permissions.AllowAny]

    def post(self, request):
        serializer = PairChildSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        code = serializer.validated_data["pairing_code"]

        child = ChildProfile.objects.select_related("parent").filter(pairing_code=code).first()
        if not child:
            return Response(
                {
                    "detail": "Invalid pairing code.",
                    "detail_tk": "Nädogry birikdiriş kody.",
                },
                status=status.HTTP_404_NOT_FOUND,
            )

        token = child.pair_device()
        return Response(
            {
                "child_id": child.id,
                "child_name": child.name,
                "parent_name": child.parent.full_name or child.parent.username,
                "device_token": token,
            },
            status=status.HTTP_200_OK,
        )


class ChildLocationSubmitView(APIView):
    """Child device submits a GPS reading via X-Device-Token."""

    authentication_classes = [ChildDeviceAuthentication]
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        child = getattr(request, "child_device", None)
        if child is None:
            return Response(
                {"detail": "Child device authentication required."},
                status=status.HTTP_403_FORBIDDEN,
            )

        serializer = LocationSubmitSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        log, alerts = process_location_update(child=child, **serializer.validated_data)
        return Response(
            {
                "location": LocationLogSerializer(log).data,
                "triggered_alerts": AlertSerializer(alerts, many=True).data,
            },
            status=status.HTTP_201_CREATED,
        )


class ChildSOSView(APIView):
    """Child device triggers an emergency SOS alert."""

    authentication_classes = [ChildDeviceAuthentication]
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        child = getattr(request, "child_device", None)
        if child is None:
            return Response(
                {"detail": "Child device authentication required."},
                status=status.HTTP_403_FORBIDDEN,
            )

        serializer = SOSOrCheckInSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        alert = trigger_sos_alert(child=child, **serializer.validated_data)
        return Response(AlertSerializer(alert).data, status=status.HTTP_201_CREATED)


class ChildCheckInView(APIView):
    """Child device sends a quick 'I am safe / Men gowy' check-in."""

    authentication_classes = [ChildDeviceAuthentication]
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        child = getattr(request, "child_device", None)
        if child is None:
            return Response(
                {"detail": "Child device authentication required."},
                status=status.HTTP_403_FORBIDDEN,
            )

        serializer = SOSOrCheckInSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        alert = trigger_check_in(child=child, **serializer.validated_data)
        return Response(AlertSerializer(alert).data, status=status.HTTP_201_CREATED)


class ChildLocationHistoryView(APIView):
    """Parent fetches GPS route history for a child, optionally filtered by ?date=YYYY-MM-DD."""

    def get(self, request, pk):
        child = get_object_or_404(ChildProfile, pk=pk, parent=request.user)
        queryset = LocationLog.objects.filter(child=child).order_by("recorded_at")

        date_str = request.query_params.get("date")
        if date_str:
            try:
                target_date = datetime.strptime(date_str, "%Y-%m-%d").date()
            except ValueError:
                return Response(
                    {"detail": "Invalid date format. Use YYYY-MM-DD."},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            tz = timezone.get_current_timezone()
            start_dt = timezone.make_aware(datetime.combine(target_date, time.min), tz)
            end_dt = timezone.make_aware(datetime.combine(target_date, time.max), tz)
            queryset = queryset.filter(recorded_at__range=(start_dt, end_dt))
        else:
            queryset = queryset[:200]

        return Response(
            {
                "child_id": child.id,
                "child_name": child.name,
                "count": len(queryset),
                "points": LocationLogSerializer(queryset, many=True).data,
            }
        )


class SafeZoneListCreateView(generics.ListCreateAPIView):
    serializer_class = SafeZoneSerializer

    def _get_child(self):
        return get_object_or_404(
            ChildProfile, pk=self.kwargs["child_id"], parent=self.request.user
        )

    def get_queryset(self):
        return SafeZone.objects.filter(child=self._get_child())

    def perform_create(self, serializer):
        serializer.save(child=self._get_child())


class SafeZoneDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = SafeZoneSerializer

    def get_queryset(self):
        return SafeZone.objects.filter(child__parent=self.request.user)


class AlertListView(generics.ListAPIView):
    serializer_class = AlertSerializer

    def get_queryset(self):
        qs = Alert.objects.filter(child__parent=self.request.user).select_related(
            "child", "safe_zone"
        )
        child_id = self.request.query_params.get("child_id")
        if child_id:
            qs = qs.filter(child_id=child_id)
        unread_only = self.request.query_params.get("unread")
        if unread_only and unread_only.lower() == "true":
            qs = qs.filter(is_read=False)
        return qs[:100]


class AlertMarkReadView(APIView):
    def post(self, request, pk):
        alert = get_object_or_404(Alert, pk=pk, child__parent=request.user)
        alert.is_read = True
        alert.save(update_fields=["is_read"])
        return Response(AlertSerializer(alert).data)


class AlertMarkAllReadView(APIView):
    def post(self, request):
        updated = Alert.objects.filter(
            child__parent=request.user, is_read=False
        ).update(is_read=True)
        return Response({"marked_read": updated})


class DemoSimulateStepView(APIView):
    """Simulate a GPS step (or SOS) for a child — handy for indoor diploma demos."""

    def post(self, request, pk):
        child = get_object_or_404(ChildProfile, pk=pk, parent=request.user)
        action = request.data.get("action", "move")

        if action == "sos":
            alert = trigger_sos_alert(
                child=child,
                latitude=request.data.get("latitude", child.last_latitude or 37.9601),
                longitude=request.data.get("longitude", child.last_longitude or 58.3261),
                note=request.data.get("note", "Demo SOS test"),
            )
            return Response({"alert": AlertSerializer(alert).data})

        serializer = LocationSubmitSerializer(
            data={
                "latitude": request.data.get("latitude", (child.last_latitude or 37.9601) + 0.0005),
                "longitude": request.data.get("longitude", (child.last_longitude or 58.3261) + 0.0005),
                "accuracy": request.data.get("accuracy", 8.0),
                "speed_kmh": request.data.get("speed_kmh", 4.5),
                "battery_level": request.data.get("battery_level", child.battery_level or 82),
                "is_charging": request.data.get("is_charging", False),
            }
        )
        serializer.is_valid(raise_exception=True)
        log, alerts = process_location_update(child=child, **serializer.validated_data)
        return Response(
            {
                "location": LocationLogSerializer(log).data,
                "triggered_alerts": AlertSerializer(alerts, many=True).data,
            }
        )


def dashboard_page_view(request):
    """Render the live OpenStreetMap web dashboard."""
    return render(request, "tracker/dashboard.html")


class DashboardDataView(APIView):
    """Return live children, Safe Zones, route polylines, and alerts for the web map."""

    permission_classes = [permissions.AllowAny]

    def get(self, request):
        children_qs = ChildProfile.objects.prefetch_related("safe_zones").all()
        if request.user.is_authenticated and not request.user.is_staff:
            children_qs = children_qs.filter(parent=request.user)

        children_payload = []
        for child in children_qs:
            recent_route = list(
                LocationLog.objects.filter(child=child)
                .order_by("-recorded_at")[:50]
                .values("latitude", "longitude", "recorded_at")
            )
            recent_route.reverse()
            child_data = ChildProfileSerializer(child).data
            child_data["safe_zones"] = SafeZoneSerializer(
                child.safe_zones.filter(is_active=True), many=True
            ).data
            child_data["route"] = recent_route
            children_payload.append(child_data)

        alerts_qs = Alert.objects.select_related("child", "safe_zone").all()
        if request.user.is_authenticated and not request.user.is_staff:
            alerts_qs = alerts_qs.filter(child__parent=request.user)

        return Response(
            {
                "children": children_payload,
                "alerts": AlertSerializer(alerts_qs[:25], many=True).data,
            }
        )


class DashboardSimulateView(APIView):
    """Allow triggering demo GPS step / SOS from the web map dashboard."""

    permission_classes = [permissions.AllowAny]

    def post(self, request, pk):
        child = get_object_or_404(ChildProfile, pk=pk)
        action = request.data.get("action", "move")
        if action == "sos":
            alert = trigger_sos_alert(
                child=child,
                latitude=child.last_latitude or 37.9601,
                longitude=child.last_longitude or 58.3261,
                note="Web Dashboard Demo SOS",
            )
            return Response({"alert": AlertSerializer(alert).data})

        log, alerts = process_location_update(
            child=child,
            latitude=(child.last_latitude or 37.9601) + 0.00045,
            longitude=(child.last_longitude or 58.3261) + 0.00045,
            accuracy=7.5,
            speed_kmh=4.5,
            battery_level=child.battery_level if child.battery_level is not None else 82,
        )
        return Response(
            {
                "location": LocationLogSerializer(log).data,
                "triggered_alerts": AlertSerializer(alerts, many=True).data,
            }
        )
