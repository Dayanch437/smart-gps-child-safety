from rest_framework import authentication, exceptions

from .models import ChildProfile


class ChildDeviceAuthentication(authentication.BaseAuthentication):
    """Authenticate child device requests using the `X-Device-Token` header."""

    keyword = "X-Device-Token"

    def authenticate(self, request):
        token = request.headers.get(self.keyword)
        if not token:
            return None

        try:
            child = ChildProfile.objects.select_related("parent").get(
                device_token=token.strip(),
                is_paired=True,
            )
        except ChildProfile.DoesNotExist as exc:
            raise exceptions.AuthenticationFailed("Invalid or unpaired child device token.") from exc

        # Attach child directly to request; return (parent, child) so DRF sees an authenticated user
        request.child_device = child
        return (child.parent, child)
