from django.contrib import admin
from django.contrib.auth.admin import UserAdmin

from .models import Alert, ChildProfile, LocationLog, ParentUser, SafeZone

admin.site.site_header = "Akylly GPS — Child Safety Admin"
admin.site.site_title = "Akylly GPS Admin"
admin.site.index_title = "Smart GPS Child Safety & Location Tracker"
admin.site.site_url = "/"


@admin.register(ParentUser)
class ParentUserAdmin(UserAdmin):
    list_display = ("username", "full_name", "email", "phone", "language", "is_staff")
    fieldsets = UserAdmin.fieldsets + (
        ("Parent Profile", {"fields": ("full_name", "phone", "language")}),
    )


@admin.register(ChildProfile)
class ChildProfileAdmin(admin.ModelAdmin):
    list_display = (
        "name",
        "parent",
        "pairing_code",
        "is_paired",
        "battery_level",
        "last_seen",
    )
    list_filter = ("is_paired",)
    search_fields = ("name", "pairing_code", "parent__username")
    readonly_fields = ("device_token", "last_seen", "created_at")


@admin.register(LocationLog)
class LocationLogAdmin(admin.ModelAdmin):
    list_display = ("child", "latitude", "longitude", "speed_kmh", "battery_level", "recorded_at")
    list_filter = ("child",)
    date_hierarchy = "recorded_at"


@admin.register(SafeZone)
class SafeZoneAdmin(admin.ModelAdmin):
    list_display = (
        "name",
        "child",
        "radius_meters",
        "is_active",
        "is_child_inside",
        "notify_on_enter",
        "notify_on_exit",
    )
    list_filter = ("is_active", "child")


@admin.register(Alert)
class AlertAdmin(admin.ModelAdmin):
    list_display = ("alert_type", "severity", "child", "title_en", "is_read", "created_at")
    list_filter = ("alert_type", "severity", "is_read")
    search_fields = ("title_en", "title_tk", "message_en", "message_tk")
