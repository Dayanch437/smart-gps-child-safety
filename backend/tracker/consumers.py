from urllib.parse import parse_qs

from channels.db import database_sync_to_async
from channels.generic.websocket import AsyncJsonWebsocketConsumer
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import AccessToken


class FamilyTrackingConsumer(AsyncJsonWebsocketConsumer):
    """Real-time WebSocket stream for a parent's live child locations & alerts."""

    async def connect(self):
        query_string = self.scope.get("query_string", b"").decode("utf-8")
        params = parse_qs(query_string)
        raw_token = (params.get("token") or [None])[0]

        if not raw_token:
            await self.close(code=4001)
            return

        user_id = await self._validate_token(raw_token)
        if user_id is None:
            await self.close(code=4003)
            return

        self.group_name = f"family_{user_id}"
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept()
        await self.send_json(
            {
                "event": "connected",
                "data": {"parent_id": user_id},
            }
        )

    async def disconnect(self, close_code):
        group_name = getattr(self, "group_name", None)
        if group_name:
            await self.channel_layer.group_discard(group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        if content.get("type") == "ping":
            await self.send_json({"event": "pong", "data": {}})

    async def family_event(self, event):
        await self.send_json(
            {
                "event": event["event"],
                "data": event["data"],
            }
        )

    @database_sync_to_async
    def _validate_token(self, raw_token: str):
        try:
            token = AccessToken(raw_token)
            return int(token["user_id"])
        except (TokenError, KeyError, ValueError):
            return None
