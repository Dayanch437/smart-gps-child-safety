from datetime import timedelta
import math
from typing import Optional

from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.conf import settings
from django.utils import timezone

from .models import Alert, ChildProfile, LocationLog

EARTH_RADIUS_METERS = 6_371_000.0


def haversine_distance_meters(
    lat1: float,
    lng1: float,
    lat2: float,
    lng2: float,
) -> float:
    """Calculate the great-circle distance in meters between two GPS coordinates."""
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lng2 - lng1)

    a = (
        math.sin(delta_phi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(delta_lambda / 2.0) ** 2
    )
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return EARTH_RADIUS_METERS * c


def broadcast_to_parent(parent_id: int, event_type: str, payload: dict) -> None:
    """Push a real-time event to the parent's WebSocket group."""
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    async_to_sync(channel_layer.group_send)(
        f"family_{parent_id}",
        {
            "type": "family_event",
            "event": event_type,
            "data": payload,
        },
    )


def serialize_alert_payload(alert: Alert) -> dict:
    return {
        "id": alert.id,
        "child_id": alert.child_id,
        "child_name": alert.child.name,
        "safe_zone_id": alert.safe_zone_id,
        "alert_type": alert.alert_type,
        "severity": alert.severity,
        "title_en": alert.title_en,
        "title_tk": alert.title_tk,
        "message_en": alert.message_en,
        "message_tk": alert.message_tk,
        "latitude": alert.latitude,
        "longitude": alert.longitude,
        "is_read": alert.is_read,
        "created_at": alert.created_at.isoformat(),
    }


def _create_and_broadcast_alert(child: ChildProfile, **kwargs) -> Alert:
    alert = Alert.objects.create(child=child, **kwargs)
    broadcast_to_parent(
        child.parent_id,
        "alert_created",
        serialize_alert_payload(alert),
    )
    return alert


def process_location_update(
    child: ChildProfile,
    latitude: float,
    longitude: float,
    accuracy: Optional[float] = None,
    speed_kmh: float = 0.0,
    battery_level: Optional[int] = None,
    is_charging: bool = False,
    recorded_at=None,
) -> tuple[LocationLog, list[Alert]]:
    """Persist GPS reading, evaluate geofences & smart safety rules, and broadcast updates."""
    now = recorded_at or timezone.now()

    log = LocationLog.objects.create(
        child=child,
        latitude=latitude,
        longitude=longitude,
        accuracy=accuracy,
        speed_kmh=speed_kmh,
        battery_level=battery_level,
        is_charging=is_charging,
        recorded_at=now,
    )

    child.last_latitude = latitude
    child.last_longitude = longitude
    child.last_accuracy = accuracy
    child.last_speed_kmh = speed_kmh
    if battery_level is not None:
        child.battery_level = battery_level
    child.is_charging = is_charging
    child.last_seen = now
    child.save(
        update_fields=[
            "last_latitude",
            "last_longitude",
            "last_accuracy",
            "last_speed_kmh",
            "battery_level",
            "is_charging",
            "last_seen",
        ]
    )

    created_alerts: list[Alert] = []

    # 1. Geofence evaluation (Safe Zones)
    for zone in child.safe_zones.filter(is_active=True):
        distance = haversine_distance_meters(
            latitude,
            longitude,
            zone.center_latitude,
            zone.center_longitude,
        )
        currently_inside = distance <= zone.radius_meters
        previously_inside = zone.is_child_inside

        if previously_inside is None:
            zone.is_child_inside = currently_inside
            zone.save(update_fields=["is_child_inside"])
            continue

        if previously_inside and not currently_inside:
            zone.is_child_inside = False
            zone.save(update_fields=["is_child_inside"])
            if zone.notify_on_exit:
                created_alerts.append(
                    _create_and_broadcast_alert(
                        child,
                        safe_zone=zone,
                        alert_type=Alert.AlertType.GEOFENCE_EXIT,
                        severity=Alert.Severity.WARNING,
                        title_en=f"{child.name} left {zone.name}",
                        title_tk=f"{child.name} \"{zone.name}\" zolagyndan çykdy",
                        message_en=(
                            f"{child.name} exited the safe zone '{zone.name}' "
                            f"({int(distance)}m from center)."
                        ),
                        message_tk=(
                            f"{child.name} \"{zone.name}\" howpsuz zolagyndan çykdy "
                            f"(merkezden {int(distance)}m uzaklykda)."
                        ),
                        latitude=latitude,
                        longitude=longitude,
                    )
                )
        elif not previously_inside and currently_inside:
            zone.is_child_inside = True
            zone.save(update_fields=["is_child_inside"])
            if zone.notify_on_enter:
                created_alerts.append(
                    _create_and_broadcast_alert(
                        child,
                        safe_zone=zone,
                        alert_type=Alert.AlertType.GEOFENCE_ENTER,
                        severity=Alert.Severity.INFO,
                        title_en=f"{child.name} arrived at {zone.name}",
                        title_tk=f"{child.name} \"{zone.name}\" zolagyna girdi",
                        message_en=f"{child.name} entered the safe zone '{zone.name}'.",
                        message_tk=f"{child.name} \"{zone.name}\" howpsuz zolagyna girdi.",
                        latitude=latitude,
                        longitude=longitude,
                    )
                )

    # 2. Low battery check (cooldown: 30 minutes)
    low_battery_limit = getattr(settings, "LOW_BATTERY_THRESHOLD", 15)
    if battery_level is not None and battery_level <= low_battery_limit and not is_charging:
        recent_battery_alert = child.alerts.filter(
            alert_type=Alert.AlertType.LOW_BATTERY,
            created_at__gte=timezone.now() - timedelta(minutes=30),
        ).exists()
        if not recent_battery_alert:
            created_alerts.append(
                _create_and_broadcast_alert(
                    child,
                    alert_type=Alert.AlertType.LOW_BATTERY,
                    severity=Alert.Severity.WARNING,
                    title_en=f"Low battery on {child.name}'s device ({battery_level}%)",
                    title_tk=f"{child.name} enjamynyň zarýady pes ({battery_level}%)",
                    message_en=f"{child.name}'s phone battery is down to {battery_level}%.",
                    message_tk=f"{child.name} telefonynyň batareýasy {battery_level}% boldy.",
                    latitude=latitude,
                    longitude=longitude,
                )
            )

    # 3. Unusual high speed check (cooldown: 10 minutes)
    high_speed_limit = getattr(settings, "HIGH_SPEED_THRESHOLD_KMH", 45.0)
    if speed_kmh >= high_speed_limit:
        recent_speed_alert = child.alerts.filter(
            alert_type=Alert.AlertType.HIGH_SPEED,
            created_at__gte=timezone.now() - timedelta(minutes=10),
        ).exists()
        if not recent_speed_alert:
            created_alerts.append(
                _create_and_broadcast_alert(
                    child,
                    alert_type=Alert.AlertType.HIGH_SPEED,
                    severity=Alert.Severity.WARNING,
                    title_en=f"High speed detected ({speed_kmh:.0f} km/h)",
                    title_tk=f"Ýokary tizlik anyklandy ({speed_kmh:.0f} km/sag)",
                    message_en=(
                        f"{child.name}'s device is moving at {speed_kmh:.1f} km/h, "
                        f"above the {high_speed_limit:.0f} km/h threshold."
                    ),
                    message_tk=(
                        f"{child.name} enjamy {speed_kmh:.1f} km/sag tizlik bilen hereket edýär "
                        f"(çäk: {high_speed_limit:.0f} km/sag)."
                    ),
                    latitude=latitude,
                    longitude=longitude,
                )
            )

    # 4. Broadcast live location to parent's map
    broadcast_to_parent(
        child.parent_id,
        "location_update",
        {
            "child_id": child.id,
            "child_name": child.name,
            "latitude": latitude,
            "longitude": longitude,
            "accuracy": accuracy,
            "speed_kmh": speed_kmh,
            "battery_level": child.battery_level,
            "is_charging": is_charging,
            "is_online": True,
            "recorded_at": now.isoformat(),
        },
    )

    return log, created_alerts


def trigger_sos_alert(
    child: ChildProfile,
    latitude: Optional[float] = None,
    longitude: Optional[float] = None,
    note: str = "",
) -> Alert:
    lat = latitude if latitude is not None else child.last_latitude
    lng = longitude if longitude is not None else child.last_longitude

    if lat is not None and lng is not None:
        child.last_latitude = lat
        child.last_longitude = lng
    child.last_seen = timezone.now()
    child.save(update_fields=["last_latitude", "last_longitude", "last_seen"])

    suffix_en = f" Note: {note}" if note else ""
    suffix_tk = f" Bellik: {note}" if note else ""

    return _create_and_broadcast_alert(
        child,
        alert_type=Alert.AlertType.SOS,
        severity=Alert.Severity.CRITICAL,
        title_en=f"SOS EMERGENCY from {child.name}!",
        title_tk=f"{child.name} TIZ KÖMEK (SOS) iberdi!",
        message_en=f"{child.name} triggered the emergency SOS button.{suffix_en}",
        message_tk=f"{child.name} gyssagly SOS düwmesine basdy.{suffix_tk}",
        latitude=lat,
        longitude=lng,
    )


def trigger_check_in(
    child: ChildProfile,
    latitude: Optional[float] = None,
    longitude: Optional[float] = None,
    note: str = "",
) -> Alert:
    lat = latitude if latitude is not None else child.last_latitude
    lng = longitude if longitude is not None else child.last_longitude

    child.last_seen = timezone.now()
    child.save(update_fields=["last_seen"])

    msg_en = note or f"{child.name} checked in: I am safe!"
    msg_tk = note or f"{child.name} habar berdi: Men gowy, howpsuz ýerde!"

    return _create_and_broadcast_alert(
        child,
        alert_type=Alert.AlertType.CHECK_IN,
        severity=Alert.Severity.INFO,
        title_en=f"{child.name} checked in safely",
        title_tk=f"{child.name}: Men gowy!",
        message_en=msg_en,
        message_tk=msg_tk,
        latitude=lat,
        longitude=lng,
    )
