import time

from django.core.management.base import BaseCommand

from tracker.models import ChildProfile, ParentUser, SafeZone
from tracker.services import process_location_update, trigger_sos_alert

# Sample route around Ashgabat (Home -> walking outside safe zone -> School)
ASHGABAT_DEMO_WAYPOINTS = [
    (37.96010, 58.32610, 3.2, 85),  # Inside Home safe zone
    (37.96045, 58.32650, 4.1, 84),  # Near edge of Home
    (37.96160, 58.32780, 4.8, 82),  # Exited Home safe zone -> triggers GEOFENCE_EXIT
    (37.96300, 58.32920, 52.0, 80), # Sudden high speed -> triggers HIGH_SPEED
    (37.96420, 58.33050, 4.0, 12),  # Low battery -> triggers LOW_BATTERY
    (37.96500, 58.33150, 2.5, 11),  # Arrived at School -> triggers GEOFENCE_ENTER
]


class Command(BaseCommand):
    help = "Simulate a child's GPS route in Ashgabat (geofence exit/enter, speed, low battery, optional SOS)."

    def add_arguments(self, parser):
        parser.add_argument("--child-id", type=int, help="ID of an existing ChildProfile")
        parser.add_argument(
            "--delay",
            type=float,
            default=1.0,
            help="Seconds to pause between GPS points (default: 1.0)",
        )
        parser.add_argument(
            "--with-sos",
            action="store_true",
            help="Trigger an SOS alert at the end of the simulated route",
        )

    def handle(self, *args, **options):
        child_id = options["child_id"]
        if child_id:
            child = ChildProfile.objects.get(pk=child_id)
        else:
            parent, _ = ParentUser.objects.get_or_create(
                username="demo_parent",
                defaults={
                    "full_name": "Meret Ataýew",
                    "email": "parent@example.com",
                    "language": "tk",
                },
            )
            if not parent.has_usable_password():
                parent.set_password("demo1234")
                parent.save()

            child, created = ChildProfile.objects.get_or_create(
                parent=parent,
                name="Myrat",
                defaults={"age": 9},
            )
            if created or not child.safe_zones.exists():
                SafeZone.objects.get_or_create(
                    child=child,
                    name="Öý / Home",
                    defaults={
                        "center_latitude": 37.96010,
                        "center_longitude": 58.32610,
                        "radius_meters": 120,
                    },
                )
                SafeZone.objects.get_or_create(
                    child=child,
                    name="Mekdep / School",
                    defaults={
                        "center_latitude": 37.96500,
                        "center_longitude": 58.33150,
                        "radius_meters": 150,
                    },
                )
            self.stdout.write(
                self.style.SUCCESS(
                    f"Using demo parent 'demo_parent' (pass: demo1234) and child '{child.name}' "
                    f"(id={child.id}, pairing_code={child.pairing_code})"
                )
            )

        for idx, (lat, lng, speed, battery) in enumerate(ASHGABAT_DEMO_WAYPOINTS, start=1):
            log, alerts = process_location_update(
                child=child,
                latitude=lat,
                longitude=lng,
                accuracy=7.5,
                speed_kmh=speed,
                battery_level=battery,
            )
            self.stdout.write(
                f"[{idx}/{len(ASHGABAT_DEMO_WAYPOINTS)}] Sent GPS ({lat:.5f}, {lng:.5f}) "
                f"speed={speed}km/h battery={battery}% -> {len(alerts)} alert(s)"
            )
            for alert in alerts:
                self.stdout.write(
                    self.style.WARNING(f"   ALERT [{alert.alert_type}]: {alert.title_tk} / {alert.title_en}")
                )
            if options["delay"] > 0 and idx < len(ASHGABAT_DEMO_WAYPOINTS):
                time.sleep(options["delay"])

        if options["with_sos"]:
            sos = trigger_sos_alert(child=child, note="Simulated SOS from CLI")
            self.stdout.write(self.style.ERROR(f"SOS TRIGGERED: {sos.title_tk}"))
