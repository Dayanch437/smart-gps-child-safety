import secrets
from datetime import timedelta

from django.conf import settings
from django.contrib.auth.models import AbstractUser
from django.db import models
from django.utils import timezone


def generate_pairing_code() -> str:
    """Generate a 6-digit numeric pairing code."""
    return f"{secrets.randbelow(900000) + 100000}"


def generate_device_token() -> str:
    """Generate a cryptographically secure token for paired child devices."""
    return secrets.token_hex(32)


class ParentUser(AbstractUser):
    class Language(models.TextChoices):
        TURKMEN = "tk", "Türkmençe"
        ENGLISH = "en", "English"

    full_name = models.CharField(max_length=150, blank=True)
    phone = models.CharField(max_length=30, blank=True)
    language = models.CharField(
        max_length=5,
        choices=Language.choices,
        default=Language.TURKMEN,
    )

    def __str__(self) -> str:
        return self.full_name or self.username


class ChildProfile(models.Model):
    parent = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="children",
    )
    name = models.CharField(max_length=100)
    age = models.PositiveSmallIntegerField(null=True, blank=True)
    avatar_color = models.CharField(max_length=16, default="#2563EB")

    pairing_code = models.CharField(
        max_length=6,
        unique=True,
        default=generate_pairing_code,
    )
    device_token = models.CharField(
        max_length=64,
        unique=True,
        null=True,
        blank=True,
    )
    is_paired = models.BooleanField(default=False)

    last_latitude = models.FloatField(null=True, blank=True)
    last_longitude = models.FloatField(null=True, blank=True)
    last_accuracy = models.FloatField(null=True, blank=True)
    last_speed_kmh = models.FloatField(default=0.0)
    battery_level = models.PositiveSmallIntegerField(null=True, blank=True)
    is_charging = models.BooleanField(default=False)
    last_seen = models.DateTimeField(null=True, blank=True)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.name} (Parent: {self.parent})"

    @property
    def is_online(self) -> bool:
        if not self.last_seen:
            return False
        threshold = timedelta(minutes=getattr(settings, "OFFLINE_THRESHOLD_MINUTES", 10))
        return timezone.now() - self.last_seen <= threshold

    def pair_device(self) -> str:
        self.device_token = generate_device_token()
        self.is_paired = True
        self.last_seen = timezone.now()
        self.save(update_fields=["device_token", "is_paired", "last_seen"])
        return self.device_token

    def regenerate_pairing_code(self) -> str:
        while True:
            code = generate_pairing_code()
            if not ChildProfile.objects.filter(pairing_code=code).exists():
                self.pairing_code = code
                self.save(update_fields=["pairing_code"])
                return code


class LocationLog(models.Model):
    child = models.ForeignKey(
        ChildProfile,
        on_delete=models.CASCADE,
        related_name="locations",
    )
    latitude = models.FloatField()
    longitude = models.FloatField()
    accuracy = models.FloatField(null=True, blank=True)
    speed_kmh = models.FloatField(default=0.0)
    battery_level = models.PositiveSmallIntegerField(null=True, blank=True)
    is_charging = models.BooleanField(default=False)
    recorded_at = models.DateTimeField(default=timezone.now, db_index=True)

    class Meta:
        ordering = ["-recorded_at"]
        indexes = [
            models.Index(fields=["child", "recorded_at"]),
        ]

    def __str__(self) -> str:
        return f"{self.child.name} @ ({self.latitude:.5f}, {self.longitude:.5f})"


class SafeZone(models.Model):
    child = models.ForeignKey(
        ChildProfile,
        on_delete=models.CASCADE,
        related_name="safe_zones",
    )
    name = models.CharField(max_length=120)
    center_latitude = models.FloatField()
    center_longitude = models.FloatField()
    radius_meters = models.PositiveIntegerField(default=150)
    notify_on_enter = models.BooleanField(default=True)
    notify_on_exit = models.BooleanField(default=True)
    is_active = models.BooleanField(default=True)
    is_child_inside = models.BooleanField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["name"]

    def __str__(self) -> str:
        return f"{self.name} ({self.radius_meters}m) - {self.child.name}"


class Alert(models.Model):
    class AlertType(models.TextChoices):
        SOS = "SOS", "SOS Emergency"
        GEOFENCE_EXIT = "GEOFENCE_EXIT", "Left Safe Zone"
        GEOFENCE_ENTER = "GEOFENCE_ENTER", "Entered Safe Zone"
        LOW_BATTERY = "LOW_BATTERY", "Low Battery"
        HIGH_SPEED = "HIGH_SPEED", "High Speed"
        CHECK_IN = "CHECK_IN", "Safe Check-In"

    class Severity(models.TextChoices):
        INFO = "INFO", "Info"
        WARNING = "WARNING", "Warning"
        CRITICAL = "CRITICAL", "Critical"

    child = models.ForeignKey(
        ChildProfile,
        on_delete=models.CASCADE,
        related_name="alerts",
    )
    safe_zone = models.ForeignKey(
        SafeZone,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="alerts",
    )
    alert_type = models.CharField(max_length=20, choices=AlertType.choices)
    severity = models.CharField(
        max_length=10,
        choices=Severity.choices,
        default=Severity.WARNING,
    )
    title_en = models.CharField(max_length=160)
    title_tk = models.CharField(max_length=160)
    message_en = models.TextField()
    message_tk = models.TextField()
    latitude = models.FloatField(null=True, blank=True)
    longitude = models.FloatField(null=True, blank=True)
    is_read = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"[{self.alert_type}] {self.child.name} - {self.title_en}"
