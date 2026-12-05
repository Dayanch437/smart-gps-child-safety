from django.contrib.auth import get_user_model
from rest_framework import serializers

from .models import Alert, ChildProfile, LocationLog, SafeZone

User = get_user_model()


class ParentRegisterSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True, min_length=6)

    class Meta:
        model = User
        fields = ("id", "username", "email", "full_name", "phone", "language", "password")

    def create(self, validated_data):
        password = validated_data.pop("password")
        user = User(**validated_data)
        user.set_password(password)
        user.save()
        return user


class ParentProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ("id", "username", "email", "full_name", "phone", "language")
        read_only_fields = ("id", "username")


class ChildProfileSerializer(serializers.ModelSerializer):
    is_online = serializers.BooleanField(read_only=True)
    unread_alerts_count = serializers.SerializerMethodField()

    class Meta:
        model = ChildProfile
        fields = (
            "id",
            "name",
            "age",
            "avatar_color",
            "pairing_code",
            "is_paired",
            "is_online",
            "last_latitude",
            "last_longitude",
            "last_accuracy",
            "last_speed_kmh",
            "battery_level",
            "is_charging",
            "last_seen",
            "unread_alerts_count",
            "created_at",
        )
        read_only_fields = (
            "id",
            "pairing_code",
            "is_paired",
            "is_online",
            "last_latitude",
            "last_longitude",
            "last_accuracy",
            "last_speed_kmh",
            "battery_level",
            "is_charging",
            "last_seen",
            "unread_alerts_count",
            "created_at",
        )

    def get_unread_alerts_count(self, obj) -> int:
        return obj.alerts.filter(is_read=False).count()


class PairChildSerializer(serializers.Serializer):
    pairing_code = serializers.CharField(max_length=6, min_length=6)


class LocationSubmitSerializer(serializers.Serializer):
    latitude = serializers.FloatField(min_value=-90.0, max_value=90.0)
    longitude = serializers.FloatField(min_value=-180.0, max_value=180.0)
    accuracy = serializers.FloatField(required=False, allow_null=True, min_value=0.0)
    speed_kmh = serializers.FloatField(required=False, default=0.0, min_value=0.0)
    battery_level = serializers.IntegerField(
        required=False, allow_null=True, min_value=0, max_value=100
    )
    is_charging = serializers.BooleanField(required=False, default=False)
    recorded_at = serializers.DateTimeField(required=False, allow_null=True)


class LocationLogSerializer(serializers.ModelSerializer):
    class Meta:
        model = LocationLog
        fields = (
            "id",
            "latitude",
            "longitude",
            "accuracy",
            "speed_kmh",
            "battery_level",
            "is_charging",
            "recorded_at",
        )


class SafeZoneSerializer(serializers.ModelSerializer):
    class Meta:
        model = SafeZone
        fields = (
            "id",
            "child",
            "name",
            "center_latitude",
            "center_longitude",
            "radius_meters",
            "notify_on_enter",
            "notify_on_exit",
            "is_active",
            "is_child_inside",
            "created_at",
        )
        read_only_fields = ("id", "child", "is_child_inside", "created_at")


class AlertSerializer(serializers.ModelSerializer):
    child_name = serializers.CharField(source="child.name", read_only=True)
    safe_zone_name = serializers.CharField(
        source="safe_zone.name", read_only=True, default=None
    )

    class Meta:
        model = Alert
        fields = (
            "id",
            "child",
            "child_name",
            "safe_zone",
            "safe_zone_name",
            "alert_type",
            "severity",
            "title_en",
            "title_tk",
            "message_en",
            "message_tk",
            "latitude",
            "longitude",
            "is_read",
            "created_at",
        )


class SOSOrCheckInSerializer(serializers.Serializer):
    latitude = serializers.FloatField(required=False, allow_null=True, min_value=-90.0, max_value=90.0)
    longitude = serializers.FloatField(required=False, allow_null=True, min_value=-180.0, max_value=180.0)
    note = serializers.CharField(required=False, allow_blank=True, max_length=300, default="")
