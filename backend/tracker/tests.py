from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Alert, ChildProfile, SafeZone
from .services import haversine_distance_meters


class TrackerAPITests(APITestCase):
    def setUp(self):
        # Register a parent and get JWT
        register_resp = self.client.post(
            reverse("auth-register"),
            {
                "username": "parent1",
                "email": "parent1@example.com",
                "full_name": "Aman Berdiýew",
                "phone": "+99365000001",
                "language": "tk",
                "password": "securepassword123",
            },
            format="json",
        )
        self.assertEqual(register_resp.status_code, status.HTTP_201_CREATED)
        self.access_token = register_resp.data["access"]
        self.parent_headers = {"HTTP_AUTHORIZATION": f"Bearer {self.access_token}"}

    def test_haversine_distance_accuracy(self):
        # ~111 meters for 0.001 degree latitude
        dist = haversine_distance_meters(37.9600, 58.3260, 37.9610, 58.3260)
        self.assertGreater(dist, 105)
        self.assertLess(dist, 118)

    def test_full_pairing_geofencing_sos_and_history_flow(self):
        # 1. Parent creates a child profile
        child_resp = self.client.post(
            reverse("child-list-create"),
            {"name": "Myrat", "age": 10},
            format="json",
            **self.parent_headers,
        )
        self.assertEqual(child_resp.status_code, status.HTTP_201_CREATED)
        child_id = child_resp.data["id"]
        pairing_code = child_resp.data["pairing_code"]
        self.assertEqual(len(pairing_code), 6)

        # 2. Parent creates a Safe Zone ("Öý / Home")
        zone_resp = self.client.post(
            reverse("safe-zone-list-create", kwargs={"child_id": child_id}),
            {
                "name": "Öý / Home",
                "center_latitude": 37.9600,
                "center_longitude": 58.3260,
                "radius_meters": 100,
            },
            format="json",
            **self.parent_headers,
        )
        self.assertEqual(zone_resp.status_code, status.HTTP_201_CREATED)

        # 3. Child device pairs using the 6-digit code
        pair_resp = self.client.post(
            reverse("device-pair"),
            {"pairing_code": pairing_code},
            format="json",
        )
        self.assertEqual(pair_resp.status_code, status.HTTP_200_OK)
        device_token = pair_resp.data["device_token"]
        device_headers = {"HTTP_X_DEVICE_TOKEN": device_token}

        # 4. First GPS ping INSIDE safe zone (sets baseline state, no alert)
        loc1 = self.client.post(
            reverse("device-location"),
            {
                "latitude": 37.9601,
                "longitude": 58.3261,
                "speed_kmh": 3.0,
                "battery_level": 80,
            },
            format="json",
            **device_headers,
        )
        self.assertEqual(loc1.status_code, status.HTTP_201_CREATED)
        self.assertEqual(len(loc1.data["triggered_alerts"]), 0)

        # 5. Second GPS ping OUTSIDE safe zone + low battery + high speed
        loc2 = self.client.post(
            reverse("device-location"),
            {
                "latitude": 37.9630,
                "longitude": 58.3290,
                "speed_kmh": 60.0,
                "battery_level": 10,
            },
            format="json",
            **device_headers,
        )
        self.assertEqual(loc2.status_code, status.HTTP_201_CREATED)
        alert_types = {a["alert_type"] for a in loc2.data["triggered_alerts"]}
        self.assertIn(Alert.AlertType.GEOFENCE_EXIT, alert_types)
        self.assertIn(Alert.AlertType.LOW_BATTERY, alert_types)
        self.assertIn(Alert.AlertType.HIGH_SPEED, alert_types)

        # 6. Third GPS ping BACK INSIDE safe zone -> triggers GEOFENCE_ENTER
        loc3 = self.client.post(
            reverse("device-location"),
            {
                "latitude": 37.9600,
                "longitude": 58.3260,
                "speed_kmh": 2.0,
                "battery_level": 50,
            },
            format="json",
            **device_headers,
        )
        self.assertEqual(loc3.status_code, status.HTTP_201_CREATED)
        self.assertEqual(
            [a["alert_type"] for a in loc3.data["triggered_alerts"]],
            [Alert.AlertType.GEOFENCE_ENTER],
        )

        # 7. Child triggers SOS
        sos_resp = self.client.post(
            reverse("device-sos"),
            {"latitude": 37.9602, "longitude": 58.3262, "note": "Kömek ediň!"},
            format="json",
            **device_headers,
        )
        self.assertEqual(sos_resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(sos_resp.data["alert_type"], Alert.AlertType.SOS)
        self.assertEqual(sos_resp.data["severity"], Alert.Severity.CRITICAL)

        # 8. Child sends "I'm safe" check-in
        checkin_resp = self.client.post(
            reverse("device-check-in"),
            {"latitude": 37.9602, "longitude": 58.3262},
            format="json",
            **device_headers,
        )
        self.assertEqual(checkin_resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(checkin_resp.data["alert_type"], Alert.AlertType.CHECK_IN)

        # 9. Parent checks location history
        history_resp = self.client.get(
            reverse("child-history", kwargs={"pk": child_id}),
            **self.parent_headers,
        )
        self.assertEqual(history_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(history_resp.data["count"], 3)

        # 10. Parent marks all alerts as read
        read_all_resp = self.client.post(
            reverse("alert-mark-all-read"),
            **self.parent_headers,
        )
        self.assertEqual(read_all_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(read_all_resp.data["marked_read"], 6)
        self.assertEqual(
            Alert.objects.filter(child=ChildProfile.objects.get(pk=child_id), is_read=False).count(),
            0,
        )
        self.assertTrue(SafeZone.objects.get(child_id=child_id).is_child_inside)
